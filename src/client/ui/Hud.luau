--[[
	Hud.luau
	The whole screen layer in the reference style (Config.Ui):

	  top left     profile (avatar, name, class with icon, rank, level badge,
	               XP bar) under the Roblox buttons; the icon bar under it
	               (Inventory [G], Skills [K], Quests [J], Shop) with red
	               count badges; the current quest tracker below
	  top center   objective + the dungeon damage hint, boost timers
	  top right    settings and sound
	  bottom       HP bar and the ability slots Q / E / R / dash (center),
	               credits (left), the big gold "ИГРАТЬ" button (right; in
	               the dungeon it becomes "В ХАБ [B]")
	Level-up banner. No tiles, no emoji.

	Data comes from Player attributes: Level, Xp, XpNext, SkillPoints,
	Class, Credits, Zone, RewardReady, Tracker (JSON: Title, Text,
	Progress, Target), Loadout (JSON: slot -> { Id, Icon, Name }),
	Ready_<slot> (server time when the slot is ready again) and
	CooldownMax_<slot>.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Icons = require(script.Parent.Icons)
local Popups = require(script.Parent.Popups)
local Style = require(script.Parent.Style)
local Window = require(script.Parent.Windows.Window)
local Gates = require(script.Parent.Windows.Gates)
local Artifacts = require(script.Parent.Windows.Artifacts)
local Inventory = require(script.Parent.Windows.Inventory)
local Status = require(script.Parent.Windows.Status)
local SystemNotice = require(script.Parent.SystemNotice)
local Reward = require(script.Parent.Windows.Reward)
local Settings = require(script.Parent.Windows.Settings)
local Skills = require(script.Parent.Windows.Skills)
local Store = require(script.Parent.Windows.Store)
local Teleport = require(script.Parent.Windows.Teleport)

local player = Players.LocalPlayer
player:WaitForChild("leaderstats") -- data loaded
local roomState = ReplicatedStorage:WaitForChild("RoomState")

local C = Style.Colors
local U = Config.Ui
local T = U.Texts
local TOP = Config.Hud.TopLeftReserved.Y + 4 -- below the Roblox buttons
local LEFT = 14

local Hud = {}
Hud.OnAbility = nil -- (slot) set by the combat module: a tap on an ability slot
Hud.OnAttack = nil -- () set by the combat module: the big attack button

-- Inventory [G] and Status [C] share header tabs with the artifacts.
local Stats = require(script.Parent.Windows.Stats)
Window.Group({ { Window = Inventory.Window, Text = "Инвентарь" }, { Window = Artifacts.Window, Text = "Артефакты" }, { Window = Status.Window, Text = "Статус" }, { Window = Stats.Window, Text = "Статистика" } })

local function decode(attribute: string)
	local raw = player:GetAttribute(attribute)
	if type(raw) ~= "string" or raw == "" then
		return nil
	end
	local ok, value = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok then value else nil
end

---------------------------------------------------------------------
-- Profile (top left)
---------------------------------------------------------------------

local P = U.Profile
local profile = Style.Panel(Style.Gui, {
	Name = "Profile",
	Position = UDim2.fromOffset(LEFT, TOP),
	Size = UDim2.fromOffset(P.Width, P.Height),
	ZIndex = 5,
	Border = C.GoldDim,
	Cut = 10,
})

-- the profile opens the Статистика window
local profileButton = Instance.new("TextButton")
profileButton.Name = "OpenStats"
profileButton.Size = UDim2.fromScale(1, 1)
profileButton.BackgroundTransparency = 1
profileButton.Text = ""
profileButton.ZIndex = 9
profileButton.Parent = profile
profileButton.Activated:Connect(function()
	if Window.Current() == Stats.Window then
		Window.CloseAll()
	else
		Stats.Open()
	end
end)

-- the round avatar in a gold ring (sheet 02)
local avatarFrame = Instance.new("Frame")
avatarFrame.Name = "AvatarRing"
avatarFrame.Position = UDim2.fromOffset(10, 8)
avatarFrame.Size = UDim2.fromOffset(P.Avatar, P.Avatar)
avatarFrame.BackgroundColor3 = C.CardDark
avatarFrame.ZIndex = 6
avatarFrame.Parent = profile
Style.Corner(avatarFrame, UDim.new(1, 0))
Style.Stroke(avatarFrame, 2.5, C.Gold).LineJoinMode = Enum.LineJoinMode.Round -- a round ring, not a square
local avatar = Instance.new("ImageLabel")
avatar.Name = "Avatar"
avatar.Position = UDim2.fromOffset(3, 3)
avatar.Size = UDim2.new(1, -6, 1, -6)
avatar.BackgroundTransparency = 1
avatar.ZIndex = 7
avatar.Parent = avatarFrame
Style.Corner(avatar, UDim.new(1, 0))
task.spawn(function()
	local ok, image = pcall(function()
		return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
	end)
	if ok and image then
		avatar.Image = image
	else
		Icons.Make(avatarFrame, "user", 40, C.Muted, 8).Position = UDim2.fromOffset(13, 13)
	end
end)

-- "Ур. N" pill under the avatar
local badge = Style.Panel(profile, {
	Name = "LevelBadge",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(10 + P.Avatar / 2, 8 + P.Avatar),
	Size = UDim2.fromOffset(62, 22),
	ZIndex = 9,
	Fill = C.PanelDark,
	Transparency = 0,
	Border = C.Gold,
	Cut = 6,
	Thickness = 1.5,
})
local levelLabel = Style.Label(badge, "Ур. 1", 13, C.Gold, { Font = Style.FontTitle, Size = UDim2.fromScale(1, 1), ZIndex = 10 })

local x0 = 10 + P.Avatar + 14
local nameLabel = Style.Label(profile, player.DisplayName, 18, C.Text, {
	Font = Style.FontTitle,
	Position = UDim2.fromOffset(x0, 8),
	Size = UDim2.new(1, -x0 - 96, 0, 22),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	ZIndex = 6,
})
-- the crown right after the name
local crown = Icons.Make(profile, "crown", 16, C.Gold, 7)
local function placeCrown()
	crown.Position = UDim2.fromOffset(x0 + math.min(nameLabel.TextBounds.X, nameLabel.AbsoluteSize.X) + 6, 11)
end
nameLabel:GetPropertyChangedSignal("TextBounds"):Connect(placeCrown)
task.defer(placeCrown)
-- class and title under the name
local classLabel = Style.Label(profile, "", 12, C.Muted, {
	Position = UDim2.fromOffset(x0, 32),
	Size = UDim2.new(1, -x0 - 12, 0, 16),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	ZIndex = 6,
})
-- the best open gate rank as a pill on the right ("Ранг D")
local rankPill = Style.Panel(profile, {
	Name = "RankPill",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 9),
	Size = UDim2.fromOffset(78, 24),
	ZIndex = 7,
	Fill = C.PanelDark,
	Transparency = 0,
	Border = C.Gold,
	Cut = 6,
	Thickness = 1.5,
})
local rankLabel = Style.Label(rankPill, "", 13, C.Gold, { Font = Style.FontTitle, Size = UDim2.fromScale(1, 1), ZIndex = 8 })
-- the cyan XP bar with "XP a / b" (sheet 02)
local xpTrack, xpFill = Style.Bar(profile, {
	Position = UDim2.fromOffset(x0, 56),
	Size = UDim2.new(1, -x0 - 12, 0, 8),
	Color = C.Cyan,
	ZIndex = 6,
})
local _ = xpTrack
local xpText = Style.Label(profile, "", 11, C.Text, {
	Position = UDim2.fromOffset(x0, 67),
	Size = UDim2.new(1, -x0 - 12, 0, 14),
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 6,
})

local function bestRank(): string?
	local ranks = decode("GateRanks")
	local best
	if type(ranks) == "table" then
		for _, rank in ipairs(Config.Gates.Ranks) do
			if ranks[rank] then
				best = rank
			end
		end
	end
	return best
end

local function refreshProfile()
	local level = player:GetAttribute("Level") or 1
	local xp = player:GetAttribute("Xp") or 0
	local xpNext = math.max(1, player:GetAttribute("XpNext") or 100)
	levelLabel.Text = "Ур. " .. level
	Style.Tween(xpFill, 0.3, { Size = UDim2.fromScale(math.clamp(xp / xpNext, 0, 1), 1) })
	xpText.Text = ("XP  %s / %s"):format(Format.Number(xp), Format.Number(xpNext))
	local classId = player:GetAttribute("Class") or ""
	local classDef = Config.ClassById and Config.ClassById[classId]
	local rank = Config.RankFor(level)
	local title = player:GetAttribute("Title")
	local shown = if type(title) == "string" and title ~= "" then title else rank.Name
	classLabel.Text = (if classDef then classDef.Name else T.NoClass) .. "  ·  " .. shown
	local gate = bestRank()
	rankPill.Visible = gate ~= nil
	if gate then
		rankLabel.Text = "Ранг " .. gate
		local color = Config.HubIsland.GateRing.RankColors[gate] or C.Gold
		rankLabel.TextColor3 = color
	end
end
for _, attribute in ipairs({ "Level", "Xp", "XpNext", "Class", "Title", "GateRanks" }) do
	player:GetAttributeChangedSignal(attribute):Connect(refreshProfile)
end
refreshProfile()

---------------------------------------------------------------------
-- Icon bar (under the profile)
---------------------------------------------------------------------

local B = U.BarButton
local NAV = U.Nav
local bar = Instance.new("Frame")
bar.Name = "IconBar"
bar.Position = UDim2.fromOffset(LEFT, TOP + P.Height + 8)
bar.Size = UDim2.fromOffset(NAV.Width, (NAV.Height + NAV.Gap) * #U.Bar)
bar.BackgroundTransparency = 1
bar.ZIndex = 5
bar.Parent = Style.Gui
local barLayout = Instance.new("UIListLayout")
barLayout.FillDirection = Enum.FillDirection.Vertical
barLayout.Padding = UDim.new(0, NAV.Gap)
barLayout.SortOrder = Enum.SortOrder.LayoutOrder
barLayout.Parent = bar

local actions = {
	Inventory = { Open = Inventory.Open, Windows = { Inventory.Window, Artifacts.Window } },
	Status = { Open = Status.Open, Windows = { Status.Window } },
	Skills = { Open = Skills.Open, Windows = { Skills.Window } },
	Quests = { Open = Reward.OpenQuests, Windows = { Reward.Window } },
	Shop = { Open = function()
		Store.Open()
	end, Windows = { Store.Window } },
	Teleport = { Open = Teleport.Open, Windows = { Teleport.Window } },
	Afk = { Open = function()
		require(script.Parent.Parent.Afk).Toggle()
	end, Windows = {} },
	Settings = { Open = Settings.Open, Windows = { Settings.Window } },
}

-- One row of the panel (sheet 02): icon, name, [key]; a red badge.
local function navButton(parent, def, order)
	local button = Instance.new("TextButton")
	button.Name = def.Id
	button.LayoutOrder = order
	button.Size = UDim2.fromOffset(NAV.Width, NAV.Height)
	button.BackgroundTransparency = 1
	button.Text = ""
	button.AutoButtonColor = false
	button.ZIndex = 6
	button.Parent = parent
	local shape = Style.Chamfer(button, { Fill = C.PanelDark, Transparency = U.PanelTransparency, Border = C.Line, Cut = 6, Thickness = 1.5 })
	local key, icon
	if NAV.IconOnly then
		-- a square with the icon in the middle and the key small in the corner
		icon = Icons.Make(button, def.Icon, 22, C.Text, 7)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		key = Style.Label(button, if def.Key then def.Key.Name else "", 10, C.GoldDim, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -2), Size = UDim2.fromOffset(16, 12), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 7 })
		key.Visible = not Style.IsTouch()
		button:SetAttribute("Tip", def.Label)
	else
		icon = Icons.Make(button, def.Icon, 20, C.Text, 7)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, 10, 0.5, 0)
		Style.Label(button, def.Label, 14, C.Text, { Font = Style.FontTitle, Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -78, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 7 })
		key = Style.Label(button, if def.Key then "[" .. def.Key.Name .. "]" else "", 11, C.GoldDim, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.new(0, 36, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 7 })
		key.Visible = not Style.IsTouch()
	end
	local badge = Instance.new("Frame")
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.fromOffset(if NAV.IconOnly then NAV.Width - 4 else 28, if NAV.IconOnly then 4 else 8)
	badge.Size = UDim2.fromOffset(16, 16)
	badge.BackgroundColor3 = C.Red
	badge.BorderSizePixel = 0
	badge.Visible = false
	badge.ZIndex = 9
	badge.Parent = button
	Style.Corner(badge, UDim.new(1, 0))
	local badgeText = Style.Label(badge, "", 10, C.Text, { Font = Style.FontTitle, Size = UDim2.fromScale(1, 1), ZIndex = 10 })
	local api = {}
	local active = false
	function api.SetActive(on: boolean)
		active = on
		shape.SetBorder(if on then C.Gold else C.Line)
		Icons.Set(icon, def.Icon, if on then C.Gold else C.Text)
	end
	function api.Badge(n: number)
		badge.Visible = n > 0
		badgeText.Text = if n > 9 then "9+" else tostring(n)
	end
	-- icon-only: the name shows next to the button while the mouse is on it
	local tip
	if NAV.IconOnly then
		tip = Style.Plate(button, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 8, 0.5, 0), Size = UDim2.fromOffset(120, 28), ZIndex = 20 })
		tip.Visible = false
		Style.Label(tip, def.Label, 13, C.Text, { Font = Style.FontTitle, Size = UDim2.fromScale(1, 1), ZIndex = 21 })
	end
	button.MouseEnter:Connect(function()
		shape.SetBorder(C.GoldDim)
		if tip then
			tip.Visible = true
		end
	end)
	button.MouseLeave:Connect(function()
		shape.SetBorder(if active then C.Gold else C.Line)
		if tip then
			tip.Visible = false
		end
	end)
	return button, api
