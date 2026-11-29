--[[
	Store.luau
	"Магазин". Tabs (Config.Store.Tabs): Эксклюзивы (gear that grows with
	the player, 3D item icons) / Кейсы (a weapon of your class, odds on the
	card, a roulette when opened) / Способности (any class, Q / E / R) /
	Рынок (Чёрный рынок for credits, MarketService) / Кристаллы / Пассы /
	Бусты / Смена класса (Robux). Every card
	shows icon, name, what it gives and the price. Items whose
	id in Config is still 0 show a grey "Скоро" button. Buying opens the
	Roblox purchase prompt; the server grants it (passes: Passes.luau,
	products: StoreService ProcessReceipt) and confirms with a toast.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Format = require(ReplicatedStorage.Shared.Format)
local Items = require(ReplicatedStorage.Shared.Items)
local ItemIcon = require(script.Parent.Parent.ItemIcon)
local PlayerData = require(script.Parent.Parent.Parent.PlayerData)
local Popups = require(script.Parent.Parent.Popups)
local Style = require(script.Parent.Parent.Style)
local Window = require(script.Parent.Window)

local player = Players.LocalPlayer

local Store = {}

local window = Window.new("Магазин", Style.Colors.Cyan, Vector2.new(920, 540))
local content = window.Content
local tabs, selectTab = Window.Tabs(content, Config.Store.Tabs, Style.Colors.Cyan, 116)

local tabLine = Style.Label(content, "", 13, Style.Colors.Muted, { Position = UDim2.fromOffset(4, 46), Size = UDim2.new(1, -8, 0, 18), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 33 })
local holder = Instance.new("Frame")
holder.Position = UDim2.fromOffset(0, 70)
holder.Size = UDim2.new(1, 0, 1, -70)
holder.BackgroundTransparency = 1
holder.ZIndex = 32
holder.Parent = content
local grid = Window.Grid(holder, UDim2.fromOffset(214, 212))

local GREY = Color3.fromRGB(110, 110, 130)
local cards = {} -- { card, tab, refresh }

local function describe(product): string
	if product.Kind == "Credits" then
		return ("+%s нано-кредитов: заточка в Кузнице, сбросы"):format(Format.Number(product.Amount))
	elseif product.Kind == "Crystals" then
		return ("+%d Кристаллов: %d круток x1 в Терминале снабжения"):format(product.Amount, math.floor(product.Amount / Config.Gacha.Cost.One))
	elseif product.Kind == "ClassChange" then
		local cc = Config.ClassChange
		return ("Выбери новый класс в Академии. Оплата там: Robux, %d Кристаллов или кредиты"):format(cc.Crystals)
	elseif product.Kind == "Boost" then
		local what = ({ Xp = "весь опыт", Damage = "весь урон", Loot = "шанс редкой добычи" })[product.Boost] or ""
		return ("x2 %s на %d минут. Время складывается"):format(what, product.Minutes)
	elseif product.Kind == "Chest" then
		return ("%d предмета ранга %s, первый не ниже «%s»"):format(product.Rolls, product.Rank, Config.Rarity[Config.Loot.BossMinRarity[product.Rank]].Name)
	elseif product.Kind == "Weapon" then
		local weapon = Config.ItemById.Weapon[product.Item]
		return weapon and ("Оружие: урон %s"):format(Format.Number(weapon.Damage)) or ""
	elseif product.Kind == "ArmorSet" then
		local set = Config.ArmorSets[product.Item]
		return set and ("3 части: +%d HP, +%d%% урона"):format(set.Health * 3, math.floor(set.Bonus * 100 + 0.5)) or ""
	elseif product.Kind == "WheelSkip" then
		return "Сбрасывает таймер колеса удачи"
	end
	return ""
end

local function card(tab: string, order: number, icon: string, name: string, text: string, price: number, id: number, onBuy, isOwned)
	local c = Style.Card(grid, Style.Colors.Cyan)
	c.LayoutOrder = order
	local glyph = Style.Icons.Make(c, icon, 34, Style.Colors.Gold, 35)
	glyph.AnchorPoint = Vector2.new(0.5, 0)
	glyph.Position = UDim2.new(0.5, 0, 0, 10)
	Style.Label(c, name, 18, Style.Colors.Gold, { Position = UDim2.fromOffset(6, 48), Size = UDim2.new(1, -12, 0, 22), TextScaled = true, ZIndex = 35 })
	Style.Label(c, text, 13, Style.Colors.Text, { Position = UDim2.fromOffset(8, 72), Size = UDim2.new(1, -16, 0, 52), TextWrapped = true, ZIndex = 35 })
	local button, setColor = Style.Button(c, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -20, 0, 40), Color = Style.Colors.Green, Text = "", TextSize = 18, ZIndex = 36, Shadow = false })
	local function refresh()
		c.Visible = tabs.Current == tab
		if tab == "ClassChange" then
			button.Text = "Выбрать класс"
			setColor(Style.Colors.Gold)
		elseif id <= 0 then
			button.Text = ("R$ %d · скоро"):format(price)
			setColor(GREY)
		elseif isOwned and isOwned() then
			button.Text = "Куплено"
			setColor(GREY)
		else
			button.Text = "R$ " .. price
			setColor(Style.Colors.Green)
		end
	end
	button.Activated:Connect(function()
		if tab == "ClassChange" then
			onBuy() -- the class screen: pay with credits, Кристаллы or Robux there
		elseif id <= 0 then
			Popups.Toast("Скоро в продаже!", "gold")
		elseif isOwned and isOwned() then
			Popups.Toast("Уже куплено", "good")
		else
			onBuy()
		end
	end)
	table.insert(cards, { refresh = refresh })
