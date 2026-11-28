--[[
	Combat.luau
	The click. Every click / tap that is not on UI (and while no window
	is open) is sent to the server as ClickHit:FireServer(mob?) -- the
	mob under the cursor, if any. The server swings the weapon, hits a
	mob in the dungeon and answers with "Hit" / "Kill" / "Credits",
	which become popups, flashes, particles, sounds and camera shake here.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Popups = require(script.Parent.ui.Popups)
local Style = require(script.Parent.ui.Style)
local Swing = require(script.Parent.Swing)
local GateHud = require(script.Parent.GateHud)
local MobFx = require(script.Parent.MobFx)
local Window = require(script.Parent.ui.Windows.Window)

local player = Players.LocalPlayer

local Combat = {}


local clickHit = ReplicatedStorage:WaitForChild("ClickHit")
local lanesFolder = Workspace:WaitForChild("Dungeon"):WaitForChild("Lanes")

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { lanesFolder }

local lastSent = 0

-- A mob is a Model with a Humanoid and a "Room" attribute.
local function mobFromPart(part)
	local model = part and part:FindFirstAncestorOfClass("Model")
	while model do
		if model:GetAttribute("Room") and model:FindFirstChildOfClass("Humanoid") then
			return model
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

-- The character turns to what it hits: the clicked mob, or the nearest
-- one in reach (we own our character's physics, so this is instant).
local FACE_RANGE = 16
local function faceTarget(target)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or player:GetAttribute("Zone") ~= "Dungeon" then
		return
	end
	local goal = target and target.PrimaryPart
	if not goal then
		local best = FACE_RANGE
		for _, run in ipairs(lanesFolder:GetChildren()) do
			local mobs = run:FindFirstChild("Mobs")
			for _, model in ipairs(if mobs then mobs:GetChildren() else {}) do
				if model:IsA("Model") and not model:GetAttribute("Dying") and model.PrimaryPart then
					local d = (model.PrimaryPart.Position - root.Position).Magnitude
					if d < best then
						best, goal = d, model.PrimaryPart
					end
				end
			end
		end
	end
	if goal then
		local flat = Vector3.new(goal.Position.X, root.Position.Y, goal.Position.Z)
		if (flat - root.Position).Magnitude > 0.5 then
			root.CFrame = CFrame.lookAt(root.Position, flat)
		end
	end
end

local function click(ray: Ray, charged: boolean?)
	if Window.AnyOpen() then
		return
	end
	local now = os.clock()
	if now - lastSent < Config.Click.Cooldown / math.max(0.1, player:GetAttribute("Stat_AttackSpeed") or 1) then
		return
	end
	lastSent = now
	local target = nil
	if player:GetAttribute("Zone") == "Dungeon" then
		local result = Workspace:Raycast(ray.Origin, ray.Direction * 500, rayParams)
		target = result and mobFromPart(result.Instance)
	end
	faceTarget(target)
	Swing.Local(charged == true)
	clickHit:FireServer(target, charged == true)
end

---------------------------------------------------------------------
-- Class controls: Q / E / R abilities, Shift dash, F block (Клинок),
-- held attack = charged shot (Стрелок). Phones: taps on the HUD slots.
---------------------------------------------------------------------

local abilityRemote = ReplicatedStorage:WaitForChild("Ability")
local CB = Config.Combat
local Hud = require(script.Parent.ui.Hud)

local function classId(): string
	return player:GetAttribute("Class") or ""
end

-- Point under the mouse (abilities aim there); nil on touch.
local function aimPoint(): Vector3?
	if Style.IsTouch() then
		return nil
	end
	local camera = Workspace.CurrentCamera
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	return result and result.Position
end

local function useSlot(slot: string)
	if Window.AnyOpen() then
		return
	end
	if slot == "Dash" then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not humanoid or not root then
			return
		end
		local direction = humanoid.MoveDirection
		if direction.Magnitude < 0.1 then
			direction = root.CFrame.LookVector
		end
		abilityRemote:FireServer("Dash", direction)
	elseif slot == "Block" then
		local on = not player:GetAttribute("Blocking")
		abilityRemote:FireServer("Block", on)
	else
		abilityRemote:FireServer("Use", slot, aimPoint()) -- the server starts the move's animation
	end
end
Hud.OnAbility = useSlot
-- the big attack button (phones): a hit at the screen centre / nearest mob
Hud.OnAttack = function()
	local camera = Workspace.CurrentCamera
	local size = camera.ViewportSize
	click(camera:ViewportPointToRay(size.X / 2, size.Y / 2))
end

-- The server answers a dash with the distance: move our own character
-- (we own its physics) quickly along the direction. 28.11 owner: the dash
-- slammed into walls and the character fell over. Now:
--   * a box cast first: the dash ends DashGap studs before the first wall;
--   * every frame a short look ahead - an obstacle stops it at once;
--   * falling-down / ragdoll states are off during the dash;
--   * at the end the speed drops to a normal run (no slide, no fling).
local function dashIgnore(character)
	local list = { character }
	for _, other in ipairs(Players:GetPlayers()) do
		if other.Character then
			table.insert(list, other.Character)
		end
	end
	for _, name in ipairs({ "AbilityFx", "SlashFx", "LootDrops", "LevelUpFx", "QuestGuide" }) do
		local f = Workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	-- mobs never block a dash (Импульс dashes through them)
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("Model") and d:GetAttribute("Room") ~= nil and d:FindFirstChildOfClass("Humanoid") then
			table.insert(list, d)
		end
	end
	return list
end

local dashing = false
abilityRemote.OnClientEvent:Connect(function(kind, direction, distance, seconds)
	if kind ~= "Dash" or dashing then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or typeof(direction) ~= "Vector3" then
		return
	end
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.01 then
		return
	end
	flat = flat.Unit
	local D = CB.Dash
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = dashIgnore(character)
	params.RespectCanCollide = true
	-- the box of the body, a little above the feet (steps don't stop it)
	local box = Vector3.new(1.8, 3.2, 1)
	local start = CFrame.lookAt(root.Position + Vector3.new(0, 0.4, 0), root.Position + Vector3.new(0, 0.4, 0) + flat)
	local hit = Workspace:Blockcast(start, box, flat * distance, params)
	local allowed = if hit then math.max(0, hit.Distance - (D.Gap or 1.5)) else distance
	if allowed < 1.5 then
		Style.PlaySound("Swing", 1.4, 0.25)
		return
	end
	local speed = distance / seconds
	local duration = allowed / speed
	dashing = true
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local velocity = Instance.new("LinearVelocity")
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	velocity.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	velocity.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	velocity.PlaneVelocity = Vector2.new(flat.X, flat.Z) * speed
	velocity.MaxForce = 1e6
	velocity.Parent = root
	Style.PlaySound("Swing", 1.4, 0.4)
	local began = os.clock()
	local connection
	local function finish()
		if not dashing then
			return
		end
		dashing = false
		if connection then
			connection:Disconnect()
		end
		velocity:Destroy()
		attachment:Destroy()
		if root.Parent then
			local v = root.AssemblyLinearVelocity
			local run = flat * math.min(humanoid.WalkSpeed, 16)
			root.AssemblyLinearVelocity = Vector3.new(run.X, math.min(v.Y, 0), run.Z)
		end
		task.delay(0.25, function()
			if humanoid.Parent then
				humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
				humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
			end
		end)
	end
	connection = RunService.Heartbeat:Connect(function()
		if not root.Parent or os.clock() - began >= duration then
			finish()
			return
		end
		-- something came into the way (a door, a moving part): stop now
		local ahead = Workspace:Blockcast(CFrame.lookAt(root.Position + Vector3.new(0, 0.4, 0), root.Position + Vector3.new(0, 0.4, 0) + flat), box, flat * 2.2, params)
		if ahead then
			finish()
		end
	end)
end)

-- A visible "press E" prompt (loot, NPC, station) wins over the E ability.
local ProximityPromptService = game:GetService("ProximityPromptService")
local shownPrompts = 0
ProximityPromptService.PromptShown:Connect(function(prompt)
	shownPrompts += 1
	prompt.PromptHidden:Once(function()
		shownPrompts = math.max(0, shownPrompts - 1)
	end)
end)

local chargeStart = nil -- os.clock() while the Стрелок holds the attack
local chargeRay = nil

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return -- the click landed on a button / window
	end
	for _, def in ipairs(Config.Ui.AbilitySlots) do
		if input.KeyCode == def.Key and not (input.KeyCode == Enum.KeyCode.E and shownPrompts > 0) then
			if def.Slot == "Block" then
				if classId() == "Blade" then
					abilityRemote:FireServer("Block", true)
				end
			else
				useSlot(def.Slot)
			end
			return
		end
	end
	local camera = Workspace.CurrentCamera
	local ray
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		local mouse = UserInputService:GetMouseLocation()
		ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	elseif input.UserInputType == Enum.UserInputType.Touch then
		ray = camera:ScreenPointToRay(input.Position.X, input.Position.Y)
	end
	if not ray then
		return
	end
	if classId() == "Gunner" and not Window.AnyOpen() then
		chargeStart = os.clock()
		chargeRay = ray
		abilityRemote:FireServer("Charge")
		return
	end
	click(ray)
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == CB.Block.Key and classId() == "Blade" then
		abilityRemote:FireServer("Block", false)
		return
	end
	if chargeStart and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		local held = os.clock() - chargeStart
		chargeStart = nil
		local camera = Workspace.CurrentCamera
		local ray = chargeRay
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			local mouse = UserInputService:GetMouseLocation()
			ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
		end
		lastSent = 0 -- the press itself was not sent
		click(ray, held >= CB.Gunner.ChargeSeconds)
	end
end)

---------------------------------------------------------------------
-- Reactions
---------------------------------------------------------------------

local function flash(model, isCrit)
	local highlight = Instance.new("Highlight")
	highlight.FillColor = if isCrit then Style.Colors.Gold else Color3.new(1, 1, 1)
	highlight.FillTransparency = 0.15
	highlight.OutlineTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = model
	Style.Tween(highlight, 0.18, { FillTransparency = 1 })
	task.delay(0.18, function()
		highlight:Destroy()
	end)
end

local function hitParticles(position: Vector3, color: Color3, count: number)
	if Style.HideEffects then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.WorldPosition = position
	attachment.Parent = Workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 0.8
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	emitter.Lifetime = NumberRange.new(0.3, 0.6)
	emitter.Speed = NumberRange.new(8, 16)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = 0
	emitter.Parent = attachment
	emitter:Emit(count)
	task.delay(1, function()
		attachment:Destroy()
	end)
end
Combat.Particles = hitParticles

-- Thin hot sparks flying from the hit point (stretched along their speed).
local function sparks(position: Vector3, color: Color3, count: number)
	if Style.HideEffects then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.WorldPosition = position
	attachment.Parent = Workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0) })
	emitter.Squash = NumberSequence.new(-1.6)
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Lifetime = NumberRange.new(0.15, 0.35)
	emitter.Speed = NumberRange.new(26, 44)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 4
	emitter.Acceleration = Vector3.new(0, -60, 0)
	emitter.Rate = 0
	emitter.Parent = attachment
	emitter:Emit(count)
	task.delay(0.6, function()
		attachment:Destroy()
	end)