end

local barButtons = {} -- [id] = api
for order, def in ipairs(U.Bar) do
	local button, api = navButton(bar, def, order)
	barButtons[def.Id] = api
	local action = actions[def.Id]
	button.Activated:Connect(function()
		-- close only when THIS window is the one on screen (windows that
		-- share header tabs used to close each other)
		for _, w in ipairs(action.Windows) do
			if w.IsOpen and w.IsOpen() then
				Window.CloseAll()
				return
			end
		end
		action.Open()
	end)
end

Window.OnChanged = function(open)
	for id, action in pairs(actions) do
		local active = false
		for _, w in ipairs(action.Windows) do
			if w == open then
				active = true
			end
		end
		barButtons[id].SetActive(active)
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	for _, def in ipairs(U.Bar) do
		if def.Key and input.KeyCode == def.Key then
			local action = actions[def.Id]
			for _, w in ipairs(action.Windows) do
				if w.IsOpen and w.IsOpen() then
					Window.CloseAll()
					return
				end
			end
			action.Open()
			return
		end
	end
end)

local function refreshBadges()
	local _ = B
	barButtons.Status.Badge(player:GetAttribute("StatPoints") or 0)
	barButtons.Skills.Badge(player:GetAttribute("SkillPoints") or 0)
	barButtons.Quests.Badge(if player:GetAttribute("RewardReady") then 1 else (player:GetAttribute("QuestsReady") or 0))