end

-- Passes (sorted by Order)
local passKeys = {}
for key in pairs(Config.GamePasses) do
	table.insert(passKeys, key)
end
table.sort(passKeys, function(a, b)
	return (Config.GamePasses[a].Order or 99) < (Config.GamePasses[b].Order or 99)
end)
for _, key in ipairs(passKeys) do
	local pass = Config.GamePasses[key]
	card("Passes", pass.Order or 99, pass.Icon or "star", pass.Name, pass.Text, pass.Price, pass.Id, function()
		MarketplaceService:PromptGamePassPurchase(player, pass.Id)
	end, function()
		return PlayerData.HasPass(key)
	end)
end
-- Products
local SPECIAL = { Exclusive = true, Cases = true, Abilities = true } -- own cards below
for order, product in ipairs(Config.Products) do
	if not product.Tab or SPECIAL[product.Tab] then
		continue -- not sold in the store / drawn by its own card
	end
	local sort = order + (if product.Kind == "Crystals" then -100 else 0)
	card(product.Tab, sort, product.Icon or "gem", product.Name, describe(product), product.Price, product.Id, function()
		if product.Kind == "ClassChange" then
			window.Close()
			require(script.Parent.Parent.ClassSelect).Open(true) -- pick the class, pay there
			return
		end
		MarketplaceService:PromptProductPurchase(player, product.Id)
	end, nil)
end

---------------------------------------------------------------------
-- Эксклюзивы / Кейсы / Способности (30.11)
---------------------------------------------------------------------

local C = Style.Colors
local classRemote = ReplicatedStorage:WaitForChild("Class")

-- a display view of a catalog item (the icon builders need a view)
local function viewOf(kind: string, base, rarityId: string)
	return Items.Resolve({ B = base.Id, K = kind, R = rarityId, L = math.max(1, player:GetAttribute("Level") or 1), Q = 1, E = 0 })
end

local function priceButton(c, product, isOwned, onOwned)
	local button, setColor = Style.Button(c, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -20, 0, 36), Color = C.Green, Text = "", TextSize = 17, ZIndex = 36, Shadow = false })
	local function refresh()
		c.Visible = tabs.Current == product.Tab
		local off = product.Kind == "Case" and player:GetAttribute("PaidPullsOff") == true
		if off then
			button.Text = "Недоступно"
			setColor(GREY)
		elseif isOwned and isOwned() then
			button.Text = "Куплено"
			setColor(GREY)
		elseif product.Id <= 0 then
			button.Text = ("R$ %d · скоро"):format(product.Price)
			setColor(GREY)
		else
			button.Text = "R$ " .. product.Price
			setColor(C.Green)
		end
	end
	button.Activated:Connect(function()
		if product.Kind == "Case" and player:GetAttribute("PaidPullsOff") == true then
			Popups.Toast("Кейсы за Robux недоступны в твоём регионе", "bad")
		elseif isOwned and isOwned() then
			if onOwned then
				onOwned()
			else
				Popups.Toast("Уже куплено", "good")
			end
		elseif product.Id <= 0 then
			Popups.Toast("Скоро в продаже!", "gold")
		else
			MarketplaceService:PromptProductPurchase(player, product.Id)
		end
	end)
	table.insert(cards, { refresh = refresh })
	return button