end

-- Hitstop: our own animations and the mob freeze for a few frames.
local function hitStop(model, seconds: number)
	local character = player.Character
	local animator = character and character:FindFirstChildWhichIsA("Animator", true)
	if animator then
		local tracks = animator:GetPlayingAnimationTracks()
		local speeds = {}
		for i, track in ipairs(tracks) do
			speeds[i] = track.Speed
			track:AdjustSpeed(0)
		end
		task.delay(seconds, function()
			for i, track in ipairs(tracks) do
				if track.IsPlaying then
					track:AdjustSpeed(speeds[i] or 1)
				end
			end
		end)
	end
	MobFx.Freeze(model, seconds)
	Swing.Freeze(seconds)
end

local function topOf(model)
	return model:GetPivot().Position + Vector3.new(0, model:GetExtentsSize().Y / 2, 0)
end

local function headPosition(): Vector3?
	local head = player.Character and player.Character:FindFirstChild("Head")
	return head and head.Position + Vector3.new(0, 2.5, 0)
end

clickHit.OnClientEvent:Connect(function(kind, ...)
	if kind == "Hit" then
		local model, damage, isCrit, isBlocked, flag = ...
		if not model or not model.Parent then
			return
		end
		local execute = flag == "Execute"
		local heavy = flag == "Heavy" or execute
		local size = if execute then 50 elseif isCrit then 44 elseif heavy then 36 else 30
		local color = if isBlocked then Style.Colors.Muted elseif execute then Style.Colors.Red elseif isCrit then Style.Colors.Gold else Style.Colors.Text
		Popups.World(topOf(model), (if isCrit then "КРИТ! " else "") .. Format.Number(damage), color, size, isCrit or execute)
		if execute then
			Popups.World(topOf(model) + Vector3.new(0, 2.2, 0), CB.Execute.Text, Style.Colors.Gold, 30, true)
		end
		flash(model, isCrit or execute)
		local at = model:GetPivot().Position
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			-- sparks on the side of the mob that faces us
			local toUs = root.Position - at
			toUs = Vector3.new(toUs.X, 0, toUs.Z)
			if toUs.Magnitude > 0.1 then
				at += toUs.Unit * 1.5 + Vector3.new(0, 1, 0)
			end
		end
		hitParticles(at, if isCrit then Style.Colors.Gold else Style.Colors.Orange, if heavy then 20 elseif isCrit then 16 else 8)
		sparks(at, if isBlocked then Style.Colors.Cyan elseif isCrit or execute then Style.Colors.Gold else Style.Colors.Orange, if heavy then 28 elseif isCrit then 22 else 12)
		hitStop(model, if heavy then CB.HitStop.Heavy elseif isCrit then CB.HitStop.Crit else CB.HitStop.Normal)
		GateHud.Hit(isCrit)
		if isBlocked then
			GateHud.Blocked(model)
		end
		Style.PlaySound(if isBlocked then Config.Sounds.Blocked else Config.Sounds.Hit, if heavy then 0.8 elseif isCrit then 0.9 else 1 + (math.random() - 0.5) * 0.2, if heavy then 0.6 else 0.45)
		if heavy then
			Style.PlaySound(Config.Sounds.HeavyHit, 1, 0.45)
		end
		if execute then
			Popups.Shake(CB.Shake.Execute[1], CB.Shake.Execute[2])
		elseif heavy then
			Popups.Shake(CB.Shake.Heavy[1], CB.Shake.Heavy[2])
		elseif isCrit then
			Popups.Shake(Config.Hud.ShakeCrit.Amplitude, Config.Hud.ShakeCrit.Seconds)
		end
	elseif kind == "Dodge" then
		GateHud.Dodge()
	elseif kind == "Knock" then
		-- a mob's strike throws us back a little
		local push = ...
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and typeof(push) == "Vector3" then
			root.AssemblyLinearVelocity = push + Vector3.new(0, push.Magnitude * 0.3, 0)
			Popups.Shake(0.35, 0.18)
		end
	elseif kind == "Streak" then
		GateHud.Streak(...)
	elseif kind == "StreakEnd" then
		GateHud.StreakEnd(...)
	elseif kind == "Credits" then
		local amount, position = ...
		local at = if typeof(position) == "Vector3" then position + Vector3.new(0, 3, 0) else headPosition()
		if at then
			Popups.World(at, "+" .. Format.Number(amount) .. " кр.", Style.Colors.Gold, 26, false)
		end
	elseif kind == "Kill" then
		local position, isBoss = ...
		hitParticles(position, if isBoss then Style.Colors.Gold else Style.Colors.Magenta, if isBoss then 60 else 20)
		sparks(position + Vector3.new(0, 1.5, 0), Style.Colors.Orange, if isBoss then 60 else 26)
		Style.PlaySound(Config.Sounds.MobDeath, 0.9 + math.random() * 0.25, 0.5)
		if isBoss then
			Popups.Shake(Config.Hud.ShakeBoss.Amplitude, Config.Hud.ShakeBoss.Seconds)
			Popups.Toast("Босс побеждён!", "gold") -- the big boom: MobFx boss death
		end
	end
end)

-- Our character takes a hit: a small shake and a thud (the flinch
-- animation itself is played by Swing for everyone).
local function watchHurt(character)
	character:GetAttributeChangedSignal("Act"):Connect(function()
		local act = character:GetAttribute("Act")
		if type(act) == "string" and act:match("^Hurt#") then
			Popups.Shake(0.18, 0.12)
			Style.PlaySound(Config.Sounds.Hurt, 0.9, 0.35)
		end
	end)
end
if player.Character then
	watchHurt(player.Character)
end
player.CharacterAdded:Connect(watchHurt)

return Combat