end
for _, attribute in ipairs({ "SkillPoints", "StatPoints", "RewardReady", "QuestsReady" }) do
	player:GetAttributeChangedSignal(attribute):Connect(refreshBadges)
end
refreshBadges()

---------------------------------------------------------------------
-- Quest tracker (left, under the bar)
---------------------------------------------------------------------

-- sheet 02: "ЗАДАНИЯ (2/3)" with a fold arrow; rows with a check box,
-- the quest title and its task with the progress. The story quest first,
-- then the daily quests (DailyTracker). A click opens Задания.
local TW, TROW = 270, 44
local tracker = Style.Panel(Style.Gui, {
	Name = "QuestTracker",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, U.TrackerTop),
	Size = UDim2.fromOffset(TW, 36 + 3 * TROW),
	ZIndex = 5,
	Border = C.GoldDim,
	Cut = 8,
})
local trackerButton = Instance.new("TextButton")
trackerButton.Size = UDim2.new(1, -40, 1, 0)
trackerButton.BackgroundTransparency = 1
trackerButton.Text = ""
trackerButton.ZIndex = 9
trackerButton.Parent = tracker
trackerButton.Activated:Connect(function()
	actions.Quests.Open()
end)
local trackerTitle = Style.Label(tracker, T.Quest, 14, C.Gold, { Font = Style.FontTitle, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -50, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
local folded = false
local foldButton = Instance.new("TextButton")
foldButton.AnchorPoint = Vector2.new(1, 0)
foldButton.Position = UDim2.new(1, -6, 0, 4)
foldButton.Size = UDim2.fromOffset(28, 26)
foldButton.BackgroundTransparency = 1
foldButton.Text = ""
foldButton.ZIndex = 10
foldButton.Parent = tracker
local foldIcon = Icons.Make(foldButton, "chevron", 18, C.Gold, 11)
foldIcon.AnchorPoint = Vector2.new(0.5, 0.5)
foldIcon.Position = UDim2.fromScale(0.5, 0.5)
Style.Rule(tracker, { Position = UDim2.fromOffset(10, 31), Size = UDim2.new(1, -20, 0, 1), ZIndex = 6 })
local questRows = {}
for i = 1, 3 do
	local row = Instance.new("Frame")
	row.Position = UDim2.fromOffset(0, 34 + (i - 1) * TROW)
	row.Size = UDim2.new(1, 0, 0, TROW)
	row.BackgroundTransparency = 1
	row.ZIndex = 6
	row.Parent = tracker
	local box = Instance.new("Frame")
	box.Position = UDim2.fromOffset(12, 8)
	box.Size = UDim2.fromOffset(18, 18)
	box.BackgroundColor3 = C.CardDark
	box.ZIndex = 6
	box.Parent = row
	local boxStroke = Style.Stroke(box, 1.5, C.Muted)
	local check = Icons.Make(box, "check", 16, C.Green, 7)
	check.AnchorPoint = Vector2.new(0.5, 0.5)
	check.Position = UDim2.fromScale(0.5, 0.5)
	local title = Style.Label(row, "", 13, C.Text, { Font = Style.FontTitle, Position = UDim2.fromOffset(38, 4), Size = UDim2.new(1, -48, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 })
	local text = Style.Label(row, "", 11, C.Muted, { Position = UDim2.fromOffset(38, 22), Size = UDim2.new(1, -48, 0, 16), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 })
	questRows[i] = { row = row, box = box, stroke = boxStroke, check = check, title = title, text = text }
end

local lastQuest, lastReady = nil, false
local function refreshTracker()
	local entries = {}
	local q = decode("Tracker")
	if type(q) == "table" and q.Title then
		local ST = Config.System.Texts
		if lastQuest ~= nil and q.Title ~= lastQuest then
			SystemNotice.Show(ST.NewQuest, { q.Title })
		elseif lastQuest == q.Title and q.Ready and not lastReady then
			SystemNotice.Show(ST.QuestDone, { q.Title }, "gold")
		end
		lastQuest, lastReady = q.Title, q.Ready == true
		local target = math.max(1, tonumber(q.Target) or 1)
		local progress = math.clamp(tonumber(q.Progress) or 0, 0, target)
		table.insert(entries, { Title = q.Title, Text = ("%s (%d/%d)"):format(q.Text or "", progress, target), Done = q.Ready == true })
	end
	local daily = decode("DailyTracker")
	local done, total = 0, 0
	if type(daily) == "table" then
		for _, d in ipairs(daily) do
			total += 1
			if d.Done then
				done += 1
			end
		end
		-- unfinished first, so the tracker shows what is left to do
		local sorted = table.clone(daily)
		table.sort(sorted, function(a, b)
			return (a.Done and 1 or 0) < (b.Done and 1 or 0)
		end)
		for _, d in ipairs(sorted) do
			if #entries < (U.TrackerRows or 3) then
				table.insert(entries, { Title = T.Daily or "Ежедневное", Text = ("%s (%d/%d)"):format(d.Text, d.Progress or 0, d.Target or 1), Done = d.Done == true })
			end
		end
	end
	trackerTitle.Text = ("%s (%d/%d)"):format(Style.Upper(T.QuestsTitle or "Задания"), done, total)
	local shown = if folded then 0 else #entries
	for i, ui in ipairs(questRows) do
		local e = entries[i]
		ui.row.Visible = e ~= nil and not folded
		if e then
			ui.title.Text = e.Title
			ui.text.Text = e.Text
			ui.check.Visible = e.Done
			ui.stroke.Color = if e.Done then C.Green else C.Muted
			ui.title.TextColor3 = if e.Done then C.Muted else C.Text
		end
	end
	if #entries == 0 and not folded then
		questRows[1].row.Visible = true
		questRows[1].title.Text = T.NoQuest
		questRows[1].text.Text = ""
		questRows[1].check.Visible = false
		shown = 1
	end
	tracker.Size = UDim2.fromOffset(TW, 36 + shown * TROW + (if shown > 0 then 4 else 0))
	-- in a gate the run panel is the goal: no quest list on screen
	tracker.Visible = player:GetAttribute("Zone") ~= "Dungeon"
	foldIcon.Rotation = if folded then 180 else 0
end
foldButton.Activated:Connect(function()
	folded = not folded
	refreshTracker()
end)
player:GetAttributeChangedSignal("Tracker"):Connect(refreshTracker)
player:GetAttributeChangedSignal("DailyTracker"):Connect(refreshTracker)
player:GetAttributeChangedSignal("Zone"):Connect(refreshTracker)
refreshTracker()

---------------------------------------------------------------------
-- Objective (top center) and the dungeon damage hint
---------------------------------------------------------------------

local objective = Style.Label(Style.Gui, "", 20, C.Text, {
	Name = "Objective",
	Font = Style.FontTitle,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, TOP),
	Size = UDim2.fromOffset(600, 26),
	ZIndex = 5,
})
local objectiveScale = Instance.new("UIScale")
objectiveScale.Parent = objective

-- Second line: your damage vs the room's recommended damage.
local hintPlate = Style.Plate(Style.Gui, {
	Name = "Hint",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, TOP + 32),
	Size = UDim2.fromOffset(320, 28),
	ZIndex = 5,
})
local hintLabel = Style.Label(hintPlate, "", 14, C.Text, { Size = UDim2.fromScale(1, 1), ZIndex = 6 })
hintPlate.Visible = false

local hintRoom = nil
local function refreshHint()
	-- the gate runs show waves instead (GateHud); the old room hint is off
	if true then
		hintPlate.Visible = false
		return
	end
	if not hintRoom then
		hintPlate.Visible = false
		return
	end
	-- the goal is the next record room when the current one is far below it
	local reached = player:GetAttribute("RoomReached") or 0
	local goal = math.max(hintRoom, math.min(Config.Dungeon.Rooms, reached + 1))
	local recommended = Config.RecommendedDamage(goal)
	local mine = player:GetAttribute("ClickPower") or 1
	local enough = mine >= recommended
	hintLabel.Text = Config.Hud.DamageHint:format(Format.Number(mine), goal, Format.Number(recommended))
	hintLabel.TextColor3 = if enough then C.Green else Color3.fromRGB(240, 110, 100)
	hintPlate.Visible = true
end
player:GetAttributeChangedSignal("ClickPower"):Connect(refreshHint)

-- The objective line shows for a few seconds when the goal changes
-- (entering the hub, a new quest) and fades out: the lasting goal lives
-- in the quest tracker (Config.Hud.ObjectiveSeconds).
local currentRoomAlive = nil
local shownGoal = nil
local hideToken = 0
local function setObjective(text)
	if Config.Hud.ObjectiveSeconds <= 0 or shownGoal == text then
		return -- 22.11: off - less text on screen, the tracker holds the goal
	end
	shownGoal = text
	objective.Text = Style.Upper(text)
	objective.TextTransparency = 0
	objective.Visible = true
	objectiveScale.Scale = 1.15
	Style.Tween(objectiveScale, 0.25, { Scale = 1 })
	hideToken += 1
	local token = hideToken
	task.delay(Config.Hud.ObjectiveSeconds, function()
		if token == hideToken then
			Style.Tween(objective, 0.5, { TextTransparency = 1 })
			task.delay(0.55, function()
				if token == hideToken then
					objective.Visible = false
				end
			end)
		end
	end)
end
objective.Visible = false

local function refreshObjective()
	local zone = player:GetAttribute("Zone")
	if zone == "Dungeon" then
		-- GateHud shows the sections there
		hideToken += 1
		objective.Visible = false
		shownGoal = nil
		return
	end
	setObjective(Config.Hud.Objectives.Hub)
end

-- A new quest in the tracker is a new goal: show its title for a moment.
local lastQuest = nil
player:GetAttributeChangedSignal("Tracker"):Connect(function()
	local ok, q = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("Tracker") or "")
	local title = ok and type(q) == "table" and q.Title or nil
	if title and title ~= lastQuest and player:GetAttribute("Zone") ~= "Dungeon" then
		if lastQuest ~= nil then
			setObjective(Config.Hud.Objectives.Quest:format(title))
		end
	end
	lastQuest = title
end)