end

local function ownsItem(baseId: string): boolean
	for _, view in pairs(PlayerData.Items()) do
		if view.Id == baseId then
			return true
		end
	end
	return false
end

local function skillState()
	local ok, state = pcall(function()
		return game:GetService("HttpService"):JSONDecode(player:GetAttribute("SkillState") or "{}")
	end)
	return if ok and type(state) == "table" then state else {}
end

local function ownsAbility(id: string): boolean
	return table.find(skillState().Exclusive or {}, id) ~= nil
end

-- the line under a card title, colored
local function sub(c, text: string, color: Color3, y: number)
	return Style.Label(c, text, 12, color, { Position = UDim2.fromOffset(8, y), Size = UDim2.new(1, -16, 0, 16), RichText = true, TextWrapped = true, ZIndex = 35 })
end

local function hex(color: Color3): string
	return ("#%02X%02X%02X"):format(math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

for order, product in ipairs(Config.Products) do
	if product.Tab == "Exclusive" then
		local rarity = Config.Rarity[product.Rarity or "Mythic"]
		local c = Style.Card(grid, rarity.Color, rarity.Rainbow)
		c.LayoutOrder = order
		local base, kind, category, owned
		if product.Kind == "Weapon" then
			base, kind, category = Config.ItemById.Weapon[product.Item], "W", "Weapon"
			owned = function()
				return ownsItem(product.Item)
			end
		else
			for _, piece in ipairs(Config.Armor) do
				if piece.Set == product.Item and piece.Slot == "Chest" then
					base = piece
				end
			end
			kind, category = "A", "Armor"
		end
		local view = base and viewOf(kind, base, rarity.Id)
		if view then
			ItemIcon.Create(c, category, view, UDim2.fromOffset(96, 96), UDim2.new(0.5, -48, 0, 8))
		end
		Style.Label(c, product.Name, 16, rarity.Color, { Font = Style.FontTitle, Position = UDim2.fromOffset(6, 108), Size = UDim2.new(1, -12, 0, 20), TextScaled = true, ZIndex = 35 })
		local who = if product.Kind == "Weapon" and base then (Config.ClassById[base.Class] and Config.ClassById[base.Class].Name or "") else "3 части брони"
		sub(c, ("%s  •  %s"):format(rarity.Name, who), C.Muted, 130)
		sub(c, "Растёт вместе с тобой", C.Gold, 148)
		priceButton(c, product, owned)
	elseif product.Tab == "Cases" then
		local c = Style.Card(grid, product.Color or C.Gold)
		c.LayoutOrder = order
		local glyph = Style.Icons.Make(c, product.Icon or "chest", 54, product.Color or C.Gold, 35)
		glyph.AnchorPoint = Vector2.new(0.5, 0)
		glyph.Position = UDim2.new(0.5, 0, 0, 12)
		Style.Label(c, product.Name, 17, product.Color or C.Gold, { Font = Style.FontTitle, Position = UDim2.fromOffset(6, 72), Size = UDim2.new(1, -12, 0, 22), TextScaled = true, ZIndex = 35 })
		sub(c, "Оружие твоего класса", C.Muted, 96)
		-- the odds (required to show for paid random items)
		local parts = {}
		for _, rarity in ipairs(Config.Rarities) do
			local w = product.Odds[rarity.Id]
			if w and w > 0 then
				table.insert(parts, ('<font color="%s">%s %s%%</font>'):format(hex(rarity.Color), rarity.Name, tostring(w)))
			end
		end
		local odds = Style.Label(c, table.concat(parts, "  "), 11, C.Text, { Position = UDim2.fromOffset(8, 116), Size = UDim2.new(1, -16, 0, 44), RichText = true, TextWrapped = true, ZIndex = 35 })
		odds.TextYAlignment = Enum.TextYAlignment.Top
		priceButton(c, product, nil)
	elseif product.Tab == "Abilities" then
		local node = Config.SkillById[product.Item or ""]
		local c = Style.Card(grid, C.Magenta)
		c.LayoutOrder = order
		local glyph = Style.Icons.Make(c, product.Icon or (node and node.Icon) or "bolt", 46, C.Magenta, 35)
		glyph.AnchorPoint = Vector2.new(0.5, 0)
		glyph.Position = UDim2.new(0.5, 0, 0, 12)
		Style.Label(c, product.Name, 17, C.Gold, { Font = Style.FontTitle, Position = UDim2.fromOffset(6, 64), Size = UDim2.new(1, -12, 0, 22), TextScaled = true, ZIndex = 35 })
		local text = Style.Label(c, node and node.Text or "", 12, C.Text, { Position = UDim2.fromOffset(8, 90), Size = UDim2.new(1, -16, 0, 34), TextWrapped = true, ZIndex = 35 })
		text.TextYAlignment = Enum.TextYAlignment.Top
		local cd = node and Config.RankValue(node.Ability.Cooldown, 1) or 0
		sub(c, ("Любой класс  •  перезарядка %d с"):format(cd), C.Muted, 128)
		-- owned: three small buttons put it on Q / E / R
		local slotRow = Instance.new("Frame")
		slotRow.AnchorPoint = Vector2.new(0.5, 1)
		slotRow.Position = UDim2.new(0.5, 0, 1, -48)
		slotRow.Size = UDim2.new(1, -20, 0, 26)
		slotRow.BackgroundTransparency = 1
		slotRow.ZIndex = 35
		slotRow.Visible = false
		slotRow.Parent = c
		for i, slot in ipairs(Config.Skills.Slots) do
			local b = Style.Button(slotRow, { Position = UDim2.new((i - 1) / 3, 2, 0, 0), Size = UDim2.new(1 / 3, -4, 1, 0), Color = C.Card, Text = slot, TextSize = 14, ZIndex = 36, Shadow = false })
			b.Activated:Connect(function()
				task.spawn(function()
					local ok, message = classRemote:InvokeServer("Equip", slot, product.Item)
					Popups.Toast(if ok then ("%s — на %s"):format(product.Name, slot) else tostring(message or "Сначала выбери класс"), if ok then "good" else "bad")
				end)
			end)
		end
		priceButton(c, product, function()
			return ownsAbility(product.Item)
		end, function()
			Popups.Toast("Поставь способность на Q, E или R кнопками выше", "good")
		end)
		table.insert(cards, { refresh = function()
			slotRow.Visible = c.Visible and ownsAbility(product.Item)
		end })
	end
end

---------------------------------------------------------------------
-- Case opening: a roulette strip of weapons that slows down on the prize
---------------------------------------------------------------------

local roulette = Style.Panel(content, { Size = UDim2.fromScale(1, 1), Fill = C.PanelDark, Transparency = 0.02, Border = C.GoldDim, Cut = 10, ZIndex = 60, Visible = false })
local rouletteTitle = Style.Label(roulette, "", 22, C.Gold, { Font = Style.FontTitle, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 28), ZIndex = 61 })
local window_ = Instance.new("Frame")
window_.AnchorPoint = Vector2.new(0.5, 0)
window_.Position = UDim2.new(0.5, 0, 0, 80)
window_.Size = UDim2.new(1, -60, 0, 150)
window_.BackgroundColor3 = Color3.new(0, 0, 0)
window_.BackgroundTransparency = 0.4
window_.ClipsDescendants = true
window_.ZIndex = 61
window_.Parent = roulette
local marker = Instance.new("Frame")
marker.AnchorPoint = Vector2.new(0.5, 0)
marker.Position = UDim2.new(0.5, 0, 0, 70)
marker.Size = UDim2.fromOffset(4, 170)
marker.BackgroundColor3 = C.Gold
marker.BorderSizePixel = 0
marker.ZIndex = 70
marker.Parent = roulette
local prizeName = Style.Label(roulette, "", 20, C.Text, { Font = Style.FontTitle, Position = UDim2.fromOffset(0, 250), Size = UDim2.new(1, 0, 0, 26), ZIndex = 61 })
local prizeSub = Style.Label(roulette, "", 14, C.Muted, { Position = UDim2.fromOffset(0, 280), Size = UDim2.new(1, 0, 0, 18), ZIndex = 61 })
local takeButton = Style.Button(roulette, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 320), Size = UDim2.fromOffset(200, 42), Color = C.Gold, Text = "Забрать", TextSize = 17, ZIndex = 62 })
takeButton.Activated:Connect(function()
	roulette.Visible = false
end)

local CELL, GAP, COUNT, WIN = 120, 8, 34, 29
local function playCase(instance, product)
	for _, child in ipairs(window_:GetChildren()) do
		child:Destroy()
	end
	local prize = Items.Resolve(instance)
	if not prize then
		return
	end
	roulette.Visible = true
	takeButton.Visible = false
	prizeName.Text = ""
	prizeSub.Text = ""
	rouletteTitle.Text = Style.Upper(product and product.Name or "Кейс")
	-- filler weapons rolled with the case's own odds
	local odds = product and product.Odds or { Rare = 1 }
	local total = 0
	for _, w in pairs(odds) do
		total += w
	end
	local pool = {}
	for _, weapon in ipairs(Config.Weapons) do
		if weapon.Biome and weapon.Class == (prize.Class or weapon.Class) then
			table.insert(pool, weapon)
		end
	end
	local strip = Instance.new("Frame")
	strip.BackgroundTransparency = 1
	strip.Size = UDim2.fromOffset(COUNT * (CELL + GAP), 150)
	strip.ZIndex = 62
	strip.Parent = window_
	for i = 1, COUNT do
		local view = prize
		if i ~= WIN then
			local roll, rarityId = math.random() * total, "Rare"
			for _, rarity in ipairs(Config.Rarities) do
				local w = odds[rarity.Id] or 0
				if w > 0 then
					rarityId = rarity.Id
					roll -= w
					if roll <= 0 then
						break
					end
				end
			end
			view = viewOf("W", pool[math.random(1, math.max(1, #pool))] or Config.Weapons[1], rarityId)
		end
		ItemIcon.Create(strip, "Weapon", view, UDim2.fromOffset(CELL, CELL), UDim2.fromOffset((i - 1) * (CELL + GAP), 15))
	end
	-- spin: the prize cell stops under the marker (a little random offset)
	local width = window_.AbsoluteSize.X
	local target = -((WIN - 1) * (CELL + GAP) + CELL / 2 - width / 2) + math.random(-CELL // 3, CELL // 3)
	strip.Position = UDim2.fromOffset(0, 0)
	local tween = TweenService:Create(strip, TweenInfo.new(4.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(target, 0) })
	tween:Play()
	tween.Completed:Wait()
	local rarity = Config.Rarity[prize.Rarity] or Config.Rarity.Common
	prizeName.Text = prize.Name
	prizeName.TextColor3 = rarity.Color
	prizeSub.Text = ("%s  •  ур. %d  •  урон %s"):format(rarity.Name, prize.ItemLevel or 1, Format.Number(prize.Damage or 0))
	Popups.Flash(rarity.Color)
	Style.PlaySound(Config.Sounds.Forged, 1.2, 0.7)
	takeButton.Visible = true
end
Store.PlayCase = playCase

---------------------------------------------------------------------
-- Чёрный рынок (MarketService): offers for credits, new every 10 min
---------------------------------------------------------------------

local MT = Config.Market.Texts
local marketRemote = ReplicatedStorage:WaitForChild("Market")
local marketHolder = Instance.new("Frame")
marketHolder.Position = UDim2.fromOffset(0, 70)
marketHolder.Size = UDim2.new(1, 0, 1, -70)
marketHolder.BackgroundTransparency = 1
marketHolder.ZIndex = 32
marketHolder.Visible = false
marketHolder.Parent = content
local marketGrid = Window.Grid(marketHolder, UDim2.fromOffset(214, 212))
local marketCards = {}
local marketEnds = 0
local loadMarket

local KIND_ICON = { Cores = "gear", Boost = "bolt", Crystals = "crystal" }

local function marketCard(o)
	local rarity = o.Rarity and Config.Rarity[o.Rarity]
	local color = if rarity then rarity.Color else Style.Colors.Cyan
	local c = Style.Card(marketGrid, color)
	c.LayoutOrder = o.Slot
	local icon = if o.Kind == "Item" then (if o.ItemSlot == "Weapon" then "sword" else "shield") else (KIND_ICON[o.Kind] or "gem")
	local glyph = Style.Icons.Make(c, icon, 34, color, 35)
	glyph.AnchorPoint = Vector2.new(0.5, 0)
	glyph.Position = UDim2.new(0.5, 0, 0, 10)
	Style.Label(c, o.Name or "", 16, color, { Font = Style.FontTitle, Position = UDim2.fromOffset(6, 50), Size = UDim2.new(1, -12, 0, 20), TextScaled = true, ZIndex = 35 })
	local sub = if rarity then rarity.Name .. "  ·  ур. " .. tostring(o.Level or 1) else ""
	Style.Label(c, sub, 13, Style.Colors.Muted, { Position = UDim2.fromOffset(6, 74), Size = UDim2.new(1, -12, 0, 18), ZIndex = 35 })
	local button, setColor = Style.Button(c, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -20, 0, 40), Color = Style.Colors.Green, Text = "", TextSize = 18, ZIndex = 36, Shadow = false, Icon = if o.Bought then nil else "credits" })
	if o.Bought then
		button.Text = MT.Bought
		setColor(GREY)
	else
		button.Text = Format.Number(o.Price)
		setColor(if (player:GetAttribute("Credits") or 0) >= o.Price then Style.Colors.Green else GREY)
	end
	button.Activated:Connect(function()
		if o.Bought then
			return
		end
		task.spawn(function()
			local ok, message = marketRemote:InvokeServer("Buy", o.Slot)
			Popups.Toast(tostring(message or ""), if ok then "gold" else "bad")
			if ok then
				Style.PlaySound(Config.Sounds.Buy, 1.1, 0.6)
				loadMarket()
			end
		end)
	end)
	table.insert(marketCards, c)
end

function loadMarket()
	task.spawn(function()
		local ok, info = marketRemote:InvokeServer("List")
		if not ok or type(info) ~= "table" then
			return
		end
		for _, c in ipairs(marketCards) do
			c:Destroy()
		end
		marketCards = {}
		marketEnds = os.clock() + (info.EndsIn or 0)
		for _, o in ipairs(info.Offers or {}) do
			marketCard(o)
		end
	end)
end

task.spawn(function()
	while true do
		task.wait(1)
		if window.IsOpen() and tabs.Current == "Market" then
			local left = math.max(0, math.ceil(marketEnds - os.clock()))
			tabLine.Text = MT.Refresh:format(left // 60, left % 60)
			if left <= 0 and marketEnds > 0 then
				marketEnds = 0
				loadMarket()
			end
		end
	end
end)

local function refresh()
	for _, c in ipairs(cards) do
		c.refresh()
	end
	for _, t in ipairs(Config.Store.Tabs) do
		if t.Id == tabs.Current then
			tabLine.Text = t.Line or ""
		end
	end
	local market = tabs.Current == "Market"
	marketHolder.Visible = market
	holder.Visible = not market
	if market and window.IsOpen() then
		loadMarket()
	end
end
tabs.Changed = refresh
selectTab("Exclusive")
PlayerData.Changed({ "Passes", "SkillState", "PaidPullsOff", "Items" }, function()
	if window.IsOpen() then
		refresh()
	end
end)
window.OnOpen = refresh

ReplicatedStorage:WaitForChild("StoreNotify").OnClientEvent:Connect(function(text, payload)
	if type(payload) == "table" and payload.Kind == "Case" and type(payload.Item) == "table" then
		-- the case opens in the store window (the toast comes after the spin)
		if not window.IsOpen() then
			window.Open()
		end
		task.spawn(function()
			playCase(payload.Item, Config.ProductByKey[payload.Product or ""])
			Popups.Toast(tostring(text), "gold")
		end)
		return
	end
	Popups.Toast(tostring(text), "gold")
	Popups.Flash(Style.Colors.Cyan)
	Style.PlaySound(Config.Sounds.Forged, 1.2, 0.6)
	refresh()
end)
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(who, _, purchased)
	if who == player and purchased then
		Popups.Toast("Пасс куплен! Спасибо!", "gold")
	end
end)

Store.Window = window
function Store.Open(tab: string?)
	selectTab(tab or "Exclusive")
	window.Open()
end
return Store