-- Hud.SetCurrentRoom is called by Zone.luau with the room the player stands in.
local currentRoom = nil
local roomAlive = {}
function Hud.SetCurrentRoom(room: number?)
	currentRoom = room
	currentRoomAlive = if room then roomAlive[room] else nil
	hintRoom = room
	refreshHint()
	refreshObjective()
end
roomState.OnClientEvent:Connect(function(room, alive)
	roomAlive[room] = alive
	if room == currentRoom then
		currentRoomAlive = alive
		refreshObjective()
	end
end)
player:GetAttributeChangedSignal("Zone"):Connect(refreshObjective)
player:GetAttributeChangedSignal("RoomReached"):Connect(refreshObjective)
refreshObjective()

-- Timed x2 boosts (under the objective).
local boostLabel = Style.Label(Style.Gui, "", 13, C.Gold, {
	Name = "Boost",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, TOP + 64),
	Size = UDim2.fromOffset(420, 18),
	ZIndex = 5,
})
boostLabel.Visible = false
task.spawn(function()
	while true do
		local parts = {}
		for _, kind in ipairs(Config.BoostKinds) do
			local left = (player:GetAttribute("Boost" .. kind) or 0) - os.time()
			if left > 0 then
				table.insert(parts, ("x2 %s %d:%02d"):format(Config.BoostNames[kind], left // 60, left % 60))
			end
		end
		boostLabel.Text = Style.Upper(table.concat(parts, "   ·   "))
		boostLabel.Visible = #parts > 0
		task.wait(1)
	end
end)

---------------------------------------------------------------------
-- Top right: settings, sound
---------------------------------------------------------------------

-- (sound and music: the Settings window)

---------------------------------------------------------------------
-- Bottom center: HP + ability slots
---------------------------------------------------------------------

local S = U.AbilitySize
local bottom = Instance.new("Frame")
bottom.Name = "BottomCenter"
bottom.AnchorPoint = Vector2.new(0.5, 1)
bottom.Position = UDim2.new(0.5, 0, 1, -14)
bottom.Size = UDim2.fromOffset(U.HealthWidth, 24)
bottom.BackgroundTransparency = 1
bottom.Parent = Style.Gui

-- bottom right (sheet 02): a big attack button, Q / E / R on an arc
-- around it, dash and block next to them
local AC = U.Actions
local slotRow = Instance.new("Frame")
slotRow.Name = "Abilities"
slotRow.AnchorPoint = Vector2.new(1, 1)
slotRow.Position = UDim2.new(1, -16, 1, -30) -- room for the key plates under the rings
slotRow.Size = UDim2.fromOffset(AC.Width, AC.Height)
slotRow.BackgroundTransparency = 1
slotRow.Parent = Style.Gui
local attack = Instance.new("TextButton")
attack.Name = "Attack"
attack.AnchorPoint = Vector2.new(0.5, 0.5)
attack.Position = UDim2.fromOffset(AC.Width - AC.Attack / 2, AC.Height - AC.Attack / 2)
attack.Size = UDim2.fromOffset(AC.Attack, AC.Attack)
attack.BackgroundColor3 = C.PanelDark
attack.BackgroundTransparency = 0.1
attack.Text = ""
attack.AutoButtonColor = false
attack.ZIndex = 6
attack.Parent = slotRow
Style.Corner(attack, UDim.new(1, 0))
local attackStroke = Instance.new("UIStroke")
attackStroke.Color = C.Gold
attackStroke.Thickness = 3
attackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
attackStroke.Parent = attack
local attackIcon = Icons.Make(attack, "sword", math.floor(AC.Attack * 0.5), C.Gold, 7)
attackIcon.AnchorPoint = Vector2.new(0.5, 0.5)
attackIcon.Position = UDim2.fromScale(0.5, 0.5)
local function refreshAttackIcon()
	local class = Config.ClassById[player:GetAttribute("Class") or ""]
	Icons.Set(attackIcon, if class then class.Icon else "sword", C.Gold)
end
player:GetAttributeChangedSignal("Class"):Connect(refreshAttackIcon)
refreshAttackIcon()
attack.Activated:Connect(function()
	if Hud.OnAttack then
		Hud.OnAttack()
	end
end)

local slots = {} -- [slot] = { button, icon, shade, timer, keyLabel, shape }
for order, def in ipairs(U.AbilitySlots) do
	local button = Instance.new("TextButton")
	button.Name = "Slot_" .. def.Slot
	button.LayoutOrder = order
	local at = AC.Slots[def.Slot] or { 0, 0 }
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromOffset(AC.Width - AC.Attack / 2 + at[1], AC.Height - AC.Attack / 2 + at[2])
	button.Size = UDim2.fromOffset(S, S)
	button.BackgroundTransparency = 1
	button.Text = ""
	button.AutoButtonColor = false
	button.ZIndex = 6
	button.Parent = slotRow
	-- round buttons with a gold ring (sheet 02)
	button.BackgroundColor3 = C.PanelDark
	button.BackgroundTransparency = 0.12
	Style.Corner(button, UDim.new(1, 0))
	local ring = Style.Stroke(button, 2.5, C.Line)
	ring.LineJoinMode = Enum.LineJoinMode.Round
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local shape = {
		SetBorder = function(color: Color3)
			ring.Color = color
		end,
	}
	local icon = Icons.Make(button, def.Icon or "lock", math.floor(S * 0.5), C.Line, 7)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	local shade = Instance.new("Frame")
	shade.Name = "Cooldown"
	shade.AnchorPoint = Vector2.new(0.5, 0.5)
	shade.Position = UDim2.fromScale(0.5, 0.5)
	shade.Size = UDim2.fromScale(0, 0)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.35
	shade.BorderSizePixel = 0
	shade.ZIndex = 8
	shade.Parent = button
	Style.Corner(shade, UDim.new(1, 0))
	local timer = Style.Label(button, "", 18, C.Text, { Font = Style.FontTitle, Size = UDim2.fromScale(1, 1), ZIndex = 9 })
	-- the key in a small dark plate at the bottom of the ring
	local keyLabel = Style.Label(button, def.Label or def.Slot, 11, C.Gold, {
		Font = Style.FontTitle,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, -1),
		Size = UDim2.fromOffset(if #(def.Label or def.Slot) > 1 then 36 else 20, 16),
		BackgroundTransparency = 0,
		BackgroundColor3 = C.PanelDark,
		ZIndex = 9,
	})
	Style.Corner(keyLabel, UDim.new(0, 4))
	Style.Stroke(keyLabel, 1, C.GoldDim).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	keyLabel.Visible = not Style.IsTouch()
	slots[def.Slot] = { button = button, icon = icon, shade = shade, timer = timer, keyLabel = keyLabel, shape = shape, def = def }
	button.Activated:Connect(function()
		if Hud.OnAbility then
			Hud.OnAbility(def.Slot)
		end
	end)
end

local function refreshLoadout()
	local loadout = decode("Loadout") or {}
	local classId = player:GetAttribute("Class") or ""
	local shown = 0
	for slot, ui in pairs(slots) do
		local visible = ui.def.Class == nil or ui.def.Class == classId
		ui.button.Visible = visible
		if visible then
			shown += 1
		end
		local entry = loadout[slot]
		local fixed = (slot == "Dash" or slot == "Block") and classId ~= ""
		local filled = (type(entry) == "table" and entry.Icon ~= nil) or fixed
		local iconName = if type(entry) == "table" and entry.Icon then entry.Icon else (ui.def.Icon or "lock")
		local active = slot == "Block" and player:GetAttribute("Blocking") == true
		Icons.Set(ui.icon, iconName, if active then C.Gold elseif filled then C.Text else C.Line)
		ui.shape.SetBorder(if active then C.Gold elseif filled then C.GoldDim else C.Line)
	end
	local _ = shown
end
player:GetAttributeChangedSignal("Loadout"):Connect(refreshLoadout)
player:GetAttributeChangedSignal("Class"):Connect(refreshLoadout)
player:GetAttributeChangedSignal("Blocking"):Connect(refreshLoadout)
refreshLoadout()

-- Cooldowns (every frame, cheap).
RunService.RenderStepped:Connect(function()
	local now = Workspace:GetServerTimeNow()
	for slot, ui in pairs(slots) do
		local readyAt = player:GetAttribute("Ready_" .. slot) or 0
		local total = math.max(0.1, player:GetAttribute("CooldownMax_" .. slot) or 1)
		local left = readyAt - now
		if left > 0 then
			local k = math.clamp(left / total, 0, 1)
			ui.shade.Size = UDim2.fromScale(0.35 + 0.65 * k, 0.35 + 0.65 * k)
			ui.timer.Text = if left >= 1 then tostring(math.ceil(left)) else string.format("%.1f", left)
		else
			ui.shade.Size = UDim2.fromScale(0, 0)
			ui.timer.Text = ""
		end
	end
end)

-- HP bar
-- sheet 02: a dark plate with "HP" on the left, the green bar after it
local hpPlate = Style.Panel(bottom, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 4), Size = UDim2.new(1, 12, 0, 30), Fill = C.PanelDark, Border = C.GoldDim, Cut = 8, ZIndex = 5 })
Style.Label(hpPlate, "HP", 15, C.Text, { Font = Style.FontTitle, Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(36, 30), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
local hpTrack, hpFill, hpText = Style.Bar(bottom, {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, 0, 1, -1),
	Size = UDim2.new(1, -44, 0, 20),
	Color = U.HealthColor, -- green like sheet 02
	Border = C.GoldDim,
	ZIndex = 6,
	TextSize = 13,
})
local _ = hpTrack
local function refreshHealth()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local ratio = math.clamp(humanoid.Health / math.max(1, humanoid.MaxHealth), 0, 1)
		hpFill.Size = UDim2.fromScale(ratio, 1)
		hpText.Text = ("%d / %d"):format(math.floor(humanoid.Health + 0.5), humanoid.MaxHealth)
	end
end
local function watchCharacter(character)
	local humanoid = character:WaitForChild("Humanoid")
	humanoid.HealthChanged:Connect(refreshHealth)
	humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(refreshHealth)
	refreshHealth()
end
player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	task.spawn(watchCharacter, player.Character)
end

---------------------------------------------------------------------
-- Bottom left: credits and Кристаллы
---------------------------------------------------------------------

-- The wallet, top right (sheet 02): three pills - Нано-кредиты,
-- Нано-ядра, Кристаллы - each with its value and a gold "+" (opens the
-- shop on the matching tab).
local walletBar = Instance.new("Frame")
walletBar.Name = "Wallet"
walletBar.AnchorPoint = Vector2.new(1, 0)
walletBar.Position = UDim2.new(1, -14, 0, 10)
walletBar.Size = UDim2.fromOffset(3 * 156 + 2 * 8, 40)
walletBar.BackgroundTransparency = 1
walletBar.Parent = Style.Gui
local walletLayout = Instance.new("UIListLayout")
walletLayout.FillDirection = Enum.FillDirection.Horizontal
walletLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
walletLayout.Padding = UDim.new(0, 8)
walletLayout.SortOrder = Enum.SortOrder.LayoutOrder
walletLayout.Parent = walletBar

local function walletPill(order: number, icon: string, color: Color3, attribute: string, tab: string)
	local pill = Style.Panel(walletBar, {
		Name = attribute,
		LayoutOrder = order,
		Size = UDim2.fromOffset(156, 40),
		ZIndex = 5,
		Border = C.GoldDim,
		Cut = 8,
	})
	local mark = Icons.Make(pill, icon, 24, color, 6)
	mark.AnchorPoint = Vector2.new(0, 0.5)
	mark.Position = UDim2.new(0, 10, 0.5, 0)
	local value = Style.Label(pill, "0", 18, C.Text, {
		Font = Style.FontTitle,
		Position = UDim2.fromOffset(40, 0),
		Size = UDim2.new(1, -82, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 6,
	})
	local plus = Style.IconButton(pill, { Icon = "plus", Size = 30, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -5, 0.5, 0), ZIndex = 7, Cut = 5 })
	plus.Activated:Connect(function()
		Store.Open(tab)
	end)
	local scale = Instance.new("UIScale")
	scale.Parent = value
	local last = player:GetAttribute(attribute) or 0
	local function refreshValue()
		local v = player:GetAttribute(attribute) or 0
		value.Text = Format.Number(v)
		if v > last then
			scale.Scale = 1.15
			Style.Tween(scale, 0.25, { Scale = 1 })
		end
		last = v
	end
	player:GetAttributeChangedSignal(attribute):Connect(refreshValue)
	refreshValue()
	return pill
end
local credits = walletPill(1, "credits", C.Gold, "Credits", "Market")
walletPill(2, "core", C.Cyan, "Cores", "Market")
walletPill(3, "crystal", Config.Crystals.Color, "Crystals", "Crystals")
local _ = credits

-- Playtime gift (EngageService): above the wallet, the next gift and a
-- timer; when ready it glows gold and a click claims it.
local GF = Config.Gifts
local gift = Instance.new("TextButton")
gift.Name = "Gift"
gift.AnchorPoint = Vector2.new(0, 1)
gift.Position = UDim2.new(0, LEFT, 1, -14)
gift.Size = UDim2.fromOffset(250, 36)
gift.BackgroundTransparency = 1
gift.Text = ""
gift.ZIndex = 5
gift.Parent = Style.Gui
local giftShape = Style.Chamfer(gift, { Fill = C.PanelDark, Transparency = 0.12, Border = C.Line, Cut = 6, Thickness = 1.5 })
local giftIcon = Icons.Make(gift, "chest", 20, C.Gold, 6)
giftIcon.AnchorPoint = Vector2.new(0, 0.5)
giftIcon.Position = UDim2.new(0, 12, 0.5, 0)
local giftText = Style.Label(gift, "", 14, C.Text, { Font = Style.FontTitle, Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -50, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
local giftPulse = Instance.new("UIScale")
giftPulse.Parent = gift
local giftReady = false
local function rewardOf(def): string
	local parts = {}
	if def.Crystals then
		table.insert(parts, def.Crystals .. " крист.")
	end
	if def.Credits then
		table.insert(parts, Format.Number(def.Credits) .. " кр.")
	end
	if def.Cores then
		table.insert(parts, def.Cores .. " ядер")
	end
	return table.concat(parts, " + ")
end
local giftPlayed, giftClock = 0, os.clock()
local function refreshGift()
	local index = player:GetAttribute("GiftNext") or 0
	local def = GF.List[index]
	gift.Visible = def ~= nil and player:GetAttribute("Zone") ~= "Dungeon"
	if not def then
		return
	end
	local left = (player:GetAttribute("GiftAt") or 0) - (giftPlayed + (os.clock() - giftClock))
	giftReady = left <= 0
	if giftReady then
		giftText.Text = GF.Texts.Ready .. "  " .. rewardOf(def)
		giftText.TextColor3 = C.Gold
		giftShape.SetBorder(C.Gold)
	else
		local s = math.max(0, math.ceil(left))
		giftText.Text = GF.Texts.Next:format(("%d:%02d"):format(s // 60, s % 60)) .. "  ·  " .. rewardOf(def)
		giftText.TextColor3 = C.Text
		giftShape.SetBorder(C.Line)
	end
end
player:GetAttributeChangedSignal("GiftPlayed"):Connect(function()
	giftPlayed = player:GetAttribute("GiftPlayed") or 0
	giftClock = os.clock()
	refreshGift()
end)
player:GetAttributeChangedSignal("GiftNext"):Connect(refreshGift)
player:GetAttributeChangedSignal("Zone"):Connect(refreshGift)
task.spawn(function()
	while true do
		task.wait(1)
		refreshGift()
		if giftReady and gift.Visible then
			giftPulse.Scale = 1.06
			Style.Tween(giftPulse, 0.5, { Scale = 1 })
		end
	end
end)
gift.Activated:Connect(function()
	if not giftReady then
		Popups.Toast(giftText.Text, "gold")
		return
	end
	task.spawn(function()
		local ok, message = ReplicatedStorage:WaitForChild("Engage"):InvokeServer("Gift")
		if not ok then
			Popups.Toast(message or "", "bad")
		end
	end)
end)

---------------------------------------------------------------------
-- Bottom right: ИГРАТЬ / В ХАБ
---------------------------------------------------------------------

local play = Instance.new("TextButton")
play.Name = "Play"
play.AnchorPoint = Vector2.new(1, 1)
play.Position = UDim2.new(1, -16, 1, -(AC.Height + 22))
play.Size = UDim2.fromOffset(170, 46)
play.BackgroundTransparency = 1
play.Text = ""
play.AutoButtonColor = false
play.ZIndex = 6
play.Parent = Style.Gui
local playShape = Style.Chamfer(play, { Fill = C.Gold, Transparency = 0, Border = Color3.fromRGB(255, 230, 150), Cut = 12, Thickness = 2 })
local playGradient = {} -- the body pieces get a vertical gradient
for _, f in ipairs(playShape.Body) do
	if not f:FindFirstChildOfClass("UIGradient") then
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Color = ColorSequence.new(Color3.fromRGB(255, 214, 104), Color3.fromRGB(196, 146, 40))
		g.Parent = f
		table.insert(playGradient, g)
	end
end
local playIcon = Icons.Make(play, "play", 26, Color3.fromRGB(28, 22, 10), 8)
playIcon.AnchorPoint = Vector2.new(0, 0.5)
playIcon.Position = UDim2.new(0, 22, 0.5, 0)
local playLabel = Style.Label(play, U.Play.Text, 20, Color3.fromRGB(28, 22, 10), {
	Font = Style.FontTitle,
	Position = UDim2.fromOffset(56, 0),
	Size = UDim2.new(1, -66, 1, 0),
	ZIndex = 8,
})
playLabel:FindFirstChildOfClass("UIStroke").Enabled = false
local playScale = Instance.new("UIScale")
playScale.Parent = play
play.MouseButton1Down:Connect(function()
	Style.Tween(playScale, 0.06, { Scale = 0.96 })
end)
play.MouseButton1Up:Connect(function()
	Style.Tween(playScale, 0.12, { Scale = 1 })
end)
play.MouseLeave:Connect(function()
	Style.Tween(playScale, 0.12, { Scale = 1 })
end)

local function inDungeon(): boolean
	return player:GetAttribute("Zone") == "Dungeon"
end
local function refreshPlay()
	play.Visible = player:GetAttribute("Zone") ~= "Afk" -- the AFK panel has its own "Выйти"
	local back = inDungeon()
	playLabel.Text = if back then U.Play.Back else U.Play.Text
	local dark = Color3.fromRGB(28, 22, 10)
	if back then
		playShape.SetFill(Color3.fromRGB(40, 36, 30), 0.05)
		playShape.SetBorder(C.GoldDim)
		for _, g in ipairs(playGradient) do
			g.Enabled = false
		end
		playLabel.TextColor3 = C.Gold
		Icons.Set(playIcon, "back", C.Gold)
	else
		playShape.SetFill(C.Gold, 0)
		playShape.SetBorder(Color3.fromRGB(255, 230, 150))
		for _, g in ipairs(playGradient) do
			g.Enabled = true
		end
		playLabel.TextColor3 = dark
		Icons.Set(playIcon, "play", dark)
	end
end
player:GetAttributeChangedSignal("Zone"):Connect(refreshPlay)
refreshPlay()

local backKey = Style.Label(play, "[" .. U.Play.BackKey.Name .. "]", 11, C.GoldDim, {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -8, 1, -4),
	Size = UDim2.fromOffset(30, 12),
	TextXAlignment = Enum.TextXAlignment.Right,
	ZIndex = 8,
})
local function refreshBackKey()
	backKey.Visible = inDungeon() and not Style.IsTouch()
end
player:GetAttributeChangedSignal("Zone"):Connect(refreshBackKey)
refreshBackKey()

play.Activated:Connect(function()
	Style.PlaySound("Ui", 1, 0.4)
	if inDungeon() then
		Gates.Go("Hub")
	else
		Gates.Open()
	end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == U.Play.BackKey and inDungeon() then
		Gates.Go("Hub")
	end
end)

---------------------------------------------------------------------
-- Level up: the window "[СИСТЕМА] УРОВЕНЬ ПОВЫШЕН" (ui/LevelUp.luau);
-- "Распределить" opens Статус
---------------------------------------------------------------------

require(script.Parent.LevelUp).OnSpend = function()
	Status.Open()
end

return Hud
