--[[
	Config.luau
	Shared, read-only game configuration. EVERY balance number, color,
	size, text and layout constant lives here; server and client logic
	only read it. It contains no secrets (the client can see it).

	Sections: data -> balance (click, dungeon, items, rebirth, offline)
	-> visual (theme, lighting, hub layout, dungeon look, mobs, HUD).
]]

local Config = {}

-- v2 (2026-11-18): a clean start before the release: every save of the
-- testing period (v1) stays in its own store and is not loaded.
Config.DataStoreName = "AuraClicker_v3" -- v3 (2026-11-21): owner's fresh playtest

-- Default data for a brand-new player. DataService backfills any
-- fields missing from an older save. IDs stored in saves (weapons,
-- pets) must never be renamed without a migration.
Config.StartingData = {
	-- after the max level XP fills Возвышение points (Config.Ascension)
	Ascension = { Points = 0, Xp = 0, Spent = {} },
	Credits = 0, -- "Нано-кредиты" (монеты): forge, resets, cosmetics
	Cores = 0, -- "Нано-ядра": from salvaged items, spent in the forge
	Crystals = 0, -- "Кристаллы" earned in the game (quests, achievements, login, bosses, codes)
	CrystalsPaid = 0, -- "Кристаллы" bought for Robux (kept apart: PolicyService may forbid paid pulls)
	Gacha = {}, -- [bannerId] = { Pulls, SinceEpic, SinceLegendary }
	-- Gear: item instances (Shared.Items). [uid] = { U, B = base id, K = "W" | "A",
	-- R = rarity, L = item level, Q = stat roll, E = enhance, P = bonus props,
	-- Lk = locked, F = failed enhances in a row, C = "Any" (class-free), St = starter }
	Items = {},
	NextItem = 1, -- counter for item uids
	Equipped = { Weapon = "", Helmet = "", Chest = "", Legs = "" }, -- slot -> uid
	Artifacts = {}, -- [artifactId] = { Level = 1.., Copies = spare duplicates }
	ArtifactSlots = { "", "", "" }, -- equipped artifact ids
	Attributes = { Str = 0, Agi = 0, Vit = 0, Per = 0 }, -- spent stat points ("Статус")
	RoomReached = 0, -- highest dungeon room cleared (0 = none, 20 = all)
	-- Engagement systems (ProgressionService)
	Daily = { LastClaim = 0, Streak = 0 },
	WheelLast = 0,
	Quests = { Day = 0, List = {} },
	Weekly = { Week = 0, List = {} },
	Stats = { Kills = 0, Bosses = 0, Runs = 0, Deaths = 0, PlaySeconds = 0, Pulls = 0 }, -- the Статистика window
	Achievements = {}, -- [id] = true when reached (the reward is given at once)
	Title = "", -- the achievement title shown under the name ("" = the level rank)
	Codes = {}, -- [code] = true when redeemed
	Gifts = { Day = 0, Claimed = {} }, -- playtime gifts of today
	Afk = { HourStart = 0, Ticks = 0 }, -- AFK zone: rewarded ticks in the current hour (Config.AFK.HourLimit)
	Level = 1,
	Xp = 0,
	SkillPoints = 0, -- old field (points are now Config.Skills.PointsAtLevel per class)
	Class = "", -- "" until the player picks one (class selection screen)
	Gates = { Cleared = {}, Diff = {} }, -- Cleared[locationId] = best grade ("S".."C"); Diff[locationId] = highest difficulty index cleared
	Story = { Step = 1, Count = 0, Seen = 0 }, -- mentor chain: current step, progress counter, step already heard
	Classes = {}, -- [classId] = { Skills = { [nodeId] = rank }, Loadout = { Q = nodeId, ... }, Resets = n }
	Boosts = { Xp = 0, Damage = 0, Loot = 0, Credits = 0 }, -- timed x2 boosts: os.time() they end
	Exclusives = { Abilities = {} }, -- store abilities owned: Abilities[id] = true
	LastSeen = 0, -- os.time() of the last save
}
-- Fields from older versions that are migrated / dropped on load
-- (DataService): OwnedBackpacks, EquippedBackpack, OwnedPets, EquippedPet,
-- Pets, EquippedPets, PetIndex (pets were removed in schema 4).

-- Version of the save format. Bump it when the format changes and add
-- a step to DataService.Migrations; old saves are upgraded step by step
-- on load and never lose progress.
--   1 = everything before the version number existed
--   2 = Aura is power (never spent), Нано-кредиты, skill points
--   3 = action-RPG: Aura, rebirths and trainers removed (credits as
--       compensation, Config.Migration), x2 boosts in Boosts
--   4 = pets removed (credits as compensation, Config.PetMigration)
--   5 = gear above the player's progress replaced (Config.ItemMigration)
--   6 = crafting and materials removed: owned catalog gear becomes item
--       instances (kept as it was), materials become credits + Нано-ядра
--       (Config.CraftMigration)
--   7 = training hall replaced by the AFK zone: data.Afk hour counter
Config.SchemaVersion = 7

-- Schema 5 -> 6: every material the player had turns into credits and
-- Нано-ядра by its old rarity (old material id -> rarity is listed here:
-- Config.Materials no longer exists).
Config.CraftMigration = {
	MaterialRarity = {
		Bone = "Common", Slime = "Uncommon", RustyIron = "Rare", CursedSkull = "Epic", CatacombHeart = "Secret",
		Ice = "Common", YetiFur = "Uncommon", FrostCrystal = "Rare", EternalIce = "Legendary",
		Obsidian = "Common", Ember = "Uncommon", MagmaCore = "Rare", FirePlume = "Epic", VolcanoHeart = "Mythic",
		DarkShard = "Common", ShadowDust = "Uncommon", AuraEssence = "Rare", AbyssEye = "Legendary",
	},
	Credits = { Common = 2, Uncommon = 5, Rare = 15, Epic = 50, Legendary = 150, Mythic = 400, Secret = 800 },
	Cores = { Common = 0.1, Uncommon = 0.25, Rare = 0.8, Epic = 2.5, Legendary = 8, Mythic = 20, Secret = 40 },
	MaxCredits = 20000,
	MaxCores = 600,
	Notice = "Крафт заменён добычей и Кузницей. За материалы: +%s нано-кредитов и +%s нано-ядер. Твоё снаряжение осталось!",
}

-- One-time compensation (schema 2 -> 3) for the removed clicker: Aura and
-- rebirths turn into Нано-кредиты. Moderate on purpose.
--   credits = PerAuraDigit x log10(Aura + 1) + PerRebirth x rebirths, capped
Config.Migration = {
	PerAuraDigit = 40, -- 1M Aura -> 240
	PerRebirth = 120, -- 8 rebirths -> 960
	Max = 3000,
	Notice = "Игра обновилась: Аура и перерождения убраны. Компенсация: +%s нано-кредитов!",
}

-- Schema 4 -> 5: gear from old versions that is stronger than the
-- player's progress (e.g. a biome-4 weapon with the record at room 0)
-- one-shot the dungeon. The allowed biome = RoomReached // RoomsPerBiome + 1;
-- weapons above the strongest normal weapon of that biome and armor sets
-- of a later biome are replaced by the best of the allowed biome (same
-- class / slot), plus credits per replaced item. Robux items stay.
Config.ItemMigration = {
	RoomsPerBiome = 5,
	ByRarity = { Common = 20, Uncommon = 40, Rare = 80, Epic = 160, Legendary = 320, Mythic = 600, Secret = 1000 },
	Max = 8000,
	Notice = "Старое снаряжение пересчитано под новый баланс. Компенсация: +%s нано-кредитов!",
}

-- One-time compensation (schema 3 -> 4) for the removed pets: every pet
-- the player had (stacks by tier) turns into Нано-кредиты.
--   credits = sum of ByRarity[rarity] x TierMult[tier] per pet, capped
-- (old pet ids -> rarity are listed here: Config.Pets no longer exists)
Config.PetMigration = {
	PetRarity = {
		Blob = "Common", Bunny = "Common", Bat = "Uncommon", Spark = "Rare", IceFox = "Rare",
		Imp = "Epic", Golem = "Epic", Dragon = "Legendary", Phoenix = "Legendary", AbyssEye = "Mythic",
	},
	ByRarity = { Common = 15, Uncommon = 30, Rare = 60, Epic = 150, Legendary = 400, Mythic = 1000 },
	TierMult = { ["1"] = 1, ["2"] = 3, ["3"] = 9 }, -- 3 equal pets merged into one of the next tier
	Max = 6000,
	Notice = "Игра обновилась: питомцы убраны. Компенсация: +%s нано-кредитов!",
}

Config.AutosaveInterval = 120

-- Startup cleanup of the place. Everything in Workspace except these
-- names (plus Terrain and the camera) is destroyed before the hub and
-- dungeon are generated, so old builds can't leak into the new look.
Config.World = {
	PurgeWorkspace = true,
	Keep = { "SpawnLocation", "Baseplate" },
}

---------------------------------------------------------------------
-- BALANCE
---------------------------------------------------------------------

Config.Click = {
	BaseDamage = 1, -- damage of one hit with a weapon of Damage 1
	Cooldown = 0.36, -- seconds between attacks at AttackSpeed 1 (one swing animation; spam does not cut it)
	Range = 60, -- max studs between player and a clicked mob
	MeleeRange = 16, -- a click with no target hits the nearest mob within this range
}

-- Base character stats before any bonus (StatService adds level, gear,
-- set, pets, passes, boosts; class and skills later).
Config.Stats = {
	CritChance = 0.08, -- share of hits that crit
	CritDamage = 2, -- crit hit = damage x this
	AttackSpeed = 1, -- x click rate (cooldown = Click.Cooldown / AttackSpeed)
	Luck = 1, -- x chances of Rare+ drops
	Regen = 6, -- HP per second out of combat (after Player.RegenDelay)
	Dash = 0, -- dash distance in studs (the dash itself comes with classes)
	-- Level: every level above 1 adds these (base stats grow, gear stays
	-- the main source of power).
	DamagePerLevel = 0.05, -- damage x(1 + 0.05 per level): lvl 10 x1.45, 30 x2.45, 50 x3.45
	HealthPerLevel = 6, -- + max HP per level
	DefensePerLevel = 0.002, -- + defense share per level (lvl 30: +5.8%)
	-- Names for the UI (Equipment window).
	Names = {
		Damage = "Урон", MaxHealth = "Макс. HP", Defense = "Защита", AttackSpeed = "Скорость атаки",
		CritChance = "Шанс крита", CritDamage = "Крит. урон", Luck = "Удача", Regen = "Регенерация",
		Dash = "Рывок", GearScore = "Gear Score",
	},
}

-- Damage multiplier of the player's level.
function Config.LevelMult(level: number): number
	return 1 + (math.max(1, level) - 1) * Config.Stats.DamagePerLevel
end

-- GEAR. Items are instances (Shared.Items) of a base from Config.Weapons /
-- Config.Armor (the base gives the name, look, class / slot / set); the
-- numbers come from the item level, rarity, stat roll and enhance level:
--   weapon Damage = Weapon.Base x Weapon.Growth^L x RarityMult x Q x enhance
--   armor  Health = (Armor.HealthBase + Armor.HealthPerLevel x L) x RarityMult x Q x enhance
--          (chest x ChestMult), Defense = (DefenseBase + DefensePerLevel x L) x enhance
--   enhance = 1 + Forge.PerLevel x E
-- Epic+ items carry bonus props (BonusCount by rarity) rolled from Bonuses:
-- value = Min..Max x BonusScale[rarity]. Gear Score = sum of Score(item)
-- over the 4 slots: L x ScoreRarity + ScorePerEnhance x E.
Config.Items = {
	MaxInventory = 80,
	LevelPerRoom = 5, -- item level of a drop = room x this -+ LevelSpread
	LevelSpread = 2,
	MaxLevel = 160, -- a drop's item level = the player's level (-2..+1)
	Weapon = { Base = 3, Growth = 1.046 }, -- L 25 -> 9, 50 -> 28, 75 -> 87, 100 -> 270 (Uncommon); slower than the room curve: levels, rarity and the forge close the gap
	Armor = { HealthBase = 6, HealthPerLevel = 1.5, ChestMult = 1.5, DefenseBase = 0.015, DefensePerLevel = 0.0006 },
	RarityMult = { Common = 0.85, Uncommon = 1, Rare = 1.15, Epic = 1.32, Legendary = 1.52, Mythic = 1.76, Secret = 2.05 },
	Roll = { 0.92, 1.08 }, -- Q: the random part of an item's main stat
	WeaponShare = 0.4, -- a drop is a weapon with this chance, else armor
	OwnClassChance = 0.7, -- a weapon drop is of the player's class this often
	BonusCount = { Epic = { 1, 1 }, Legendary = { 1, 2 }, Mythic = { 2, 3 }, Secret = { 3, 3 } },
	BonusScale = { Epic = 1, Legendary = 1.3, Mythic = 1.65, Secret = 2 },
	Bonuses = {
		{ Id = "DamagePct", Name = "Урон", Min = 0.03, Max = 0.06, Pct = true },
		{ Id = "HealthPct", Name = "Макс. HP", Min = 0.03, Max = 0.06, Pct = true },
		{ Id = "CritChance", Name = "Шанс крита", Min = 0.015, Max = 0.03, Pct = true },
		{ Id = "CritDamage", Name = "Крит. урон", Min = 0.08, Max = 0.16, Pct = true },
		{ Id = "AttackSpeed", Name = "Скорость атаки", Min = 0.03, Max = 0.06, Pct = true },
		{ Id = "Defense", Name = "Защита", Min = 0.01, Max = 0.02, Pct = true },
		{ Id = "Luck", Name = "Удача", Min = 0.04, Max = 0.08, Pct = true },
		{ Id = "Regen", Name = "Регенерация", Min = 1, Max = 2.5 },
		{ Id = "Lifesteal", Name = "Вампиризм", Min = 0.01, Max = 0.02, Pct = true },
	},
	ScoreRarity = { Common = 0.8, Uncommon = 1, Rare = 1.2, Epic = 1.45, Legendary = 1.75, Mythic = 2.1, Secret = 2.5 },
	ScorePerEnhance = 2,
	Starter = "Stick", -- every player always has it (class-free, can't be salvaged)
	Texts = {
		Full = "Инвентарь полон (%d). Разбери лишнее в Кузнице или в инвентаре.",
		WrongClass = "Это оружие другого класса",
		Equipped = "Надето: %s",
		Unequipped = "Снято: %s",
		Locked = "Предмет под замком",
		Level = "Ур. предмета %d",
		Salvaged = "Разобрано предметов: %d  •  +%s нано-ядер",
		NothingToSalvage = "Нечего разбирать",
		KeepWeapon = "Нужно оставить хотя бы одно оружие",
	},
}
Config.BonusById = {}
for _, bonus in ipairs(Config.Items.Bonuses) do
	Config.BonusById[bonus.Id] = bonus
end

-- "Нано-кредиты": the spendable currency. Earned from
-- mobs (more in deeper rooms, bosses x BossMultiplier), daily reward,
-- quests, the wheel and level rewards. Spent in the forge, on resets and cosmetics.
Config.Credits = {
	Name = "Нано-кредиты",
	Icon = "credits",
	PerKill = 2, -- room 1 mob
	Growth = 1.2, -- x per room: room 10 ~ 10, room 20 ~ 64
	BossMultiplier = 8,
}

-- Timed x2 boosts (data.Boosts[kind] = os.time() it ends; wheel, daily
-- reward and Robux products start them).
Config.BoostKinds = { "Xp", "Damage", "Loot", "Credits" }
Config.BoostNames = { Xp = "Опыт", Damage = "Урон", Loot = "Удача", Credits = "Кредиты" }

function Config.KillCredits(room: number, isBoss: boolean): number
	local c = Config.Credits
	return math.max(1, math.floor(c.PerKill * c.Growth ^ (math.max(1, room) - 1) * (if isBoss then c.BossMultiplier else 1)))
end

-- Robux game passes. Id = 0 means "not created yet": buttons show
-- "Скоро" and nothing is checked. Put the real ids from the Creator
-- Dashboard here (see README).
Config.VipBonus = 0.2 -- VIP: +20% XP and credits (passes Xp2x / Credits2x: x2)

-- Order = position in the store. Icon = line icon on the card (ui/Icons).
Config.GamePasses = {
	VIP = { Id = 0, Order = 1, Icon = "crown", Name = "VIP", Price = 199, Text = "+20% опыта и кредитов, VIP-тег" },
	Damage2x = { Id = 0, Order = 2, Icon = "sword", Name = "x2 Урон", Price = 149, Text = "Навсегда удваивает урон" },
	Xp2x = { Id = 0, Order = 3, Icon = "star", Name = "x2 Опыт", Price = 149, Text = "Навсегда удваивает опыт" },
	Credits2x = { Id = 0, Order = 4, Icon = "credits", Name = "x2 Кредиты", Price = 149, Text = "Навсегда удваивает нано-кредиты" },
	LootLuck = { Id = 0, Order = 8, Icon = "gem", Name = "Удача добычи x2", Price = 199, Text = "x2 шанс редких предметов (в пределах ранга Врат)" },
}

-- Developer Products (bought again and again). Id = 0 -> "Скоро".
-- Kind: Credits (Amount of Нано-кредиты), Crystals (Amount), ClassChange
-- (the class picked in the change dialog), Boost (Boost + Minutes),
-- Chest (Rank, Rolls: gear rolled from the Boss table of that gate rank),
-- Weapon / ArmorSet (exclusive gear, granted once), WheelSkip.
Config.Products = {
	{ Key = "CreditsSmall", Id = 0, Tab = "Crystals", Icon = "credits", Name = "Горсть кредитов", Price = 25, Kind = "Credits", Amount = 400 },
	{ Key = "CreditsMedium", Id = 0, Tab = "Crystals", Icon = "credits", Name = "Пачка кредитов", Price = 79, Kind = "Credits", Amount = 1500 },
	{ Key = "CreditsLarge", Id = 0, Tab = "Crystals", Icon = "credits", Name = "Сейф кредитов", Price = 199, Kind = "Credits", Amount = 5000 },
	{ Key = "WheelSkip", Id = 0, Tab = "Boosts", Icon = "wheel", Name = "Крутить колесо сейчас", Price = 25, Kind = "WheelSkip" },
	{ Key = "CrystalsSmall", Id = 0, Tab = "Crystals", Icon = "crystal", Name = "Горсть кристаллов", Price = 49, Kind = "Crystals", Amount = 60 },
	{ Key = "CrystalsLarge", Id = 0, Tab = "Crystals", Icon = "crystal", Name = "Россыпь кристаллов", Price = 199, Kind = "Crystals", Amount = 300 },
	-- not in the store: bought from the class change dialog (Academy)
	{ Key = "ClassChange", Id = 0, Tab = "ClassChange", Icon = "reset", Name = "Смена класса", Price = 99, Kind = "ClassChange" },

	{ Key = "BoostXp15", Id = 0, Tab = "Boosts", Icon = "star", Name = "x2 Опыт · 15 мин", Price = 25, Kind = "Boost", Boost = "Xp", Minutes = 15 },
	{ Key = "BoostXp60", Id = 0, Tab = "Boosts", Icon = "star", Name = "x2 Опыт · 60 мин", Price = 69, Kind = "Boost", Boost = "Xp", Minutes = 60 },
	{ Key = "BoostDamage15", Id = 0, Tab = "Boosts", Icon = "sword", Name = "x2 Урон · 15 мин", Price = 29, Kind = "Boost", Boost = "Damage", Minutes = 15 },
	{ Key = "BoostDamage60", Id = 0, Tab = "Boosts", Icon = "sword", Name = "x2 Урон · 60 мин", Price = 79, Kind = "Boost", Boost = "Damage", Minutes = 60 },
	{ Key = "BoostLoot15", Id = 0, Tab = "Boosts", Icon = "gem", Name = "x2 Удача добычи · 15 мин", Price = 29, Kind = "Boost", Boost = "Loot", Minutes = 15 },
	{ Key = "BoostLoot60", Id = 0, Tab = "Boosts", Icon = "gem", Name = "x2 Удача добычи · 60 мин", Price = 79, Kind = "Boost", Boost = "Loot", Minutes = 60 },

	{ Key = "ChestCatacombs", Id = 0, Icon = "chest", Name = "Контейнер цеха", Price = 49, Kind = "Chest", Rank = "E", Rolls = 3 },
	{ Key = "ChestIce", Id = 0, Icon = "chest", Name = "Контейнер криолаборатории", Price = 99, Kind = "Chest", Rank = "D", Rolls = 3 },
	{ Key = "ChestLava", Id = 0, Icon = "chest", Name = "Контейнер реактора", Price = 149, Kind = "Chest", Rank = "C", Rolls = 3 },
	{ Key = "ChestAbyss", Id = 0, Icon = "chest", Name = "Контейнер Нексуса", Price = 199, Kind = "Chest", Rank = "B", Rolls = 3 },

	-- Эксклюзивы (30.11): Rarity of the item; it GROWS with the player (its
	-- item level follows the player's level, instance flag X).
	{ Key = "WeaponPatron", Id = 0, Tab = "Exclusive", Icon = "sword", Name = "Клинок Покровителя", Price = 299, Kind = "Weapon", Item = "PatronBlade", Rarity = "Mythic" },
	{ Key = "WeaponComet", Id = 0, Tab = "Exclusive", Icon = "spear", Name = "Кометное копьё", Price = 299, Kind = "Weapon", Item = "CometSword", Rarity = "Mythic" },
	{ Key = "WeaponCrown", Id = 0, Tab = "Exclusive", Icon = "blaster", Name = "Коронный излучатель", Price = 299, Kind = "Weapon", Item = "CrownBlade", Rarity = "Mythic" },
	{ Key = "ArmorRoyal", Id = 0, Tab = "Exclusive", Icon = "shield", Name = "Королевский сет", Price = 399, Kind = "ArmorSet", Item = "Royal", Rarity = "Mythic" },

	-- Кейсы: one weapon of the player's class at the player's level, the
	-- rarity rolled from Odds (shown on the card). Paid random items: off
	-- where PolicyService restricts them (attribute PaidPullsOff).
	{ Key = "CaseSteel", Id = 0, Tab = "Cases", Icon = "chest", Name = "Стальной кейс", Price = 49, Kind = "Case", Color = Color3.fromRGB(170, 180, 195),
		Odds = { Rare = 62, Epic = 30, Legendary = 7, Mythic = 1 } },
	{ Key = "CaseGold", Id = 0, Tab = "Cases", Icon = "chest", Name = "Золотой кейс", Price = 149, Kind = "Case", Color = Color3.fromRGB(255, 201, 60),
		Odds = { Epic = 55, Legendary = 35, Mythic = 9, Secret = 1 } },
	{ Key = "CaseNexus", Id = 0, Tab = "Cases", Icon = "chest", Name = "Кейс Нексуса", Price = 349, Kind = "Case", Color = Color3.fromRGB(255, 61, 184),
		Odds = { Legendary = 62, Mythic = 33, Secret = 5 } },

	-- Способности: Item = Config.ExclusiveAbilities id, any class, Q / E / R
	{ Key = "AbilityMeteor", Id = 0, Tab = "Abilities", Icon = "burst", Name = "Метеор", Price = 199, Kind = "Ability", Item = "X_Meteor" },
	{ Key = "AbilityChain", Id = 0, Tab = "Abilities", Icon = "bolt", Name = "Цепная молния", Price = 149, Kind = "Ability", Item = "X_Chain" },
	{ Key = "AbilityPhoenix", Id = 0, Tab = "Abilities", Icon = "heart", Name = "Нано-феникс", Price = 149, Kind = "Ability", Item = "X_Phoenix" },
	{ Key = "AbilityTitan", Id = 0, Tab = "Abilities", Icon = "flame", Name = "Гнев титана", Price = 199, Kind = "Ability", Item = "X_Titan" },
}
Config.ProductById = {} -- [product id] = product (only real ids)
Config.ProductByKey = {}
for _, product in ipairs(Config.Products) do
	Config.ProductByKey[product.Key] = product
	if product.Id > 0 then
		Config.ProductById[product.Id] = product
	end
end
Config.Store = {
	PurchaseStore = "AuraClicker_Purchases_v2", -- PurchaseId -> granted (idempotent receipts)
	DuplicateCreditsPerRobux = 20, -- an exclusive you already own turns into credits
	-- Products without a Tab are not sold in the store (the gear chests are
	-- paid random items: off until they follow the PolicyService rules).
	Tabs = {
		{ Id = "Exclusive", Text = "Эксклюзивы", Line = "Только за Robux. Растут вместе с тобой: уровень предмета = твой уровень." },
		{ Id = "Cases", Text = "Кейсы", Line = "Оружие твоего класса твоего уровня. Шансы указаны на кейсе." },
		{ Id = "Abilities", Text = "Способности", Line = "Особые приёмы для любого класса. Ставь на Q / E / R." },
		{ Id = "Market", Text = "Рынок", Line = "Товары за кредиты. Меняются каждые 10 минут." },
		{ Id = "Crystals", Text = "Кристаллы", Line = "Кристаллы — крутки в Терминале снабжения и смена класса. Кредиты — Кузница и сбросы." },
		{ Id = "Passes", Text = "Пассы", Line = "Навсегда: покупаются один раз и работают всегда." },
		{ Id = "Boosts", Text = "Бусты", Line = "На время: x2 к опыту, урону или удаче. Время складывается." },
		{ Id = "ClassChange", Text = "Смена класса", Line = "Смени класс в Академии. Прогресс дерева навыков каждого класса сохраняется." },
	},
}

Config.Dungeon = {
	Rooms = 20,
	BossEvery = 5, -- rooms 5, 10, 15, 20
	Seed = 2026, -- same layout on every server

	MobsMin = 3,
	MobsMax = 5,

	-- Difficulty curve by TIER (a gate location's Tier + its section;
	-- the old name "room" stays in the code): "recommended damage" of a
	-- tier = the damage a typical player has when they get there
	-- (tools/pacing.py --tune). Mob HP = RecommendedDamage(tier) x
	-- ClicksToKill x role: at the recommended damage a regular enemy dies
	-- in 2-4 hits (the player must feel strong), a boss in ~40.
	RecommendedRoom1 = 1, -- room 1: a Stick is enough
	RampTo = 5, -- rooms 1..RampTo-1 ramp up to the curve below
	RecommendedBase = 3.9,
	RecommendedGrowth = 1.33,
	LateFrom = 15, -- after this room the curve gets steeper
	LateGrowth = 1.6,
	ClicksToKill = 3,
	BossClicksToKill = 40,

	-- Personal runs: every portal entry starts a new run from room 1 in
	-- the player's own lane; only the current and next rooms exist.
	Lanes = { Max = 16, Spacing = 260 },
	RoomsAhead = 1,

	-- Mob behaviour (stage 5): aggro, walking, telegraphed melee hits and
	-- the boss ground slam. Damage to the player grows per room.
	Mob = {
		AggroRange = 40,
		AttackRange = 4.5,
		WalkSpeed = 10,
		BossWalkSpeed = 7,
		AttackCooldown = 1.6,
		TelegraphSeconds = 0.5,
		DamageBase = 5, -- tier 1: a level-1 player (100 HP) survives a group of 5-6
		DamageGrowth = 1.12, -- r20 ~ 70 per hit (player HP 100)
		BossDamageMultiplier = 1.6, -- the first boss must be beatable by a fresh player who dodges the floor telegraphs
		BossSlamEvery = 6,
		BossSlamRadius = 16,
		BossSlamWarning = 1, -- seconds the red circle shows before the hit
		BossSlamDamageMultiplier = 4,
	},
}

-- Gate ranks (E -> S). Until the rank Gates replace the 20-room dungeon
-- (next update) a room maps to a rank here: loot tables and the item
-- level of drops read the rank / room from this table.
Config.Gates = {
	Ranks = { "E", "D", "C", "B", "A", "S" },
	-- Tier = difficulty in the units of the old 20-room curve
	-- (Config.RecommendedDamage / MobHealth / loot item level). Still used
	-- by the rank of a tier (loot outside a gate run, store chests).
	RankByRoom = { "E", "E", "E", "E", "D", "D", "D", "D", "C", "C", "C", "C", "B", "B", "B", "B", "A", "A", "A", "S" },
	Colors = {
		E = Color3.fromRGB(150, 160, 175), D = Color3.fromRGB(90, 230, 110), C = Color3.fromRGB(70, 140, 255),
		B = Color3.fromRGB(170, 90, 255), A = Color3.fromRGB(255, 201, 60), S = Color3.fromRGB(255, 70, 70),
	},
	-- A rank opens at Level once a location of Requires was cleared.
	RankInfo = {
		E = { Name = "Ранг E", Level = 1, Text = "Первые разломы: нежить, орки и ледяные скелеты", Short = "Завод и лаборатория" },
		D = { Name = "Ранг D", Level = 20, Requires = "E", Text = "Опасные сектора: плавильня, заражение, Нексус", Short = "Плавильня, заражение, Нексус" },
		C = { Name = "Ранг C", Level = 55, Requires = "D", Text = "Кристальные пещеры и улей биомассы" },
		B = { Name = "Ранг B", Level = 90, Requires = "C", Text = "Резервное ядро ИИ" },
		A = { Name = "Ранг A", Level = 115, Requires = "B", Text = "Ледяная цитадель" },
		S = { Name = "Ранг S", Level = 140, Requires = "A", Text = "Орбитальное ИИ-ядро" },
	},
	-- Locations: a path of Sections (each: how many enemies already stand
	-- there as one group) + a boss arena. No waves: kill the group, the
	-- way on opens at once. Biome = look (Config.DungeonLayout.Biomes[*].Theme);
	-- Mobs = enemy kinds (Config.Mobs.Defs), Boss = the arena boss.
	-- Tier = difficulty of section 1 (+TierStep per section, the boss = last + 1).
	-- Level / GearScore = what is recommended. ParSeconds = time of an S.
	-- Ready = false: a placeholder (shown as "Скоро"), add data to open it.
	Locations = {
		{ Id = "E_Assembly", Rank = "E", Biome = "Assembly", Name = "Заброшенный завод", Text = "В пустых цехах поселились нежить и орки.",
			Tier = 1, TierStep = 1, Sections = { 5, 6, 4 }, Elites = { 0 }, BossTier = 2, Level = 1, GearScore = 10, ParSeconds = 200, Seed = 11,
			Mobs = { "SpiderBot", "Assembler", "AsmGunner", "AsmShield" }, Boss = "ForemanMech", Icon = "gear" },
		{ Id = "E_Cryo", Rank = "E", Biome = "Cryo", Name = "Криолаборатория", Text = "Ледяные камеры треснули. Внутри — то, что держали в холоде.",
			Tier = 4, TierStep = 1, Sections = { 5, 6, 5 }, Level = 10, GearScore = 40, ParSeconds = 210, Seed = 23,
			Mobs = { "FrostSpider", "CryoAndroid", "WallTurret", "HoverDrone", "CryoMedic", "CryoBomber" }, Boss = "CryoOverseer", Icon = "vortex" },
		{ Id = "D_Smelter", Rank = "D", Biome = "Smelter", Name = "Плавильный реактор", Text = "Каналы расплава, жар и огненные демоны.",
			Tier = 7, TierStep = 1, Sections = { 6, 6, 5 }, Level = 20, GearScore = 80, ParSeconds = 230, Seed = 37,
			Mobs = { "SlagBot", "Smelter", "SmeltGunner", "SmeltShield", "SmeltMedic", "SlagBomber" }, Boss = "MoltenColossus", Icon = "flame" },
		{ Id = "D_Infected", Rank = "D", Biome = "Infected", Name = "Заражённый сектор", Text = "Чума подняла мёртвых. Сектор кишит зомби.",
			Tier = 9, TierStep = 1, Sections = { 5, 6, 6, 5 }, Level = 30, GearScore = 120, ParSeconds = 270, Seed = 41,
			Mobs = { "ZombieWalker", "ZombieRunner", "ZombieBrute", "InfectedSpitter", "InfectedMedic", "SporeBomber" }, Boss = "HiveMother", Icon = "skull" },
		{ Id = "D_Nexus", Rank = "D", Biome = "Nexus", Name = "Ядро Нексуса", Text = "Сердце ИИ. Его стражи не знают пощады.",
			Tier = 11, TierStep = 1, Sections = { 6, 6, 7, 5 }, Level = 42, GearScore = 170, ParSeconds = 280, Seed = 53,
			Mobs = { "PhaseAndroid", "NexusSentinel", "NanoSwarm", "WallTurret", "NexusShield", "NexusMedic" }, Boss = "Juggernaut", Icon = "eye" },
		-- higher ranks: mixed pools from several biomes, more elites with
		-- more affixes (Config.Enemies.Affixes.Count)
		{ Id = "C_Foundry", Rank = "C", Biome = "Crystal", Name = "Кристальные пещеры", Text = "Под цитаделью растут нано-кристаллы. Их охраняют ледяная нежить и турели.",
			Tier = 14, TierStep = 1, Sections = { 6, 7, 7, 6 }, Elites = { 1, 2, 2, 2 }, Level = 55, GearScore = 220, ParSeconds = 300, Seed = 61,
			Mobs = { "FrostSpider", "CryoAndroid", "HoverDrone", "WallTurret", "NanoSwarm", "CryoBomber", "NexusSentinel" }, Boss = "CryoOverseer", Icon = "flame" },
		{ Id = "C_Hive", Rank = "C", Biome = "Infected", Name = "Улей биомассы", Text = "Биомасса проросла сквозь этажи. Охотники нападают со спины.",
			Tier = 15, TierStep = 1, Sections = { 6, 7, 7, 6 }, Elites = { 1, 2, 2, 2 }, Level = 70, GearScore = 280, ParSeconds = 300, Seed = 67,
			Mobs = { "ZombieWalker", "ZombieRunner", "ZombieBrute", "InfectedStalker", "InfectedSpitter", "SporeBomber" }, Boss = "HiveMother", Icon = "skull" },
		{ Id = "B_Core", Rank = "B", Biome = "Nexus", Name = "Ядро-2", Text = "Резервное ядро. Тёмные рыцари и некроманты.",
			Tier = 17, TierStep = 1, Sections = { 7, 7, 8, 6 }, Elites = { 2, 2, 3, 2 }, Level = 90, GearScore = 360, ParSeconds = 320, Seed = 71,
			Mobs = { "PhaseAndroid", "NexusSentinel", "NexusDrone", "NexusShield", "NexusMedic", "CryoPhantom", "SlagBomber" }, Boss = "Juggernaut", Icon = "eye" },
		{ Id = "A_Citadel", Rank = "A", Biome = "Cryo", Name = "Ледяная цитадель", Text = "Замёрзшая крепость. Ледяные фантомы и ведьмы.",
			Tier = 19, TierStep = 1, Sections = { 7, 8, 8, 7 }, Elites = { 2, 3, 3, 3 }, Level = 115, GearScore = 460, ParSeconds = 340, Seed = 79,
			Mobs = { "FrostSpider", "CryoAndroid", "CryoBot", "CryoMedic", "CryoBomber", "CryoPhantom", "NexusShield" }, Boss = "CryoOverseer", Icon = "vortex" },
		{ Id = "S_Throne", Rank = "S", Biome = "Orbital", Name = "Орбитальное ИИ-ядро", Text = "Ядро ИИ на орбите. Последний рубеж.",
			Tier = 21, TierStep = 1, Sections = { 8, 8, 8, 7 }, Elites = { 3, 3, 3, 3 }, Level = 140, GearScore = 560, ParSeconds = 360, Seed = 83,
			Mobs = { "PhaseAndroid", "NexusSentinel", "InfectedBrute", "SmeltGunner", "NexusShield", "SlagBomber", "InfectedStalker", "CryoPhantom", "NanoSwarm", "WallTurret" }, Boss = "AICore", Icon = "eye" },
	},
	Texts = {
		Title = "ВРАТА",
		Locked = "Закрыто",
		NeedLevel = "Нужен %d уровень",
		NeedRank = "Пройди любые Врата ранга %s",
		Soon = "Скоро",
		Recommended = "Рекомендуется: ур. %d  •  Gear Score %d",
		Zones = "Участков: %d  •  Врагов: %d  •  Босс: %s",
		Solo = "Соло",
		Party = "Группой",
		Best = "Лучшая оценка: %s",
		NotLeader = "Начинает лидер группы",
		Busy = "Сейчас нельзя",
	},
}
Config.GateRankIndex = {}
for index, rank in ipairs(Config.Gates.Ranks) do
	Config.GateRankIndex[rank] = index
end
Config.LocationById = {}
for order, location in ipairs(Config.Gates.Locations) do
	location.Order = order
	location.Ready = location.Ready ~= false
	location.Enemies = 0
	for _, count in ipairs(location.Sections) do
		location.Enemies += count
	end
	location.BossTier = location.BossTier or (location.Tier + #location.Sections * location.TierStep) -- the very first boss is set lower
	Config.LocationById[location.Id] = location
end

-- Difficulty of a gate run (owner 30.11): picked in the Gates window for
-- every location. Harder = stronger enemies, more XP / credits / loot.
-- A difficulty opens at the location's Level + LevelAdd AND once the
-- previous one (Requires) was cleared on THIS location, so a weak player
-- can't walk into Extreme. Health / Damage = enemy multipliers (the
-- MinHits floor still applies), Xp / Credits = kill rewards, Drop = drop
-- chance, Luck = x weights of the rarest rarities (like the Luck stat),
-- RankUp = loot rolled from the next rank's tables (rarer gear), Extra /
-- MinStep = boss chest items / its first item a step rarer, Elites = +
-- elites per section.
Config.Gates.Difficulties = {
	{ Id = "Easy", Name = "Лёгкая", Short = "I", Color = Color3.fromRGB(90, 230, 110), LevelAdd = -5,
		Health = 0.6, Damage = 0.55, Xp = 0.6, Credits = 0.6, Drop = 0.75, Luck = 1, RankUp = 0, Extra = 0, MinStep = 0, Elites = 0 },
	{ Id = "Normal", Name = "Нормальная", Short = "II", Color = Color3.fromRGB(80, 170, 255), LevelAdd = 0,
		Health = 1, Damage = 1, Xp = 1, Credits = 1, Drop = 1, Luck = 1, RankUp = 0, Extra = 0, MinStep = 0, Elites = 0 },
	{ Id = "Hard", Name = "Сложная", Short = "III", Color = Color3.fromRGB(255, 160, 50), LevelAdd = 8, Requires = "Normal",
		Health = 2, Damage = 1.6, Xp = 1.7, Credits = 1.6, Drop = 1.35, Luck = 1.6, RankUp = 0, Extra = 1, MinStep = 1, Elites = 1 },
	{ Id = "Extreme", Name = "Экстрим", Short = "IV", Color = Color3.fromRGB(255, 60, 70), LevelAdd = 18, Requires = "Hard",
		Health = 3.4, Damage = 2.3, Xp = 2.6, Credits = 2.5, Drop = 1.7, Luck = 2.2, RankUp = 1, Extra = 2, MinStep = 1, Elites = 2 },
}
Config.Gates.DifficultyById = {}
for index, diff in ipairs(Config.Gates.Difficulties) do
	diff.Index = index
	Config.Gates.DifficultyById[diff.Id] = diff
end
Config.Gates.DefaultDifficulty = "Normal"
Config.Gates.DiffTexts = {
	Title = "Сложность",
	NeedLevel = "Нужен %d уровень",
	NeedClear = "Пройди «%s» на этих Вратах",
	Line = "Мобы x%s  •  Опыт x%s  •  Добыча x%s",
	RankUp = "  •  лут ранга %s",
	Cleared = "пройдено",
}

-- Is difficulty `diffId` of `location` open? level = the player's level,
-- clearedIndex = the highest difficulty index cleared there (0 = none).
function Config.DifficultyOpen(location, diffId: string, level: number, clearedIndex: number): (boolean, string?)
	local diff = Config.Gates.DifficultyById[diffId]
	if not location or not diff then
		return false, Config.Gates.Texts.Locked
	end
	local need = math.max(1, location.Level + diff.LevelAdd)
	if level < need then
		return false, Config.Gates.DiffTexts.NeedLevel:format(need)
	end
	local req = diff.Requires and Config.Gates.DifficultyById[diff.Requires]
	if req and (clearedIndex or 0) < req.Index then
		return false, Config.Gates.DiffTexts.NeedClear:format(req.Name)
	end
	return true, nil
end

-- The loot rank of a run: the location's rank, RankUp steps higher (max S).
function Config.LootRankFor(rank: string, diff): string
	local index = math.min(#Config.Gates.Ranks, (Config.GateRankIndex[rank] or 1) + (diff and diff.RankUp or 0))
	return Config.Gates.Ranks[index]
end

-- A location map (server LocationGenerator). Sizes in studs.
Config.GateMap = {
	Origin = Vector3.new(0, 0, -4000), -- far from the hub: never visible
	SlotSpacing = 1600, -- runs sit side by side along X
	MaxRuns = 24,
	ZoneSize = 84, -- square zones (default)
	Sizes = { 68, 78, 90, 104 }, -- 23.11: rooms of different sizes (seeded per location)
	BossSize = 112, -- the boss arena
	WallHeight = 26,
	Corridor = { Length = 28, Width = 18, Height = 16 },
	Covers = 7, -- cover blocks per zone
	Portals = 4, -- spawn portals per zone (on the walls)
	Pylons = 4, -- lamp pylons per zone
	Ceiling = true, -- closed halls: a roof with girders and light slits
	FloorTile = 18, -- studs per tile of the AI floor material
	-- 23.11 Hazards: every room of a location has a few floor traps of its
	-- biome; a trap shows a red circle (Warn s), then hits everyone on it
	-- - players AND enemies (lure them in!). Every = seconds between hits.
	Hazards = {
		Count = 2, Radius = 7, Warn = 1.1, Every = { 5, 8 },
		PlayerShare = 0.12, -- of the player's max HP
		MobShare = 0.35, -- of an enemy's max HP (bosses: x0.15)
		Kinds = {
			Assembly = { Name = "Пресс", Color = Color3.fromRGB(255, 190, 60) },
			Smelter = { Name = "Выброс лавы", Color = Color3.fromRGB(255, 110, 30) },
			Cryo = { Name = "Крио-выброс", Color = Color3.fromRGB(120, 230, 255) },
			Infected = { Name = "Споры", Color = Color3.fromRGB(120, 255, 90) },
			Nexus = { Name = "Разряд", Color = Color3.fromRGB(255, 61, 184) },
			Crystal = { Name = "Кристальный разряд", Color = Color3.fromRGB(170, 110, 255) },
			Orbital = { Name = "Орбитальный луч", Color = Color3.fromRGB(196, 110, 255) },
		},
	},
	-- section layouts (GateMap), shuffled per location (seeded)
	Layouts = { "Pillars", "Cross", "Core", "Split" }, -- clean rooms: one clear shape, nothing scattered
	Texts = { Zone = "ЗОНА %d", Boss = "АРЕНА" },
}

-- Sections of a location (no waves): every section already holds its
-- group of enemies, standing in the far half of the hall. They notice a
-- player within Aggro studs (or when hit) and the whole group attacks
-- together. Killing the group opens the way on at once.
--   Elites[n] = elites inside the group of section n (the last value
--   repeats), counted in the section's number.
--   Extra players: + GroupCount enemies and x (1 + GroupHealth) health each.
--   XP / credits of a kill x Reward, elites x EliteReward, swarm x SwarmReward.
Config.Sections = {
	Elites = { 0, 0, 1, 1 },
	-- 23.11: a cleared section leaves a supply cache at its exit: credits
	-- (x the kill credits of its tier), cores and an item with a chance
	Cache = { Credits = 12, Cores = 4, ItemChance = 0.25, Text = "Контейнер снабжения: +%s кр., +%d ядер" },
	Aggro = 44, -- studs: entering the room wakes its group
	ClearHeal = 0.5, -- a cleared section heals every member by this share of max HP
	Spread = 10, -- radius of a group
	GroupCount = 0.35,
	GroupHealth = 0.6,
	Reward = 1,
	EliteReward = 3,
	SwarmReward = 0.6,
	Texts = {
		Section = "УЧАСТОК %d/%d",
		Enemies = "врагов %d/%d",
		Cleared = "Участок зачищен — проход открыт",
		Boss = "АРЕНА БОССА",
		Enter = "Иди вперёд",
		Alert = "!",
	},
}

function Config.RankForRoom(room: number): string
	local list = Config.Gates.RankByRoom
	return list[math.clamp(room, 1, #list)]
end

-- Loot: ready gear (weapons, armor) and rarely artifacts. A drop is
-- personal: only the player whose run killed the mob sees it and can pick
-- it up, and only by HOLDING E. Bosses leave a chest that opens.
-- Tables[rank][enemy] = weights of rarities (missing = 0%: impossible at
-- that rank). Enemy: Normal / Elite / Boss / Red (Красные Врата).
-- Luck (Восприятие, passes, boosts) multiplies the weights of the two
-- highest rarities the table allows: it never opens a rarity early.
Config.Loot = {
	HoldSeconds = 0.5,
	Lifetime = 90, -- seconds a drop stays on the ground
	PickupRange = 16, -- server-side distance check
	PromptDistance = 10,
	DropChance = { Normal = 0.12, Elite = 0.45, Boss = 1, Red = 0.25 }, -- an item drops at all
	BossItems = 3, -- items inside a boss chest
	BossMinRarity = { E = "Uncommon", D = "Uncommon", C = "Uncommon", B = "Rare", A = "Rare", S = "Epic" }, -- first chest item is at least this
	ArtifactChance = { Normal = 0, Elite = 0.02, Boss = 0.25, Red = 0.4 }, -- an artifact on top of the gear
	LuckTop = 2, -- luck multiplies this many highest rarities of the table
	LuckCap = 2.5,
	-- 30.11 (owner): rare gear much rarer. Weights per 100 drops.
	Tables = {
		E = {
			Normal = { Common = 90, Uncommon = 9.6, Rare = 0.4 },
			Elite = { Common = 75, Uncommon = 23.5, Rare = 1.5 },
			Boss = { Common = 45, Uncommon = 50, Rare = 5 },
			Red = { Common = 30, Uncommon = 62, Rare = 8 },
		},
		D = {
			Normal = { Common = 82, Uncommon = 16.6, Rare = 1.35, Epic = 0.05 },
			Elite = { Common = 64, Uncommon = 31, Rare = 4.7, Epic = 0.3 },
			Boss = { Common = 20, Uncommon = 64, Rare = 14.5, Epic = 1.5 },
			Red = { Uncommon = 72, Rare = 24, Epic = 4 },
		},
		C = {
			Normal = { Common = 74, Uncommon = 22.8, Rare = 3, Epic = 0.2 },
			Elite = { Common = 52, Uncommon = 38, Rare = 9, Epic = 1 },
			Boss = { Uncommon = 66, Rare = 28.5, Epic = 5.4, Legendary = 0.1 },
			Red = { Uncommon = 40, Rare = 48, Epic = 11.5, Legendary = 0.5 },
		},
		B = {
			Normal = { Common = 64, Uncommon = 29, Rare = 6, Epic = 0.98, Legendary = 0.02 },
			Elite = { Common = 40, Uncommon = 44, Rare = 13, Epic = 2.9, Legendary = 0.1 },
			Boss = { Uncommon = 45, Rare = 42, Epic = 12, Legendary = 1 },
			Red = { Rare = 66, Epic = 30, Legendary = 3.9, Mythic = 0.1 },
		},
		A = {
			Normal = { Common = 52, Uncommon = 34, Rare = 11, Epic = 2.9, Legendary = 0.1 },
			Elite = { Common = 28, Uncommon = 44, Rare = 21, Epic = 6.6, Legendary = 0.38, Mythic = 0.02 },
			Boss = { Rare = 62, Epic = 32, Legendary = 5.7, Mythic = 0.3 },
			Red = { Rare = 45, Epic = 44, Legendary = 10, Mythic = 1 },
		},
		S = {
			Normal = { Common = 40, Uncommon = 38, Rare = 17, Epic = 4.6, Legendary = 0.38, Mythic = 0.02 },
			Elite = { Uncommon = 50, Rare = 34, Epic = 14, Legendary = 1.8, Mythic = 0.19, Secret = 0.01 },
			Boss = { Rare = 40, Epic = 45, Legendary = 13, Mythic = 1.9, Secret = 0.1 },
			Red = { Epic = 62, Legendary = 31, Mythic = 6.5, Secret = 0.5 },
		},
	},
	EnemyNames = { Normal = "Обычный", Elite = "Элита", Boss = "Босс", Red = "Красные Врата" },
	FlashFrom = "Legendary", -- this rarity and above: screen flash + chat line
	FloatHeight = 2.4,
	SpreadRadius = 4.5,
	BeamHeight = 16,
	Chest = { OpenSeconds = 1.2, Scale = 1 },
	Feed = { Max = 5, Seconds = 6 }, -- loot feed on the right side of the screen
	Texts = {
		Pickup = "Подобрать",
		OpenChest = "Открыть",
		ChestName = "Сундук босса",
		Announce = "%s выбил %s предмет: %s!",
		Better = "Лучше надетого",
		Artifact = "Артефакт",
	},
}

-- Mobs of the Nano-factory: 3 kinds + a boss per biome. Asset = owner
-- model (GameAssets/Mobs, MobBuilder); one model can serve several mobs:
-- Height in studs (bosses x Config.MobLooks.BossScale), Tint = color the
-- parts lean to (TintAmount 0..1), Glow = color of neon parts, Turn =
-- degrees to turn the model if it faces backwards. No model -> the
-- procedural mob Builder. What a mob drops: Config.Loot.
Config.Mobs = {
	-- Biome list (old dungeon order); gate locations name their own
	-- Mobs / Boss (Config.Gates.Locations).
	Biomes = {
		{ Kinds = { "SpiderBot", "Assembler", "AsmGunner" }, Boss = "ForemanMech" },
		{ Kinds = { "FrostSpider", "CryoAndroid", "CryoBot" }, Boss = "CryoOverseer" },
		{ Kinds = { "SlagBot", "Smelter", "SmeltGunner" }, Boss = "MoltenColossus" },
		{ Kinds = { "PhaseAndroid", "NexusSentinel", "NexusDrone" }, Boss = "Juggernaut" },
	},
	-- Role = behaviour (Config.Enemies.Roles). Asset = model in
	-- GameAssets/Mobs (procedural Builder if missing), Height in studs.
	-- Rig = rigged R15 robot in GameAssets/Mobs (avatar generator), used
	-- first; missing -> Asset -> Builder. Weapon = a GameAssets/Weapons
	-- model in its right hand (Config.Assets.WeaponFit). Spiders, drones and turrets keep
	-- their non-humanoid mesh models (Asset, rigged with a Core joint).
	Defs = {
		-- 1. Сборочный цех
		SpiderBot = { Name = "Костяной бегун", Speed = 11, Role = "Swarm", Rig = "Rig_Skeleton", Helmet = false, Asset = "Mob_SpiderBot", Height = 4.4, Glow = Color3.fromRGB(46, 230, 255), Builder = "IceSpider" },
		Assembler = { Name = "Скелет-воин", Speed = 9, Role = "Melee", Rig = "Rig_Skeleton", Helmet = false, Weapon = "Weapon_Sword_C", Asset = "Mob_Android", Height = 5.8, Glow = Color3.fromRGB(46, 230, 255), Builder = "ZombieMiner" },
		AsmGunner = { Name = "Скелет-маг", Speed = 8, Role = "Ranged", Rig = "Rig_Lich", Helmet = false, Asset = "Mob_Sniper", Height = 5.8, Glow = Color3.fromRGB(176, 104, 255), Builder = "SkeletonArcher" },
		AsmShield = { Name = "Орк-громила", Speed = 7, Role = "Shield", Rig = "Rig_Orc", Helmet = false, ClipSet = "Rig_Heavy", Asset = "Mob_ShieldBearer", Height = 6.6, Glow = Color3.fromRGB(255, 150, 60), Builder = "ZombieMiner" },
		ForemanMech = { Name = "Вождь орков", Boss = true, Rig = "Rig_Orc", Helmet = false, ClipSet = "Rig_Heavy", Asset = "Boss_Mech", AltAsset = "Mob_Mech", Height = 6.6, Tint = Color3.fromRGB(255, 120, 80), TintAmount = 0.3, Glow = Color3.fromRGB(255, 150, 60), Builder = "SlimeKing", Title = "Хозяин завода" },
		-- 2. Криолаборатория
		FrostSpider = { Name = "Ледяной костяк", Speed = 10.5, Role = "Swarm", Helmet = false, Rig = "Rig_IceSkeleton", Asset = "Mob_SpiderBot", Height = 4.4, Tint = Color3.fromRGB(160, 215, 255), TintAmount = 0.5, Glow = Color3.fromRGB(120, 230, 255), Builder = "IceSpider" },
		CryoAndroid = { Name = "Ледяной скелет-воин", Speed = 8, Role = "Melee", Weapon = "Weapon_Sword_C", Helmet = false, Rig = "Rig_IceSkeleton", Asset = "Mob_Android", Height = 6, Glow = Color3.fromRGB(46, 230, 255), Builder = "Yeti" },
		CryoBot = { Name = "Ледяная ведьма", Speed = 7, Role = "Ranged", Helmet = false, Rig = "Rig_FrostMage", Asset = "Mob_BlueBot", Height = 5.8, Glow = Color3.fromRGB(120, 230, 255), Builder = "SnowGolem" },
		CryoMedic = { Name = "Ледяная жрица", Speed = 8, Role = "Healer", Helmet = false, Rig = "Rig_FrostMage", Asset = "Mob_MedicDrone", Height = 5.6, Tint = Color3.fromRGB(200, 235, 255), TintAmount = 0.3, Glow = Color3.fromRGB(120, 230, 255), Builder = "FlyingEye" },
		CryoOverseer = { Name = "Королева льда", Helmet = false, Rig = "Rig_FrostMage", Boss = true, Asset = "Boss_AICore", AltAsset = "Mob_Overseer", Height = 6.4, Glow = Color3.fromRGB(46, 230, 255), Builder = "IceBoneLord", Title = "Страж холода" },
		-- 3. Плавильный реактор
		SlagBot = { Name = "Огненный бес", Speed = 11, Role = "Swarm", Helmet = false, Rig = "Rig_FireDemon", Asset = "Mob_SpiderBot", Height = 4.2, Glow = Color3.fromRGB(255, 160, 60), Builder = "GoblinSmith" },
		Smelter = { Name = "Огненный демон", Speed = 8.5, Role = "Melee", Helmet = false, Rig = "Rig_FireDemon", Asset = "Mob_RedAndroid", Height = 6, Glow = Color3.fromRGB(255, 140, 40), Builder = "FireImp" },
		SmeltGunner = { Name = "Демон-заклинатель", Speed = 8, Role = "Ranged", Helmet = false, Rig = "Rig_FireDemon", Asset = "Mob_Sniper", Height = 5.6, Glow = Color3.fromRGB(255, 140, 40), Builder = "SkeletonArcher" },
		SmeltShield = { Name = "Магмовый голем", Speed = 6.5, Role = "Shield", ClipSet = "Rig_Heavy", Helmet = false, Rig = "Rig_StoneGolem", Asset = "Mob_ShieldBearer", Height = 6.8, Glow = Color3.fromRGB(255, 140, 40), Builder = "MagmaGolem" },
		SmeltMedic = { Name = "Демон-жрец", Speed = 8, Role = "Healer", Helmet = false, Rig = "Rig_FireDemon", Asset = "Mob_MedicDrone", Height = 5.4, Tint = Color3.fromRGB(255, 150, 70), TintAmount = 0.3, Glow = Color3.fromRGB(255, 160, 60), Builder = "FlyingEye" },
		MoltenColossus = { Name = "Магмовый колосс", ClipSet = "Rig_Heavy", Helmet = false, Rig = "Rig_StoneGolem", Boss = true, Asset = "Boss_Mech", AltAsset = "Mob_Android", Height = 6.8, Glow = Color3.fromRGB(255, 150, 40), Builder = "FireChief", Title = "Сердце плавильни" },
		-- 4. Заражённый сектор
		InfectedCrawler = { Name = "Зомби-ползун", Speed = 12, Role = "Swarm", Helmet = false, Rig = "Rig_Zombie", Asset = "Mob_InfectedCrawler", AltAsset = "Mob_SpiderBot", Height = 4.2, Glow = Color3.fromRGB(120, 255, 90), Builder = "IceSpider" },
		InfectedBrute = { Name = "Чумной громила", Speed = 7.5, Role = "Melee", ClipSet = "ZombieBrute", Helmet = false, Rig = "Rig_Zombie", Asset = "Mob_InfectedBrute", AltAsset = "Mob_Android", Height = 7, Glow = Color3.fromRGB(120, 255, 90), Builder = "Yeti" },
		InfectedSpitter = { Name = "Зомби-плевун", Speed = 8, Role = "Ranged", Helmet = false, Rig = "Rig_Zombie", Asset = "Mob_Sniper", Height = 5.6, Tint = Color3.fromRGB(110, 200, 80), TintAmount = 0.45, Glow = Color3.fromRGB(120, 255, 90), Builder = "SkeletonArcher" },
		InfectedMedic = { Name = "Зомби-шаман", Speed = 8, Role = "Healer", Helmet = false, Rig = "Rig_Zombie", Asset = "Mob_MedicDrone", Height = 5.6, Tint = Color3.fromRGB(110, 200, 80), TintAmount = 0.45, Glow = Color3.fromRGB(120, 255, 90), Builder = "FlyingEye" },
		HiveMother = { Name = "Чумной великан", TintAmount = 0.35, Tint = Color3.fromRGB(130, 170, 110), ClipSet = "ZombieBrute", Helmet = false, Rig = "Rig_Zombie", Boss = true, Asset = "Boss_AICore", AltAsset = "Mob_Overseer", Height = 6.8, Glow = Color3.fromRGB(120, 255, 90), Builder = "AbyssLord", Title = "Источник заражения" },
		-- 5. Ядро Нексуса
		PhaseAndroid = { Name = "Призрачный рыцарь", Speed = 10, Role = "Blinker", Helmet = false, Rig = "Rig_DarkKnight", Asset = "Mob_RedAndroid", Height = 5.6, Tint = Color3.fromRGB(170, 80, 255), TintAmount = 0.5, Glow = Color3.fromRGB(46, 230, 255), Builder = "AuraGhost" },
		NexusSentinel = { Name = "Тёмный рыцарь", Speed = 10, Role = "Melee", Weapon = "Weapon_Sword_E", Helmet = false, Rig = "Rig_DarkKnight", Asset = "Mob_Overseer", Height = 6, Glow = Color3.fromRGB(255, 61, 184), Builder = "ShadowKnight" },
		NexusDrone = { Name = "Некромант", Speed = 8.5, Role = "Ranged", Helmet = false, Rig = "Rig_Lich", Asset = "Mob_Robot", Height = 5.8, Tint = Color3.fromRGB(150, 80, 255), TintAmount = 0.45, Glow = Color3.fromRGB(255, 61, 184), Builder = "FlyingEye" },
		NexusShield = { Name = "Тёмный страж", Speed = 7, Role = "Shield", ClipSet = "Rig_Heavy", Helmet = false, Rig = "Rig_DarkKnight", Asset = "Mob_ShieldBearer", Height = 6.2, Glow = Color3.fromRGB(255, 61, 184), Builder = "ShadowKnight" },
		NexusMedic = { Name = "Некромант-целитель", Speed = 8.5, Role = "Healer", Helmet = false, Rig = "Rig_Lich", Asset = "Mob_MedicDrone", Height = 5.6, Tint = Color3.fromRGB(170, 90, 255), TintAmount = 0.4, Glow = Color3.fromRGB(255, 61, 184), Builder = "FlyingEye" },
		Juggernaut = { Name = "Падший король", ClipSet = "Rig_Heavy", Helmet = false, Rig = "Rig_DarkKnight", Boss = true, Asset = "Boss_Mech", Height = 6.6, Glow = Color3.fromRGB(255, 61, 184), Builder = "AbyssLord", Title = "Воля Нексуса" },
		-- sheet 04 enemies (Studio mesh generator, GameAssets/Mobs)
		HoverDrone = { Name = "Костяной колдун", Speed = 9, Role = "Ranged", Helmet = false, Rig = "Rig_Lich", Asset = "Mob_Drone", Height = 5.6, Glow = Color3.fromRGB(46, 230, 255), Builder = "FlyingEye" },
		WallTurret = { Name = "Настенная турель", Role = "Turret", Asset = "Mob_Turret", Height = 4.4, Glow = Color3.fromRGB(46, 230, 255), Builder = "SnowGolem" },
		NanoSwarm = { Name = "Костяной рой", Speed = 10, Role = "Swarm", TintAmount = 0.3, Tint = Color3.fromRGB(200, 170, 255), Helmet = false, Rig = "Rig_Skeleton", Asset = "Mob_Swarm", Height = 4, Glow = Color3.fromRGB(46, 230, 255), Builder = "FlyingEye" },
		AICore = { Name = "Король-лич", TintAmount = 0.25, Tint = Color3.fromRGB(255, 200, 120), Helmet = false, Rig = "Rig_Lich", Boss = true, Asset = "Boss_AICore", Height = 7, Glow = Color3.fromRGB(255, 61, 184), Builder = "AbyssLord", Title = "Повелитель мёртвых" },
		-- zombies (Studio avatar generator, GameAssets/Mobs/Rig_Zombie; own head)
		ZombieWalker = { Name = "Зомби-рабочий", Speed = 5.5, Role = "Melee", Rig = "Rig_Zombie", Helmet = false, Height = 5.6, Glow = Color3.fromRGB(120, 255, 90), Builder = "ZombieMiner" },
		ZombieRunner = { Name = "Зомби-бегун", Speed = 12.5, Role = "Swarm", Rig = "Rig_Zombie", Helmet = false, Height = 4.8, Tint = Color3.fromRGB(150, 200, 130), TintAmount = 0.3, Glow = Color3.fromRGB(120, 255, 90), Builder = "ZombieMiner" },
		ZombieBrute = { Name = "Зомби-громила", Speed = 6, ClipSet = "ZombieBrute", Role = "Shield", Rig = "Rig_Zombie", Helmet = false, Height = 7.2, Tint = Color3.fromRGB(110, 150, 100), TintAmount = 0.35, Glow = Color3.fromRGB(120, 255, 90), Builder = "Yeti" },
		-- Bombers and blinkers (spiders / androids with new behaviour)
		CryoBomber = { Name = "Ледяной подрывник", Speed = 12, Role = "Bomber", Helmet = false, Rig = "Rig_IceSkeleton", Asset = "Mob_SpiderBot", Height = 3.8, Tint = Color3.fromRGB(160, 215, 255), TintAmount = 0.5, Glow = Color3.fromRGB(120, 230, 255), Builder = "IceSpider" },
		SlagBomber = { Name = "Бес-подрывник", Speed = 12, Role = "Bomber", Helmet = false, Rig = "Rig_FireDemon", Asset = "Mob_SpiderBot", Height = 3.6, Glow = Color3.fromRGB(255, 140, 40), Builder = "GoblinSmith" },
		SporeBomber = { Name = "Раздутый зомби", Speed = 11, Role = "Bomber", TintAmount = 0.35, Tint = Color3.fromRGB(140, 200, 100), Helmet = false, Rig = "Rig_Zombie", Asset = "Mob_InfectedCrawler", AltAsset = "Mob_SpiderBot", Height = 3.8, Glow = Color3.fromRGB(120, 255, 90), Builder = "IceSpider" },
		CryoPhantom = { Name = "Ледяной фантом", Speed = 9, Role = "Blinker", Helmet = false, Rig = "Rig_FrostMage", Asset = "Mob_Android", Height = 5.4, Tint = Color3.fromRGB(150, 215, 255), TintAmount = 0.5, Glow = Color3.fromRGB(46, 230, 255), Builder = "AuraGhost" },
		InfectedStalker = { Name = "Зомби-охотник", Speed = 10, Role = "Blinker", Helmet = false, Rig = "Rig_Zombie", Asset = "Mob_Android", Height = 5.6, Tint = Color3.fromRGB(110, 200, 80), TintAmount = 0.45, Glow = Color3.fromRGB(120, 255, 90), Builder = "AuraGhost" },
	},
}
for id, def in pairs(Config.Mobs.Defs) do
	def.Id = id
end

-- Enemy behaviour (server MobAI). Every attack is telegraphed: the mob
-- flashes red, ranged shots draw their line on the floor, area attacks
-- draw a circle / rectangle that fills up, and only then hit.
--   Health / Damage = x of Config.MobHealth / MobDamage of the tier,
--   Speed = walk speed, Range = attack reach (from the mob's surface),
--   Cooldown / Telegraph = seconds.
-- Run results: grade by time (x ParSeconds of the location) and deaths;
-- the boss chest of a better grade holds more items (Items) and its first
-- item is at least a step rarer (MinStep). Damage taken lowers a grade
-- by one when it is above DamagedShare of the team's max health x 4.
Config.Grades = {
	{ Id = "S", Time = 1, Items = 2, MinStep = 1, Color = Color3.fromRGB(255, 201, 60) },
	{ Id = "A", Time = 1.35, Items = 1, MinStep = 0, Color = Color3.fromRGB(170, 90, 255) },
	{ Id = "B", Time = 1.8, Items = 0, MinStep = 0, Color = Color3.fromRGB(70, 140, 255) },
	{ Id = "C", Time = math.huge, Items = 0, MinStep = 0, Color = Color3.fromRGB(150, 160, 175) },
	DeathStep = 1, -- every death of the team: one grade lower
	ReturnSeconds = 60, -- after the boss: back to the hub
	Texts = {
		Title = "ИТОГИ",
		Won = "Врата закрыты",
		Failed = "Провал",
		Left = "Забег прерван",
		Time = "Время",
		Damage = "Урон",
		Kills = "Убито",
		Deaths = "Смертей",
		Bonus = "Бонус оценки: +%d предм. в сундуке",
		Loot = "Добыча",
		NoLoot = "Ничего не подобрано",
		Again = "Ещё раз",
		Hub = "В хаб",
		Return = "Возврат в хаб через %d с",
	},
}

-- Red Gates: a server event. Every Interval seconds (first after First)
-- red gates open in the Gate hall for Duration seconds: harder enemies,
-- the Red loot table for everything, no way out before the boss is down.
Config.RedGate = {
	First = 240,
	Interval = 900,
	Duration = 300,
	Health = 1.8, -- enemy health x
	Damage = 1.4, -- enemy damage x
	ExtraEnemies = 2, -- per section
	Color = Color3.fromRGB(255, 50, 60),
	Texts = {
		Open = "Открылись Красные Врата!",
		OpenLine = "%s  •  ранг %s  •  %d:%02d",
		Closed = "Красные Врата закрылись",
		Name = "КРАСНЫЕ ВРАТА",
		NoExit = "Из Красных Врат не выйти до победы",
		Enter = "Войти",
	},
}

-- Groups (PartyService): invites, search, start together.
Config.Party = {
	Max = 4,
	InviteSeconds = 20,
	SearchSeconds = 30, -- search: start with whoever is found after this
	Countdown = 3, -- seconds before the group is sent through the gate
	Texts = {
		Invite = "%s зовёт тебя в группу",
		Accept = "Принять",
		Decline = "Отказаться",
		Joined = "%s в группе",
		Left = "%s покинул группу",
		Full = "Группа полна",
		InGroup = "Игрок уже в группе",
		Search = "Поиск группы…  %d с",
		Starting = "Отправление через %d…",
		Leave = "Покинуть группу",
		InviteTitle = "Пригласить",
		Nobody = "Других игроков на сервере нет",
		Group = "ГРУППА",
		Solo = "Ты один. Пригласи игроков или найди группу.",
	},
}

Config.Enemies = {
	Roles = {
		-- 23.11: one rhythm for everyone - a clear wind-up, a strike, then
		-- Recover seconds of standing still. Speed here is the default; a
		-- kind sets its own (Config.Mobs.Defs[*].Speed): zombie walkers
		-- shamble at 5.5, runners sprint at 12.5. The player runs at 16.
		Melee = { Health = 1, Damage = 1, Speed = 9, Range = 5, Cooldown = 1.8, Telegraph = 0.6 },
		Swarm = { Health = 0.35, Damage = 0.45, Speed = 11, Range = 4, Cooldown = 1.4, Telegraph = 0.45, Pack = 3 },
		Ranged = { Health = 0.75, Damage = 0.9, Speed = 8, Range = 40, Keep = 22, Cooldown = 2.6, Telegraph = 0.8, Width = 2.6 },
		Shield = { Health = 1.7, Damage = 1.1, Speed = 7, Range = 5.5, Cooldown = 2.2, Telegraph = 0.7, Front = 70, Block = 0.8 },
		Healer = { Health = 0.7, Damage = 0, Speed = 8, Keep = 26, Every = 4, Heal = 0.18, Range = 30 },
		-- a wall turret: never moves, long range, shoots bolts (sheet 04)
		Turret = { Health = 1.1, Damage = 1, Speed = 0, Range = 52, Keep = 0, Cooldown = 2.2, Telegraph = 0.7, Width = 2.4 },
		-- runs at the player, stops, flashes and blows itself up (Radius)
		Bomber = { Health = 0.4, Damage = 2.2, Speed = 12, Range = 6, Radius = 9, Telegraph = 0.9, Cooldown = 99 },
		-- blinks behind the player (Blink seconds apart), then strikes
		Blinker = { Health = 0.8, Damage = 1.1, Speed = 9, Range = 5, Cooldown = 1.8, Telegraph = 0.55, Blink = 6, BlinkFrom = 12 },
	},
	RoleNames = { Melee = "ближний бой", Swarm = "рой", Ranged = "стрелок", Shield = "щитоносец", Healer = "лекарь", Bomber = "подрывник", Blinker = "телепортер", Turret = "турель" },
	DeathSeconds = 1.4, -- a rigged mob stays this long after death (animation + dissolve)
	-- Animations of rigged mobs (client MobFx): clip ids from the Studio
	-- animation generator; From..To = the part played, Hit = the strike
	-- moment (the wind-up holds there while the server's telegraph runs).
	-- Id "" = no clip: the body still leans / recoils procedurally.
	-- Shoot = the ranged mobs' attack (else Attack). WindUp = seconds from
	-- the start of the clip to its Hit pose (it then holds there).
	Clips = {
		Idle = { Id = "rbxassetid://507766388", Loop = true }, -- 30.11: the standard Roblox idle (the generated stance looked silly)
		Walk = { Id = "rbxassetid://71489987240856", Loop = true, Speed = 1, Pace = 10 },
		-- 24.11: a real punch - the fist goes back, a step and a straight hit
		-- (the old clip barely moved the arms, the owner saw no attack)
		Attack = { Id = "rbxassetid://99494124830302", From = 0.5, To = 1.56, Hit = 1.2 },
		Shoot = { Id = "rbxassetid://140309687212400", From = 0.4, To = 2.4, Hit = 1.05 },
		Hurt = { Id = "rbxassetid://124936625962581", From = 3, To = 4 },
		Death = { Id = "rbxassetid://94694447003331", From = 0.4, To = 2.6 },
	},
	-- Own clips per rig (Config.Mobs.Defs[*].ClipSet, else its Rig name):
	-- they replace the shared ones above. Made with the Studio animation
	-- generator on these rigs (24.11).
	ClipSets = {
		-- heavy loaders: both fists up and down onto the floor
		Rig_Heavy = { Attack = { Id = "rbxassetid://71854937890077", From = 0.2, To = 1.9, Hit = 1.0 } },
		-- zombies: a hunched shamble and a two-handed claw slam
		Rig_Zombie = {
			Walk = { Id = "rbxassetid://136975549763504", Loop = true, Pace = 6 },
			Attack = { Id = "rbxassetid://75405640341736", From = 0.4, To = 1.9, Hit = 1.3 },
		},
		-- the zombie brute slams like a heavy, walks like a zombie
		ZombieBrute = {
			Walk = { Id = "rbxassetid://136975549763504", Loop = true, Pace = 6 },
			Attack = { Id = "rbxassetid://71854937890077", From = 0.2, To = 1.9, Hit = 1.0 },
		},
	},
	WindUp = 0.5,
	-- Rigged mobs (MobBuilder.fromRig): the generated human head is hidden
	-- and this steel helmet (GameAssets/Mobs) is welded on, size x
	-- HelmetScale of the head, with a thin visor light (Glow of the mob,
	-- else Visor). def.Helmet = false keeps the rig's own head.
	Rig = { Helmet = "Part_RobotHead", HelmetScale = 1.25, Visor = Color3.fromRGB(255, 150, 40) },
	-- Elite affixes (Diablo-style): every elite rolls Count[rank] different
	-- ones; each adds danger and Loot share of extra drop weight. Shown in
	-- the elite's name and as a colored glow.
	--   Explosive  on death: a red circle, then a blast (Radius, Delay, Mult x damage)
	--   Vampire    heals Heal x the damage it deals
	--   Shielded   every Every s: a bubble for Seconds, damage taken x Take
	--   Swift      walk speed x Speed, attack cooldown x Cooldown
	--   Summoner   every Every s: Count swarm adds of its location
	--   Thorns     Reflect x the damage taken goes back to the attacker (not lethal)
	Affixes = {
		Count = { E = 1, D = 1, C = 2, B = 2, A = 3, S = 3 },
		Loot = 0.35,
		List = {
			{ Id = "Explosive", Name = "Взрывной", Color = Color3.fromRGB(255, 120, 40), Radius = 10, Delay = 1.1, Mult = 2 },
			{ Id = "Vampire", Name = "Вампир", Color = Color3.fromRGB(220, 40, 70), Heal = 0.6 },
			{ Id = "Shielded", Name = "Защищённый", Color = Color3.fromRGB(80, 170, 255), Every = 9, Seconds = 3, Take = 0.15 },
			{ Id = "Swift", Name = "Стремительный", Color = Color3.fromRGB(255, 230, 90), Speed = 1.25, Cooldown = 0.75 },
			{ Id = "Summoner", Name = "Призыватель", Color = Color3.fromRGB(190, 90, 255), Every = 10, Count = 2 },
			{ Id = "Thorns", Name = "Шипастый", Color = Color3.fromRGB(150, 255, 120), Reflect = 0.12 },
		},
	},
	Elite = {
		Scale = 1.35,
		Health = 4,
		Damage = 1.6,
		Aura = Color3.fromRGB(255, 61, 184), -- magenta like the elite android on sheet 04
		Shockwave = { Every = 7, Radius = 11, Telegraph = 1, Mult = 2 }, -- the extra attack
		Prefix = "Элитный ",
	},
	-- Bosses (server MobAI, client GateHud / MobFx). Attacks, picked at
	-- random (never the same twice): Slam (circle around), Charge (line,
	-- then a dash), Cone (fan in front), Wave (a ring of energy runs out
	-- along the floor - jump over it), Barrage (circles under the
	-- players); from phase 2 also Volley (a fan of projectiles) and
	-- Summon. Phase 2 = rage at Phases[1] of health: faster (Rage.Speed),
	-- a red glow, attacks come more often (PhaseSpeed).
	Boss = {
		Phases = { 0.5 }, -- health shares where phase 2 starts
		Every = 3.2, -- seconds between special attacks (x PhaseSpeed of the phase)
		PhaseSpeed = { 1, 0.7 },
		Slam = { Radius = 16, Telegraph = 1.2, Mult = 2.5 },
		Charge = { Length = 36, Width = 8, Telegraph = 1, Mult = 2.2, Speed = 70 },
		Cone = { Radius = 24, Angle = 70, Telegraph = 1, Mult = 2.2 },
		Wave = { Radius = 36, Speed = 24, Band = 2.2, Telegraph = 0.9, Mult = 1.8, Rings = 1, PerPhase = 1, Gap = 0.7 },
		Barrage = { Count = 3, PerPhase = 2, Radius = 7, Telegraph = 1.1, Mult = 1.7 },
		Volley = { Count = 5, Spread = 60, Range = 46, Width = 2.4, Telegraph = 0.9, Mult = 1.3, FromPhase = 2 },
		Summon = { Count = 3, FromPhase = 2 },
		Rage = { Color = Color3.fromRGB(255, 70, 40), Speed = 1.3 },
		-- the entrance: the camera circles the arena (Orbit degrees), the
		-- boss falls from DropHeight at DropAt for DropSeconds, a hit with
		-- dust and a roar, then the name and title.
		IntroSeconds = 2.6,
		Intro = { DropAt = 0.7, DropSeconds = 0.35, DropHeight = 60, Orbit = 70, Knock = 75, KnockRadius = 34 },
		DeathSlowmo = 1.8, -- seconds the camera holds on the dying boss
		Texts = { Phase = "ФАЗА %d", Rage = "ЯРОСТЬ", Intro = "%s", Summon = "%s зовёт подкрепление!" },
	},
	-- Melee strikes: a lunge of Distance studs in Seconds, the player is
	-- knocked back (studs/s; elites and bosses harder). Within Surround.From
	-- studs melee mobs spread around the player instead of queueing.
	-- Ranged mobs side-step Strafe.Distance every Strafe.Every seconds.
	TurnResponsiveness = 18, -- how fast a standing mob turns to its target (AlignOrientation)
	-- stuck guard (MobAI): checked Every seconds; a mob inside a wall,
	-- under the floor or off it (floor further than FloorTolerance from the
	-- zone floor) for Seconds goes back to its last good spot
	Stuck = { Every = 1, Seconds = 1.5, FloorTolerance = 3 },
	Lunge = { Distance = 0, Seconds = 0.12, Knock = 30, KnockElite = 48 }, -- Distance 0: no lunge (it looked like a teleport)
	Recover = 0.5, -- after a strike the mob stands still this long
	Surround = { From = 14 },
	Strafe = { Every = 1.6, Distance = 7 },
	-- Ranged shots are visible projectiles (client AbilityFx "Bolt"): they
	-- fly at Speed studs/s, a wall stops them, and a mob without a clear
	-- line to its target walks closer instead of shooting.
	Projectile = { Speed = 65, Size = 0.9 },
	TelegraphColor = Color3.fromRGB(255, 70, 60),
	HealColor = Color3.fromRGB(90, 230, 110),
}
Config.AffixById = {}
for _, affix in ipairs(Config.Enemies.Affixes.List) do
	Config.AffixById[affix.Id] = affix
end

-- Охотничий азарт (kill streak, server StreakService, HUD GateHud):
-- every kill within Window seconds of the last one adds a stack (up to
-- Max). Each stack: +Xp / +Loot (drop chance) / +Credits share. Reaching
-- a Milestone pays a bonus: Credits x the kill credits of the tier, Items
-- = extra item drops of the location's table, Chest = an elite chest.
-- Elites count Elite stacks. The streak ends when the window runs out.
Config.Streak = {
	Window = 6,
	Max = 60,
	Elite = 3,
	Per = { Xp = 0.015, Loot = 0.01, Credits = 0.01 },
	Milestones = {
		{ At = 10, Credits = 6, Items = 1, Text = "Серия ×10" },
		{ At = 25, Credits = 15, Items = 2, Text = "Серия ×25" },
		{ At = 45, Credits = 30, Items = 2, Chest = true, Text = "Серия ×45 — сундук!" },
	},
	Texts = { Title = "АЗАРТ", Bonus = "+%d%% опыта  ·  +%d%% добычи", Lost = "Серия прервана" },
	Color = Color3.fromRGB(255, 140, 40),
}

-- Контракты забега: every gate run rolls one side goal (DungeonRuns),
-- shown under the run panel. Done by the boss kill = Reward for every
-- member: Crystals + Items more in the boss chest.
--   Elites   kill Goal[rank] elites (only where the location has elites)
--   Time     beat the boss within Share x ParSeconds of the location
--   NoDeath  nobody dies
--   Streak   reach an Охотничий азарт streak of Goal[rank]
Config.Contracts = {
	ShowSeconds = 5, -- the contract line shows this long at the start and when done / failed
	Reward = { Crystals = 3, Items = 1 },
	List = {
		{ Id = "Elites", Text = "Убей элит: %d / %d", Goal = { E = 1, D = 2, C = 4, B = 5, A = 6, S = 7 } },
		{ Id = "Time", Text = "Закрой Врата за %d:%02d", Share = 1.15 },
		{ Id = "NoDeath", Text = "Пройди без смертей" },
		{ Id = "Streak", Text = "Серия азарта: ×%d / ×%d", Goal = { E = 12, D = 18, C = 24, B = 28, A = 32, S = 36 } },
	},
	Texts = {
		Title = "КОНТРАКТ",
		Done = "Контракт выполнен! Награда — после босса",
		Failed = "Контракт провален",
		Reward = "Контракт: +%d Кристаллов и +%d предмет в сундуке",
	},
	Colors = { Active = Color3.fromRGB(46, 230, 255), Done = Color3.fromRGB(90, 230, 110), Failed = Color3.fromRGB(255, 70, 60) },
}

-- Чёрный рынок (MarketService, the first tab of the store): a personal
-- set of offers for credits that changes every RefreshSeconds (the same
-- for the whole window, each offer bought once). Price = Price x the
-- credits of a kill in the player's record tier, so it keeps up with the
-- player. Item offers are gear of the player's level; their rarity is
-- capped by the best rarity the player's gate rank can drop.
-- Chance = the offer appears with this chance (else the slot is empty).
Config.Market = {
	RefreshSeconds = 600,
	Slots = {
		{ Kind = "Item", Rarity = "Uncommon", Price = 40 },
		{ Kind = "Item", Rarity = "Rare", Price = 110 },
		{ Kind = "Item", Rarity = "Epic", Price = 320, Chance = 0.5 },
		{ Kind = "Cores", Amount = 30, Price = 35 },
		{ Kind = "Boost", Boost = "Xp", Minutes = 15, Price = 120 },
		{ Kind = "Crystals", Amount = 3, Price = 400 },
	},
	Texts = {
		Tab = "Рынок",
		Line = "Товары меняются каждые 10 минут",
		Refresh = "Новые товары через %d:%02d",
		Bought = "Куплено",
		NoCredits = "Не хватает кредитов",
		Full = "Инвентарь полон",
		Done = "Куплено: %s",
		Cores = "Нано-ядра ×%d",
		Boost = "x2 опыт · %d мин",
		Crystals = "Кристаллы ×%d",
	},
}

-- The player in combat. Health regenerates only when nothing hit the
-- player for RegenDelay seconds (the default Roblox regen is disabled).
Config.Player = {
	Health = 150, -- base max health (+ level, + armor)
	RegenDelay = 4, -- seconds without being hit before regen starts (rate: Stats.Regen)
}

---------------------------------------------------------------------
-- CLASSES, COMBAT, SKILL TREES
---------------------------------------------------------------------

-- Exactly 3 classes. Weapon models follow the class (Config.Assets.
-- WeaponModels[Class]); any owned weapon works with any class, its look
-- and the attack style come from the class. Tags = role tags on the
-- class card (Icon + Text), Difficulty 1..5, Key = 3 node ids shown as
-- the "key abilities" on the selection screen. Avatar = the unique class
-- character on the card (rigged R15 model in GameAssets/Avatars, made with
-- the Studio avatar generator); it holds the class weapon and plays the
-- class idle stance. Never the player's own avatar.
Config.Classes = {
	{
		Id = "Blade", Name = "Клинок", Icon = "sword", Color = Color3.fromRGB(46, 200, 255),
		Short = "Ближний бой: нано-меч и энергощит. Комбо из 3 ударов, блок.",
		Text = "Боец ближнего боя. Держит удар энергощитом, рубит комбо из трёх ударов, третий бьёт по дуге. Блок [F] снимает 70% урона.",
		Tags = { { Icon = "shield", Text = "Танк" }, { Icon = "sword", Text = "Урон" }, { Icon = "bolt", Text = "Контроль" } },
		Difficulty = 2,
		Key = { "Blade_A3", "Blade_D1", "Blade_C1" },
		Avatar = "Class_Blade",
		Art = { Set = "Ice", Clip = "SwordSmash", At = 0.85 },
	},
	{
		Id = "Pulse", Name = "Импульс", Icon = "spear", Color = Color3.fromRGB(255, 61, 184),
		Short = "Энерго-копьё: 2 удара и удар на 360°, рывок с ударом.",
		Text = "Подвижный боец с энерго-копьём. Два быстрых укола и третий удар на 360° по всем вокруг. Рывок [Shift] бьёт всех на пути.",
		Tags = { { Icon = "burst", Text = "Область" }, { Icon = "dash", Text = "Рывки" }, { Icon = "flame", Text = "Бурст" } },
		Difficulty = 3,
		Key = { "Pulse_A3", "Pulse_A6", "Pulse_C3" },
		Avatar = "Class_Pulse",
		Art = { Set = "Abyss", Clip = "SpearLunge", At = 0.3 },
	},
	{
		Id = "Gunner", Name = "Стрелок", Icon = "blaster", Color = Color3.fromRGB(255, 201, 60),
		Short = "Плазменный бластер: каждый 3-й выстрел залп, заряженный выстрел.",
		Text = "Бьёт издалека. Каждый третий выстрел — залп по нескольким целям. Зажми атаку, чтобы зарядить мощный выстрел. Турели и ловушки.",
		Tags = { { Icon = "target", Text = "Точность" }, { Icon = "dash", Text = "Дистанция" }, { Icon = "sword", Text = "Урон" } },
		Difficulty = 3,
		Key = { "Gunner_A1", "Gunner_A3", "Gunner_S3" },
		Avatar = "Class_Gunner",
		Art = { Set = "Bone", Clip = "GunCharged", At = 0.9 },
	},
}
Config.ClassById = {}

-- Кристаллы: the rare currency. Every member gets Boss after a boss and
-- FirstClear for the first clear of a location.
Config.Crystals = {
	Name = "Кристаллы",
	Color = Color3.fromRGB(170, 110, 255),
	Boss = 2,
	FirstClear = 15,
	Texts = { Got = "+%d кристаллов", NotEnough = "Нужно %d кристаллов" },
}

-- AFK zone (AfkService): a calm floating platform far above the city.
-- While a player stands there, every Tick seconds the server gives:
--   XP = XpShare of the XP to the next level (x level-up speed, so it
--   stays a slow but steady share at every level), credits = CreditsTicks
--   kills' worth of the record gate tier, Кристаллы with CrystalChance,
--   an item with ItemChance (rarity by Items; no high rarities).
-- HourLimit = rewarded ticks per hour (the hour starts at the first
-- tick); after it only MinCredits per tick. AFK is much weaker than
-- active play: ~1/6 of the XP of fighting at the same level.
Config.AFK = {
	Tick = 10, -- seconds
	XpShare = 0.0035, -- of XpToNext(level) per tick (~2%/min)
	CreditsTicks = 0.6, -- x KillCredits(record tier) per tick
	CrystalChance = 0.02, -- per tick
	ItemChance = 0.04, -- per tick
	Items = { Common = 86, Uncommon = 13, Rare = 1 }, -- weights; nothing higher
	HourLimit = 180, -- rewarded ticks per hour (30 minutes of full rewards)
	MinCredits = 1, -- per tick after the limit
	Origin = Vector3.new(135, 0, 92), -- the small island south-east of the hub (sheet 01), linked by a light bridge
	Radius = 46,
	Texts = {
		Title = "АФК-ЗОНА",
		Time = "Время",
		Got = "Получено",
		Xp = "Опыт",
		Credits = "Кредиты",
		Crystals = "Кристаллы",
		Items = "Предметы",
		Chances = "Шансы за %d с",
		Limit = "Лимит наград на этот час исчерпан — только %d кр. за %d с. Новый час через %s",
		LimitLeft = "Полные награды ещё %s в этом часе",
		Leave = "Выйти",
		Enter = "АФК",
		Busy = "Сейчас нельзя",
		Welcome = "АФК-зона: награды капают, пока ты здесь",
		Hologram = "НАГРАДЫ АФК",
	},
}

-- The level-up moment (client LevelUp.luau): a pillar of light and a
-- ring of particles on the character (everyone sees it), a flash, a short
-- camera zoom, the sound Config.Assets.Sounds.LevelUp and the window
-- "[СИСТЕМА] УРОВЕНЬ ПОВЫШЕН". Level-ups within Gather seconds are
-- summed up in one window.
Config.LevelUpFx = {
	Gather = 0.4,
	BannerSeconds = 3, -- the big level-up window fades after this
	BigEvery = 10, -- the big window only when a level of 10, 20, ... is reached
	ToastSeconds = 2, -- else a small plate at the top centre this long
	PillarSeconds = 1.6,
	PillarColor = Color3.fromRGB(120, 235, 255),
	RingColor = Color3.fromRGB(255, 214, 110),
	ZoomFov = 8, -- degrees closer
	ZoomSeconds = 0.6,
	Texts = {
		System = "[ СИСТЕМА ]",
		Title = "УРОВЕНЬ ПОВЫШЕН",
		Levels = "Ур. %d   »   Ур. %d",
		Short = "УРОВЕНЬ %d",
		Stats = "+%d очка характеристик",
		Skills = "+%d очко навыков",
		Health = "Макс. HP  +%d",
		Damage = "Атака  +%s%%",
		Opened = "ОТКРЫЛОСЬ",
		Node = "Навык «%s» (ветка %s)",
		Nodes = "Новых навыков в дереве: %d",
		Gate = "Врата ранга %s",
		Rank = "Звание: %s",
		Stronger = "Урон %s  ·  Макс. HP %s",
		Spend = "Распределить",
		Later = "Позже",
	},
}

-- Gifts for time in the game today (EngageService): at each Minute a
-- gift becomes ready; the HUD shows the next one with a timer, a click
-- claims it. The minutes count only while playing, reset every day.
Config.Gifts = {
	List = {
		{ Minute = 10, Credits = 150 },
		{ Minute = 20, Crystals = 5 },
		{ Minute = 30, Credits = 400, Cores = 20 },
		{ Minute = 60, Crystals = 15 },
	},
	Texts = { Ready = "Подарок готов!", Next = "Подарок через %s", Done = "Подарки на сегодня собраны", Got = "Подарок: %s" },
}

-- Promo codes (Settings window). Case does not matter, each works once
-- per player; Ends = os.time() after which a code is closed (nil = never).
Config.Codes = {
	NANO = { Crystals = 25, Credits = 500 },
	RELEASE = { Crystals = 50 },
	GATES = { Cores = 50, Credits = 300 },
	Texts = { Placeholder = "Введи код", Redeem = "Активировать", Ok = "Код принят: %s", Used = "Этот код уже активирован", Bad = "Нет такого кода" },
}

-- Achievements (EngageService): Kind counters from data.Stats / the save,
-- Target to reach; the reward (Кристаллы and maybe a Title) is given at
-- once with a System notice. The title can be worn (Status window).
Config.Achievements = {
	{ Id = "kill100", Kind = "Kills", Target = 100, Name = "Первая сотня", Text = "Убей 100 врагов", Crystals = 10 },
	{ Id = "kill1000", Kind = "Kills", Target = 1000, Name = "Гроза машин", Text = "Убей 1000 врагов", Crystals = 30, Title = "Гроза машин" },
	{ Id = "boss1", Kind = "Bosses", Target = 1, Name = "Первый босс", Text = "Победи босса", Crystals = 10 },
	{ Id = "boss25", Kind = "Bosses", Target = 25, Name = "Охотник на боссов", Text = "Победи 25 боссов", Crystals = 30, Title = "Охотник на боссов" },
	{ Id = "runs10", Kind = "Runs", Target = 10, Name = "Ходок", Text = "Войди во Врата 10 раз", Crystals = 10 },
	{ Id = "level10", Kind = "Level", Target = 10, Name = "Оператор", Text = "Достигни 10 уровня", Crystals = 15 },
	{ Id = "level25", Kind = "Level", Target = 25, Name = "Страж Цитадели", Text = "Достигни 25 уровня", Crystals = 40, Title = "Страж Цитадели" },
	{ Id = "rankD", Kind = "RankD", Target = 1, Name = "Ранг D", Text = "Пройди любые Врата ранга D", Crystals = 20 },
	{ Id = "gradeS", Kind = "GradeS", Target = 1, Name = "Безупречно", Text = "Получи оценку S", Crystals = 15, Title = "Безупречный" },
	{ Id = "enhance10", Kind = "Enhance", Target = 10, Name = "Мастер заточки", Text = "Заточи предмет до +10", Crystals = 25, Title = "Кузнец" },
	{ Id = "pull1", Kind = "Pulls", Target = 1, Name = "Первая капсула", Text = "Сделай крутку в Терминале снабжения", Crystals = 5 },
	{ Id = "play5h", Kind = "PlayHours", Target = 5, Name = "Старожил", Text = "Проведи в игре 5 часов", Crystals = 30, Title = "Старожил" },
}

-- Pulls at the Терминал снабжения (GachaService, window Supply). A pull
-- gives a ready item of the banner's kind for the player's class, item
-- level = the player's best gate tier x Items.LevelPerRoom (at least
-- MinLevel). Rates are shown in the window as they are here (percent).
-- Pity: the SinceEpic-th pull without Epic+ is Epic+; the SinceLegendary-th
-- without Legendary+ is Legendary. An item whose base and rarity the player
-- already owns is a duplicate: it turns into Нано-ядра (DuplicateCores).
-- Paid pulls (Кристаллы bought for Robux) are off where
-- PolicyService.ArePaidRandomItemsRestricted: then only earned ones count.
Config.Gacha = {
	Banners = {
		{ Id = "Weapon", Name = "Оружие", Kind = "W", Icon = "sword", Text = "Мечи, копья и бластеры твоего класса" },
		{ Id = "Armor", Name = "Броня", Kind = "A", Icon = "shield", Text = "Шлемы, нагрудники и поножи" },
	},
	Cost = { One = 10, Ten = 90 },
	Rates = { Uncommon = 55, Rare = 33, Epic = 9, Legendary = 2.6, Mythic = 0.4 },
	Pity = { Epic = 10, Legendary = 60 },
	MinLevel = 10,
	DuplicateCores = { Common = 2, Uncommon = 4, Rare = 10, Epic = 25, Legendary = 60, Mythic = 150, Secret = 400 },
	RevealSeconds = 0.9, -- one capsule opening
	Texts = {
		Title = "ТЕРМИНАЛ СНАБЖЕНИЯ",
		One = "Крутка x1",
		Ten = "Крутка x10",
		Rates = "Шансы",
		PityEpic = "Эпик гарантирован через %d",
		PityLegendary = "Легендарный через %d",
		Duplicate = "Дубликат: +%d ядер",
		Restricted = "В твоём регионе крутки за купленные Кристаллы недоступны — тратятся только заработанные",
		NotEnough = "Нужно %d Кристаллов",
		Full = "Инвентарь полон",
		Skip = "Пропустить",
		Done = "Готово",
	},
}

-- Class change in the Academy (the first pick is free): Нано-кредиты,
-- Кристаллы or Robux (Config.Products "ClassChange"; Id 0 -> "Скоро").
-- Only in the hub. Every class keeps its own skill tree progress.
Config.ClassChange = {
	Credits = function(level: number): number
		return 400 + 80 * level
	end,
	Crystals = 40,
	Product = "ClassChange",
	Texts = {
		Title = "СМЕНА КЛАССА",
		Ask = "Сменить класс на «%s»?",
		Note = "Прогресс дерева навыков каждого класса сохраняется. Оружие возьмёт вид нового класса.",
		Credits = "%s кр.",
		Crystals = "%d кристаллов",
		Robux = "R$ %d",
		Soon = "Скоро",
		Cancel = "Отмена",
		HubOnly = "Сменить класс можно только в хабе",
		NoCredits = "Нужно %s нано-кредитов",
		Waiting = "Ждём покупку…",
		Free = "Первый выбор — бесплатно",
	},
}
for order, class in ipairs(Config.Classes) do
	class.Order = order
	Config.ClassById[class.Id] = class
end

-- Basic attacks, block, dash (numbers of the class mechanics).
Config.Combat = {
	-- The glowing slash of melee hits (client Swing.slashArc): an arc
	-- from From to To degrees (0 = straight ahead, + = to the right),
	-- Radius studs, Thick = blade height, Tilt = roll of the arc,
	-- Stab = a straight thrust instead. Sweep / Fade in seconds.
	Slash = {
		Sweep = 0.07,
		Fade = 0.22,
		Shapes = {
			Default = {
				Combo1 = { From = -70, To = 70, Radius = 5.5, Thick = 0.6, Tilt = 18 },
				Combo2 = { From = 70, To = -70, Radius = 5.5, Thick = 0.6, Tilt = -20 },
				Combo3 = { From = -110, To = 110, Radius = 7.5, Thick = 1.1, Tilt = 0, Count = 20 },
				Strike = { From = -90, To = 90, Radius = 7, Thick = 1, Tilt = 70 },
				Stun = { From = -60, To = 60, Radius = 6, Thick = 0.8, Tilt = 60 },
				Wave = { From = -50, To = 50, Radius = 10, Thick = 1.2, Tilt = 0 },
				Spin = { From = -180, To = 180, Radius = 8, Thick = 1, Tilt = 0, Count = 28 },
				Quake = { From = -180, To = 180, Radius = 9, Thick = 0.8, Height = -2.4, Count = 28 },
				Trap = { From = -180, To = 180, Radius = 6, Thick = 0.6, Height = -2.4, Count = 20 },
			},
			Pulse = {
				Combo1 = { Stab = true, Radius = 7 },
				Combo2 = { From = -100, To = 100, Radius = 7, Thick = 0.7, Tilt = 8 },
				Combo3 = { From = -180, To = 180, Radius = 8.5, Thick = 1, Tilt = 0, Count = 30 },
			},
		},
	},
	Blade = { Range = 10, Combo = { 1, 1, 1.6 }, ComboWindow = 1.4, ThirdArc = 7 }, -- 3rd hit also hits mobs within ThirdArc of the target
	Pulse = { Range = 12, Combo = { 1, 1.1, 1.3 }, ComboWindow = 1.4, ThirdRadius = 11 }, -- 3rd hit: everyone around
	Gunner = { Range = 70, VolleyEvery = 3, VolleyTargets = 3, VolleyMult = 0.8, ChargeSeconds = 0.9, ChargeMult = 3 },
	Block = { Reduction = 0.7, WalkSpeed = 8, Key = Enum.KeyCode.F },
	Dash = { Distance = 16, Cooldown = 4, Seconds = 0.22, PulseMult = 1.4, Width = 6, IFrames = 0.35, Gap = 1.5 }, -- Gap: stops this far before a wall -- invulnerable for IFrames seconds
	AutoAim = 26, -- abilities without a target hit the nearest enemy within this range
	MaxStun = 4, -- seconds
	SlowFactor = 0.45, -- slowed mobs move at this share of their speed
	OnHitStun = 0.8, -- seconds of a StunOnHit proc
	OnHitSlow = 2,
	FxColor = Color3.fromRGB(46, 230, 255),
	-- Feel of a hit: knockback impulse (studs/s, crits and abilities x
	-- CritMult), a short stagger of the mob, client hitstop and combo.
	-- a regular hit only flinches the mob (no stop); crits, the 3rd combo
	-- hit and skills push it a little and stagger it (Stagger seconds, not
	-- again within StaggerEvery)
	Knockback = { Normal = 0, CritMult = 7, Stagger = 0.25, StaggerEvery = 1.5, EliteMult = 0.4 },
	HitStop = { Normal = 0.05, Crit = 0.1, Heavy = 0.12 }, -- Heavy: 3rd combo hit, finisher, skills
	Combo = { Window = 2, Text = "КОМБО x%d" },
	-- Finisher: a hit on a (non-boss) enemy below Threshold of its health
	-- is a finishing blow: x Mult damage, extra knockback, "ДОБИВАНИЕ".
	Execute = { Threshold = 0.25, Mult = 2.2, Knockback = 14, Text = "ДОБИВАНИЕ" },
	-- Camera shake (amplitude in studs, seconds) by hit strength.
	Shake = { Heavy = { 0.35, 0.18 }, Execute = { 0.5, 0.22 }, Skill = { 0.45, 0.25 } },
	HurtEvery = 0.6, -- seconds: the "hit taken" reaction plays at most this often
	Texts = {
		Dodge = "УКЛОНЕНИЕ",
		Blocked = "ЩИТ",
		NeedClass = "Сначала выбери класс",
		Cooldown = "Перезарядка",
		NoTarget = "Нет цели рядом",
		Learned = "Изучено: %s",
		Reset = "Навыки сброшены",
	},
}

-- Skill points and reset.
Config.Skills = {
	PointsAtLevel = function(level: number): number
		return math.max(1, level) -- 1 point at level 1, +1 per level
	end,
	ResetCost = function(level: number): number
		return 100 + 15 * level -- Нано-кредиты; the first reset of each class is free
	end,
	Slots = { "Q", "E", "R" }, -- active abilities equipped at once
	-- Node layout in a branch (8 nodes): row / column on the grid and the
	-- node that must be learned first. Position 8 is the capstone (crown).
	Layout = {
		{ Row = 0, Col = 0 },
		{ Row = 1, Col = -1, Needs = 1 },
		{ Row = 1, Col = 1, Needs = 1 },
		{ Row = 2, Col = -1, Needs = 2 },
		{ Row = 2, Col = 1, Needs = 3 },
		{ Row = 3, Col = -1, Needs = 4 },
		{ Row = 3, Col = 1, Needs = 5 },
		{ Row = 4, Col = 0, NeedsAny = { 6, 7 } },
	},
	Levels = { 1, 2, 4, 6, 8, 11, 14, 20 }, -- unlock level by position (22.11: sooner, choices come early)
	Branches = {
		-- Color = the branch's color on the tree (sheet 03)
		{ Id = "A", Name = "Атака", Icon = "sword", Color = Color3.fromRGB(255, 84, 84) },
		{ Id = "D", Name = "Защита", Icon = "shield", Color = Color3.fromRGB(70, 160, 255) },
		{ Id = "C", Name = "Контроль", Icon = "vortex", Color = Color3.fromRGB(176, 104, 255) },
		{ Id = "S", Name = "Выживание", Icon = "plus", Color = Color3.fromRGB(90, 226, 120) },
	},
	-- Stat names of passives (shown on the node card).
	StatNames = {
		DamagePct = "Урон", HealthPct = "Макс. HP", Defense = "Защита", CritChance = "Шанс крита",
		CritDamage = "Крит. урон", AttackSpeed = "Скорость атаки", Regen = "Регенерация, HP/с", Dash = "Рывок, studs",
		Lifesteal = "Вампиризм", Thorns = "Отражение урона", ComboBonus = "Урон 3-го удара", BlockBonus = "Сила блока",
		SlowOnHit = "Шанс замедлить", StunOnHit = "Шанс оглушить", ControlPct = "Длительность контроля",
		AbilityPct = "Урон приёмов", CooldownPct = "Быстрее перезарядка", LowHpDamage = "Урон при HP < 35%",
		CheatDeath = "Спасение от смерти", DashPower = "Урон рывка", ChargeBonus = "Урон заряженного выстрела",
		VolleyBonus = "Целей в залпе", Luck = "Удача",
	},
	-- Stats shown as whole numbers (others are percents).
	FlatStats = { Regen = true, Dash = true, VolleyBonus = true, CheatDeath = true },
	CheatDeathCooldown = 120, -- seconds between two saves of "Феникс"-like capstones
	LowHp = 0.35,
}

-- Ability kinds (AbilityService):
--   Strike  one target in front (Range), Power x hit
--   Shot    one target far away (Range), Power x hit, a plasma beam
--   Spin    everyone within Radius, Power x hit (Hits times)
--   Wave    a cone in front (Range), Power x hit + slow Duration
--   Volley  up to Targets enemies in front (Range), Power x hit each
--   Stun    one target (Range): Power x hit + stun Duration
--   Pull    everyone within Radius flies to you + stun Duration, Power x hit
--   Quake   everyone within Radius: Power x hit + stun Duration
--   Trap    an area under the nearest enemy: Power x hit per second + slow, Duration
--   Barrage an area under the nearest enemy (Radius): Power x hit
--   Turret  a turret for Duration: Power x hit every second to the nearest enemy (Range)
--   Shield  -Value share of incoming damage for Duration (+ Heal share of max HP)
--   Rage    +Value damage for Duration
--   Haste   +Value attack speed for Duration
--   Heal    +Value share of max HP
-- Every number list is per rank (rank 1, 2, 3). Cooldowns in seconds.
local function tree(classId: string, branches)
	local nodes = {}
	for b, list in ipairs(branches) do
		local branch = Config.Skills.Branches[b]
		for position, def in ipairs(list) do
			def.Id = classId .. "_" .. branch.Id .. position
			def.Class = classId
			def.Branch = branch.Id
			def.Position = position
			def.Level = def.Level or Config.Skills.Levels[position]
			def.Kind = if position == 8 then "Capstone" elseif def.Ability then "Active" else "Passive"
			def.Active = def.Ability ~= nil
			table.insert(nodes, def)
		end
	end
	return nodes
end

local function P(name, icon, maxRank, stats, text)
	return { Name = name, Icon = icon, MaxRank = maxRank, Stats = stats, Text = text }
end
local function A(name, icon, maxRank, ability, text)
	ability.Name = name
	return { Name = name, Icon = icon, MaxRank = maxRank, Ability = ability, Text = text }
end

Config.SkillTrees = {
	Blade = tree("Blade", {
		{ -- Атака
			A("Рассекающий удар", "slash", 3, { Kind = "Strike", Power = { 1.8, 2.2, 2.6 }, Cooldown = { 6, 5, 4 }, Range = 11 }, "Мощный удар по врагу перед тобой."),
			P("Острота", "sword", 3, { DamagePct = { 0.04, 0.08, 0.12 } }, "Весь урон выше."),
			A("Круговой удар", "spin", 3, { Kind = "Spin", Power = { 1.2, 1.6, 2.0 }, Cooldown = { 10, 8, 6 }, Radius = 10 }, "Наносит урон всем врагам вокруг тебя."),
			P("Мастер комбо", "combo", 2, { ComboBonus = { 0.25, 0.5 } }, "Третий удар комбо бьёт сильнее."),
			P("Холодный расчёт", "target", 2, { CritChance = { 0.04, 0.08 } }, "Чаще критические удары."),
			A("Ярость клинка", "flame", 3, { Kind = "Rage", Value = { 0.25, 0.35, 0.45 }, Duration = { 6, 6, 7 }, Cooldown = { 20, 18, 16 } }, "На время весь урон выше."),
			P("Казнь", "skull", 2, { CritDamage = { 0.25, 0.5 } }, "Криты бьют больнее."),
			A("Буря клинков", "burst", 1, { Kind = "Spin", Power = { 3.2 }, Hits = 3, Cooldown = { 25 }, Radius = 14 }, "Три круговых удара подряд по всем вокруг."),
		},
		{ -- Защита
			A("Энергощит", "shield", 3, { Kind = "Shield", Value = { 0.4, 0.5, 0.6 }, Duration = { 3, 3.5, 4 }, Cooldown = { 14, 12, 10 } }, "Щит снимает часть урона."),
			P("Броня", "shield", 3, { Defense = { 0.03, 0.06, 0.09 } }, "Защита выше."),
			P("Стойкость", "heart", 3, { HealthPct = { 0.06, 0.12, 0.18 } }, "Больше здоровья."),
			P("Отражение", "wave", 2, { Thorns = { 0.15, 0.3 } }, "Часть полученного урона бьёт обратно."),
			P("Мастер блока", "shield", 2, { BlockBonus = { 0.05, 0.1 } }, "Блок [F] снимает ещё больше урона."),
			A("Бастион", "chevron", 2, { Kind = "Shield", Value = { 0.7, 0.8 }, Heal = { 0.1, 0.15 }, Duration = { 3, 4 }, Cooldown = { 30, 26 } }, "Мощный щит и немного лечения."),
			P("Закалка", "plus", 2, { HealthPct = { 0.1, 0.2 } }, "Ещё больше здоровья."),
			A("Неуязвимость", "crown", 1, { Kind = "Shield", Value = { 1 }, Duration = { 3 }, Cooldown = { 45 } }, "3 секунды без урона."),
		},
		{ -- Контроль
			A("Оглушающий удар", "bolt", 3, { Kind = "Stun", Power = { 1.2, 1.4, 1.6 }, Duration = { 1, 1.5, 2 }, Cooldown = { 10, 9, 8 }, Range = 11 }, "Удар оглушает врага."),
			P("Подсечка", "trap", 3, { SlowOnHit = { 0.1, 0.2, 0.3 } }, "Удары могут замедлить врага."),
			A("Притяжение", "vortex", 2, { Kind = "Pull", Power = { 0.6, 0.8 }, Duration = { 0.6, 1 }, Cooldown = { 15, 12 }, Radius = 14 }, "Стягивает врагов к тебе."),
			P("Шоковый клинок", "bolt", 2, { StunOnHit = { 0.05, 0.1 } }, "Удары могут оглушить врага."),
			A("Ударная волна", "wave", 2, { Kind = "Wave", Power = { 1.5, 2.0 }, Duration = { 2, 3 }, Cooldown = { 12, 10 }, Range = 16 }, "Волна перед тобой бьёт и замедляет."),
			P("Цепь контроля", "chevron", 2, { ControlPct = { 0.25, 0.5 } }, "Оглушение и замедление дольше."),
			A("Разлом", "trap", 2, { Kind = "Trap", Power = { 0.4, 0.6 }, Duration = { 4, 5 }, Cooldown = { 18, 15 }, Radius = 9 }, "Разлом под врагом жжёт и замедляет."),
			A("Землетрясение", "crown", 1, { Kind = "Quake", Power = { 2.5 }, Duration = { 2.5 }, Cooldown = { 35 }, Radius = 16 }, "Удар по земле оглушает всех вокруг."),
		},
		{ -- Выживание
			P("Регенерация", "regen", 3, { Regen = { 3, 6, 9 } }, "Здоровье восстанавливается быстрее."),
			P("Вампиризм", "heart", 3, { Lifesteal = { 0.02, 0.04, 0.06 } }, "Удары лечат тебя."),
			A("Второе дыхание", "plus", 2, { Kind = "Heal", Value = { 0.2, 0.3 }, Cooldown = { 30, 25 } }, "Мгновенно лечит."),
			P("Быстрые ноги", "dash", 2, { Dash = { 4, 8 } }, "Рывок дальше."),
			P("Живучесть", "heart", 2, { HealthPct = { 0.08, 0.16 } }, "Больше здоровья."),
			P("Адреналин", "flame", 2, { LowHpDamage = { 0.2, 0.4 } }, "Урон выше, когда здоровья мало."),
			P("Темп", "chevron", 2, { AttackSpeed = { 0.06, 0.12 } }, "Атакуешь быстрее."),
			P("Феникс", "crown", 1, { CheatDeath = { 1 } }, "Смертельный удар оставляет 50% HP (раз в 2 минуты)."),
		},
	}),
	Pulse = tree("Pulse", {
		{ -- Атака
			A("Удар импульса", "spear", 3, { Kind = "Strike", Power = { 1.7, 2.1, 2.5 }, Cooldown = { 6, 5, 4 }, Range = 13 }, "Мощный выпад копьём."),
			P("Резонанс", "sword", 3, { DamagePct = { 0.04, 0.08, 0.12 } }, "Весь урон выше."),
			A("Энерговихрь", "spin", 3, { Kind = "Spin", Power = { 1.3, 1.7, 2.1 }, Cooldown = { 10, 8, 6 }, Radius = 12 }, "Вихрь бьёт всех вокруг."),
			P("Перегрузка", "flame", 2, { CritDamage = { 0.25, 0.5 } }, "Криты бьют больнее."),
			P("Пробой", "bolt", 2, { AbilityPct = { 0.1, 0.2 } }, "Приёмы бьют сильнее."),
			A("Энергокопьё", "arrow", 3, { Kind = "Wave", Power = { 1.8, 2.2, 2.6 }, Duration = { 0.5, 0.5, 0.5 }, Cooldown = { 12, 10, 9 }, Range = 20 }, "Луч энергии пронзает врагов в линию."),
			P("Накал", "target", 2, { CritChance = { 0.04, 0.08 } }, "Чаще критические удары."),
			A("Сверхновая", "burst", 1, { Kind = "Spin", Power = { 4 }, Cooldown = { 28 }, Radius = 18 }, "Огромный взрыв энергии вокруг."),
		},
		{ -- Защита
			A("Кинетический щит", "shield", 3, { Kind = "Shield", Value = { 0.35, 0.45, 0.55 }, Duration = { 3, 3.5, 4 }, Cooldown = { 14, 12, 10 } }, "Щит снимает часть урона."),
			P("Плотность", "shield", 3, { Defense = { 0.03, 0.06, 0.09 } }, "Защита выше."),
			P("Энергоядро", "heart", 3, { HealthPct = { 0.05, 0.1, 0.15 } }, "Больше здоровья."),
			P("Отдача", "wave", 2, { Thorns = { 0.15, 0.3 } }, "Часть полученного урона бьёт обратно."),
			P("Поглощение", "regen", 2, { Lifesteal = { 0.02, 0.04 } }, "Удары лечат тебя."),
			A("Отражающее поле", "chevron", 2, { Kind = "Shield", Value = { 0.6, 0.75 }, Heal = { 0.1, 0.15 }, Duration = { 3, 4 }, Cooldown = { 28, 24 } }, "Мощный щит и немного лечения."),
			P("Стабилизатор", "plus", 2, { HealthPct = { 0.1, 0.2 } }, "Ещё больше здоровья."),
			A("Абсолютное поле", "crown", 1, { Kind = "Shield", Value = { 1 }, Duration = { 3 }, Cooldown = { 45 } }, "3 секунды без урона."),
		},
		{ -- Контроль
			A("Электрошок", "bolt", 3, { Kind = "Stun", Power = { 1.2, 1.4, 1.6 }, Duration = { 1, 1.5, 2 }, Cooldown = { 10, 9, 8 }, Range = 13 }, "Разряд оглушает врага."),
			P("Вязкое поле", "trap", 3, { SlowOnHit = { 0.1, 0.2, 0.3 } }, "Удары могут замедлить врага."),
			A("Гравиколодец", "vortex", 2, { Kind = "Pull", Power = { 0.7, 0.9 }, Duration = { 0.8, 1.2 }, Cooldown = { 15, 12 }, Radius = 16 }, "Стягивает врагов в одну точку."),
			P("Разряд", "bolt", 2, { StunOnHit = { 0.05, 0.1 } }, "Удары могут оглушить врага."),
			A("Импульсная волна", "wave", 2, { Kind = "Wave", Power = { 1.4, 1.9 }, Duration = { 2, 3 }, Cooldown = { 12, 10 }, Range = 18 }, "Волна бьёт и замедляет врагов перед тобой."),
			P("Длительность", "chevron", 2, { ControlPct = { 0.25, 0.5 } }, "Оглушение и замедление дольше."),
			A("Энергосеть", "trap", 2, { Kind = "Trap", Power = { 0.4, 0.6 }, Duration = { 4, 5 }, Cooldown = { 18, 15 }, Radius = 10 }, "Сеть под врагом жжёт и замедляет."),
			A("Коллапс", "crown", 1, { Kind = "Quake", Power = { 2.6 }, Duration = { 2.5 }, Cooldown = { 35 }, Radius = 18 }, "Гравитационный удар оглушает всех вокруг."),
		},
		{ -- Выживание
			P("Подзарядка", "regen", 3, { Regen = { 3, 6, 9 } }, "Здоровье восстанавливается быстрее."),
			P("Вектор", "dash", 3, { Dash = { 3, 6, 9 } }, "Рывок дальше."),
			A("Восстановление", "plus", 2, { Kind = "Heal", Value = { 0.2, 0.3 }, Cooldown = { 30, 25 } }, "Мгновенно лечит."),
			P("Таран", "arrow", 2, { DashPower = { 0.5, 1 } }, "Рывок бьёт сильнее."),
			P("Живучесть", "heart", 2, { HealthPct = { 0.08, 0.16 } }, "Больше здоровья."),
			P("Манёвр", "chevron", 2, { AttackSpeed = { 0.06, 0.12 } }, "Атакуешь быстрее."),
			P("Ускоритель", "reset", 2, { CooldownPct = { 0.08, 0.16 } }, "Приёмы перезаряжаются быстрее."),
			P("Бессмертие", "crown", 1, { CheatDeath = { 1 } }, "Смертельный удар оставляет 50% HP (раз в 2 минуты)."),
		},
	}),
	Gunner = tree("Gunner", {
		{ -- Атака
			A("Прицельный выстрел", "target", 3, { Kind = "Shot", Power = { 2.0, 2.5, 3.0 }, Cooldown = { 6, 5, 4 }, Range = 80 }, "Мощный выстрел по одной цели."),
			P("Калибровка", "sword", 3, { DamagePct = { 0.04, 0.08, 0.12 } }, "Весь урон выше."),
			A("Залп", "volley", 3, { Kind = "Volley", Power = { 1.2, 1.5, 1.8 }, Targets = 5, Cooldown = { 10, 9, 8 }, Range = 60 }, "Бьёт по пяти целям сразу."),
			P("Бронебойность", "skull", 2, { CritDamage = { 0.25, 0.5 } }, "Криты бьют больнее."),
			P("Заряд", "charge", 2, { ChargeBonus = { 0.5, 1 } }, "Заряженный выстрел сильнее."),
			A("Шквал", "flame", 3, { Kind = "Haste", Value = { 0.3, 0.45, 0.6 }, Duration = { 5, 6, 6 }, Cooldown = { 20, 18, 16 } }, "На время стреляешь намного быстрее."),
			P("Снайпер", "eye", 2, { CritChance = { 0.05, 0.1 } }, "Чаще критические выстрелы."),
			A("Орбитальный удар", "burst", 1, { Kind = "Barrage", Power = { 4 }, Cooldown = { 28 }, Radius = 12, Range = 70 }, "Удар с орбиты по области у врага."),
		},
		{ -- Защита
			A("Энергобарьер", "shield", 3, { Kind = "Shield", Value = { 0.35, 0.45, 0.55 }, Duration = { 3, 3.5, 4 }, Cooldown = { 14, 12, 10 } }, "Барьер снимает часть урона."),
			P("Покрытие", "shield", 3, { Defense = { 0.03, 0.06, 0.09 } }, "Защита выше."),
			P("Запас прочности", "heart", 3, { HealthPct = { 0.05, 0.1, 0.15 } }, "Больше здоровья."),
			P("Отражатель", "wave", 2, { Thorns = { 0.15, 0.3 } }, "Часть полученного урона бьёт обратно."),
			P("Отступление", "dash", 2, { Dash = { 4, 8 } }, "Рывок дальше."),
			A("Укрытие", "chevron", 2, { Kind = "Shield", Value = { 0.6, 0.75 }, Heal = { 0.1, 0.15 }, Duration = { 3, 4 }, Cooldown = { 28, 24 } }, "Мощный барьер и немного лечения."),
			P("Закалка", "plus", 2, { HealthPct = { 0.1, 0.2 } }, "Ещё больше здоровья."),
			A("Купол", "crown", 1, { Kind = "Shield", Value = { 1 }, Duration = { 3 }, Cooldown = { 45 } }, "3 секунды без урона."),
		},
		{ -- Контроль
			A("Шоковая пуля", "bolt", 3, { Kind = "Stun", Power = { 1.2, 1.4, 1.6 }, Duration = { 1, 1.5, 2 }, Cooldown = { 10, 9, 8 }, Range = 70 }, "Выстрел оглушает врага."),
			P("Криопатрон", "trap", 3, { SlowOnHit = { 0.1, 0.2, 0.3 } }, "Выстрелы могут замедлить врага."),
			A("Ловушка", "trap", 2, { Kind = "Trap", Power = { 0.5, 0.7 }, Duration = { 5, 6 }, Cooldown = { 16, 13 }, Radius = 9 }, "Ловушка под врагом жжёт и замедляет."),
			P("Оглушение", "bolt", 2, { StunOnHit = { 0.05, 0.1 } }, "Выстрелы могут оглушить врага."),
			A("Импульсная граната", "burst", 2, { Kind = "Barrage", Power = { 1.6, 2.1 }, Cooldown = { 12, 10 }, Radius = 9, Range = 60 }, "Граната бьёт по области у врага."),
			P("Контроль", "chevron", 2, { ControlPct = { 0.25, 0.5 } }, "Оглушение и замедление дольше."),
			A("Грависеть", "vortex", 2, { Kind = "Pull", Power = { 0.5, 0.7 }, Duration = { 0.8, 1.2 }, Cooldown = { 16, 13 }, Radius = 16 }, "Стягивает врагов к тебе."),
			A("ЭМИ-взрыв", "crown", 1, { Kind = "Quake", Power = { 2.4 }, Duration = { 2.5 }, Cooldown = { 35 }, Radius = 18 }, "ЭМИ оглушает всех вокруг."),
		},
		{ -- Выживание (инженер)
			A("Аптечка", "plus", 3, { Kind = "Heal", Value = { 0.15, 0.22, 0.3 }, Cooldown = { 30, 27, 24 } }, "Мгновенно лечит."),
			P("Регенерация", "regen", 3, { Regen = { 3, 6, 9 } }, "Здоровье восстанавливается быстрее."),
			A("Турель", "turret", 3, { Kind = "Turret", Power = { 0.5, 0.7, 0.9 }, Duration = { 8, 10, 12 }, Cooldown = { 20, 18, 16 }, Range = 40 }, "Ставит турель, которая стреляет сама."),
			P("Охотник", "heart", 2, { Lifesteal = { 0.02, 0.04 } }, "Выстрелы лечат тебя."),
			P("Инженерия", "drone", 2, { AbilityPct = { 0.1, 0.2 } }, "Приёмы и турели бьют сильнее."),
			P("Перезарядка", "reset", 2, { CooldownPct = { 0.08, 0.16 } }, "Приёмы перезаряжаются быстрее."),
			P("Широкий залп", "volley", 2, { VolleyBonus = { 1, 2 } }, "Залп каждого 3-го выстрела бьёт больше целей."),
			A("Боевой дрон", "crown", 1, { Kind = "Turret", Power = { 1.4 }, Duration = { 15 }, Cooldown = { 30 }, Range = 50, Drone = true }, "Дрон летает рядом и стреляет."),
		},
	}),
}
-- Store abilities (Config.Products Kind "Ability"): any class, rank 1,
-- owned in data.Exclusives.Abilities, put on Q / E / R like a tree active.
Config.ExclusiveAbilities = {
	{ Id = "X_Meteor", Name = "Метеор", Icon = "burst", Ability = { Kind = "Barrage", Power = { 4.5 }, Radius = 14, Cooldown = { 28 } }, Text = "С неба падает метеор: огромный урон по площади." },
	{ Id = "X_Chain", Name = "Цепная молния", Icon = "bolt", Ability = { Kind = "Volley", Power = { 2.4 }, Targets = 6, Range = 40, Cooldown = { 16 } }, Text = "Молния бьёт до 6 врагов сразу." },
	{ Id = "X_Phoenix", Name = "Нано-феникс", Icon = "heart", Ability = { Kind = "Shield", Value = { 0.6 }, Heal = { 0.4 }, Duration = { 5 }, Cooldown = { 40 } }, Text = "Лечит 40% здоровья и снимает 60% урона на 5 с." },
	{ Id = "X_Titan", Name = "Гнев титана", Icon = "flame", Ability = { Kind = "Rage", Value = { 0.6 }, Duration = { 10 }, Cooldown = { 45 } }, Text = "+60% ко всему урону на 10 секунд." },
}

Config.SkillById = {}
for _, nodes in pairs(Config.SkillTrees) do
	for _, node in ipairs(nodes) do
		Config.SkillById[node.Id] = node
	end
end
for _, node in ipairs(Config.ExclusiveAbilities) do
	node.Ability.Name = node.Name
	node.Class = "Any"
	node.MaxRank = 1
	node.Level = 1
	node.Kind = "Active"
	node.Active = true
	node.Exclusive = true
	Config.SkillById[node.Id] = node
end

-- The value of a per-rank list at `rank` (lists shorter than the rank
-- repeat their last value).
function Config.RankValue(list, rank: number)
	if type(list) ~= "table" then
		return list
	end
	return list[math.clamp(rank, 1, #list)]
end

-- Map bounds: nobody can leave the playable area. Invisible walls rise
-- HubWallExtra studs above the castle walls; every dungeon room and
-- corridor is a closed invisible box (walls overlap by Overlap studs).
-- A character below FallY (relative to the ground) is teleported back
-- without dying; FallenPartsDestroyHeight sits far below that.
Config.Bounds = {
	FallY = -25,
	DestroyY = -500,
	HubWallExtra = 60,
	DungeonCeiling = 34, -- studs above the room floor
	Overlap = 1,
	CheckInterval = 0.5,
	Text = "Ты вернулся на карту",
}

function Config.IsBossRoom(room: number): boolean
	return room % Config.Dungeon.BossEvery == 0
end

-- Damage per click a player "should" have for a room (barrier hint).
-- Damage per hit a player "should" have for a room. Three parts:
--   rooms 1..RampTo-1: smooth ramp (log scale) from RecommendedRoom1,
--   rooms RampTo..LateFrom: RecommendedBase x RecommendedGrowth^(room - 1),
--   rooms after LateFrom: x LateGrowth per room (the long-term goal).
function Config.RecommendedDamage(room: number): number
	local d = Config.Dungeon
	local value
	if room > d.LateFrom then
		value = d.RecommendedBase * d.RecommendedGrowth ^ (d.LateFrom - 1) * d.LateGrowth ^ (room - d.LateFrom)
	elseif room >= d.RampTo then
		value = d.RecommendedBase * d.RecommendedGrowth ^ (room - 1)
	else
		local target = d.RecommendedBase * d.RecommendedGrowth ^ (d.RampTo - 1)
		local a = (room - 1) / (d.RampTo - 1)
		value = math.exp(math.log(d.RecommendedRoom1) * (1 - a) + math.log(target) * a)
	end
	return math.max(1, math.floor(value))
end

-- 23.11: enemies scale with the LEVEL of their location (Gates.Locations
-- .Level + LevelPerSection per section, + BossLevels for the boss), so
-- the 160-level curve and the content always match:
--   ExpectedDamage(L) = what a player of level L hits with an Uncommon
--   weapon of their level, a little enhance and some Сила;
--   ExpectedHealth(L) = their max HP with armor of their level.
function Config.ExpectedDamage(level: number): number
	local function at(l)
		local w = Config.Items.Weapon
		local weapon = w.Base * w.Growth ^ l * (Config.Items.RarityMult.Uncommon or 1)
		local enhance = 1 + Config.Forge.PerLevel * math.min(10, l / 12)
		local str = 1 + 0.01 * Config.Attributes.PointsPerLevel * (l - 1) * 0.4
		return weapon * enhance * str * Config.LevelMult(l)
	end
	return at(math.max(1, level))
end

function Config.ExpectedHealth(level: number): number
	local a = Config.Items.Armor
	local armor = (a.HealthBase + a.HealthPerLevel * level) * 3.5
	return Config.Player.Health + Config.Stats.HealthPerLevel * (level - 1) + armor
end

function Config.ExpectedDefense(level: number): number
	local a = Config.Items.Armor
	return math.min(0.6, Config.Stats.DefensePerLevel * (level - 1) + 3 * (a.DefenseBase + a.DefensePerLevel * level))
end

Config.Difficulty = {
	LevelPerSection = 2,
	BossLevels = 4, -- the boss is this many levels above the location
	HitsToKill = 6, -- a regular enemy at the right level
	BossHits = 70,
	-- a floor: the enemy takes at least this many normal hits of the
	-- strongest party member, even when the player outlevels the location
	MinHits = { Default = 4, Swarm = 3, Bomber = 2, Elite = 10, Boss = 45 },
	HitShare = 0.04, -- one hit of a regular enemy = this share of the player's HP (after defense)
	BossHitMult = 1.6,
}

function Config.MobHealthAt(level: number, isBoss: boolean): number
	local d = Config.Difficulty
	return Config.ExpectedDamage(level) * (if isBoss then d.BossHits else d.HitsToKill)
end

function Config.MobDamageAt(level: number, isBoss: boolean): number
	local d = Config.Difficulty
	local hit = Config.ExpectedHealth(level) * d.HitShare / (1 - Config.ExpectedDefense(level))
	return math.max(1, math.floor(hit * (if isBoss then d.BossHitMult else 1)))
end

function Config.MobHealth(room: number, isBoss: boolean): number
	local d = Config.Dungeon
	return Config.RecommendedDamage(room) * (if isBoss then d.BossClicksToKill else d.ClicksToKill)
end

function Config.MobDamage(room: number, isBoss: boolean): number
	local m = Config.Dungeon.Mob
	local damage = m.DamageBase * m.DamageGrowth ^ (room - 1)
	if isBoss then
		damage *= m.BossDamageMultiplier
	end
	return math.floor(damage)
end

-- Weapon BASES: the name, look and class of weapon items (Shared.Items
-- makes instances of them; a drop picks a base of its class and biome).
-- Damage here is only the old catalog value, used to convert gear from
-- saves before schema 6. Class = Blade (Клинок: swords) / Pulse (Импульс:
-- spears) / Gunner (Стрелок: blasters): picks the owner model
-- (Config.Assets.WeaponModels). Shape = procedural fallback model
-- (Shared.WeaponBuilder). Robux = store exclusive, Legacy = from an old
-- version (both never drop). Ids are stored in saves: never rename.
Config.Weapons = {
	{ Id = "Stick", Name = "Обрезок трубы", Rarity = "Common", Damage = 1, Class = "Blade", Shape = "Stick", Color = Color3.fromRGB(150, 110, 70) },
	-- 1. Катакомбы
	{ Id = "BoneSword", Name = "Нано-клинок", Rarity = "Common", Damage = 2, Class = "Blade", Biome = 1, Shape = "BoneSword", Color = Color3.fromRGB(235, 230, 215) },
	{ Id = "SlimeDagger", Name = "Ионное копьё", Rarity = "Uncommon", Damage = 3, Class = "Pulse", Biome = 1, Shape = "SlimeDagger", Color = Color3.fromRGB(110, 235, 120) },
	{ Id = "RustCleaver", Name = "Плазменный бластер", Rarity = "Rare", Damage = 5, Class = "Gunner", Biome = 1, Shape = "Cleaver", Color = Color3.fromRGB(165, 95, 60) },
	{ Id = "SkullMace", Name = "Клинок-резак", Rarity = "Epic", Damage = 8, Class = "Blade", Biome = 1, Shape = "SkullMace", Color = Color3.fromRGB(190, 120, 255) },
	-- 2. Ледяной грот
	{ Id = "IceBlade", Name = "Крио-клинок", Rarity = "Uncommon", Damage = 12, Class = "Blade", Biome = 2, Shape = "IceBlade", Color = Color3.fromRGB(170, 225, 255) },
	{ Id = "YetiClub", Name = "Крио-копьё", Rarity = "Rare", Damage = 18, Class = "Pulse", Biome = 2, Shape = "YetiClub", Color = Color3.fromRGB(240, 245, 250) },
	{ Id = "FrostSpear", Name = "Крио-бластер", Rarity = "Epic", Damage = 28, Class = "Gunner", Biome = 2, Shape = "FrostSpear", Color = Color3.fromRGB(90, 190, 255) },
	{ Id = "EternalBlade", Name = "Клинок абсолютного нуля", Rarity = "Legendary", Damage = 43, Class = "Blade", Biome = 2, Shape = "EternalBlade", Color = Color3.fromRGB(140, 240, 255) },
	-- 3. Лавовая кузня
	{ Id = "ObsidianAxe", Name = "Термо-клинок", Rarity = "Rare", Damage = 66, Class = "Blade", Biome = 3, Shape = "ObsidianAxe", Color = Color3.fromRGB(60, 45, 80) },
	{ Id = "EmberSword", Name = "Плазменное копьё", Rarity = "Epic", Damage = 100, Class = "Pulse", Biome = 3, Shape = "EmberSword", Color = Color3.fromRGB(255, 130, 40) },
	{ Id = "MagmaHammer", Name = "Магма-пушка", Rarity = "Epic", Damage = 160, Class = "Gunner", Biome = 3, Shape = "MagmaHammer", Color = Color3.fromRGB(255, 110, 30) },
	{ Id = "PhoenixBlade", Name = "Клинок ядра", Rarity = "Legendary", Damage = 250, Class = "Blade", Biome = 3, Shape = "PhoenixBlade", Color = Color3.fromRGB(255, 170, 50) },
	-- 4. Бездна ауры
	{ Id = "ShadowKatana", Name = "Клинок Нексуса", Rarity = "Epic", Damage = 380, Class = "Blade", Biome = 4, Shape = "ShadowKatana", Color = Color3.fromRGB(120, 90, 170) },
	{ Id = "DuskScythe", Name = "Копьё сингулярности", Rarity = "Legendary", Damage = 600, Class = "Pulse", Biome = 4, Shape = "DuskScythe", Color = Color3.fromRGB(170, 80, 255) },
	{ Id = "AbyssBlade", Name = "Аннигилятор", Rarity = "Legendary", Damage = 920, Class = "Gunner", Biome = 4, Shape = "AbyssBlade", Color = Color3.fromRGB(255, 61, 184) },
	{ Id = "AuraReaver", Name = "Разрушитель Нексуса", Rarity = "Mythic", Damage = 1450, Class = "Blade", Biome = 4, Shape = "AuraReaver", Color = Color3.fromRGB(255, 230, 120) },
	-- Robux exclusives (Config.Products): a bit stronger than the tier they
	-- become available at, weaker than the next biome's top weapon.
	{ Id = "PatronBlade", Name = "Клинок Покровителя", Rarity = "Epic", Damage = 10, Class = "Blade", Robux = true, Shape = "StormBlade", Color = Color3.fromRGB(90, 200, 255) },
	{ Id = "CometSword", Name = "Кометное копьё", Rarity = "Legendary", Damage = 55, Class = "Pulse", Robux = true, Shape = "StarAuraSword", Color = Color3.fromRGB(255, 150, 90) },
	{ Id = "CrownBlade", Name = "Коронный излучатель", Rarity = "Mythic", Damage = 300, Class = "Gunner", Robux = true, Shape = "AuraKatana", Color = Color3.fromRGB(255, 215, 80) },
	-- Legacy (from old versions of the game): still owned and usable,
	-- not craftable. Damage kept low so old saves don't one-shot the dungeon.
	{ Id = "WoodSword", Name = "Деревянный меч", Rarity = "Common", Damage = 2, Class = "Blade", Legacy = true, Shape = "WoodSword", Color = Color3.fromRGB(200, 150, 90) },
	{ Id = "IronSword", Name = "Железный меч", Rarity = "Rare", Damage = 4, Class = "Blade", Legacy = true, Shape = "IronSword", Color = Color3.fromRGB(190, 200, 215) },
	{ Id = "AuraKatana", Name = "Катана Ауры", Rarity = "Epic", Damage = 8, Class = "Blade", Legacy = true, Shape = "AuraKatana", Color = Color3.fromRGB(190, 110, 255) },
	{ Id = "StormBlade", Name = "Клинок Бури", Rarity = "Legendary", Damage = 15, Class = "Blade", Legacy = true, Shape = "StormBlade", Color = Color3.fromRGB(90, 200, 255) },
	{ Id = "EclipseScythe", Name = "Коса Затмения", Rarity = "Legendary", Damage = 30, Class = "Blade", Legacy = true, Shape = "EclipseScythe", Color = Color3.fromRGB(255, 120, 60) },
	{ Id = "StarAuraSword", Name = "Меч Звёздной Ауры", Rarity = "Mythic", Damage = 50, Class = "Blade", Legacy = true, Shape = "StarAuraSword", Color = Color3.fromRGB(255, 230, 120) },
}

-- Armor: one set per biome, three pieces each (Helmet / Chest / Legs).
-- Health adds to the base Config.Player.Health, Defense is the share of
-- incoming damage removed. Wearing all 3 pieces of a set gives its
-- Bonus (damage multiplier). Style = look built by Shared.ArmorBuilder.
Config.ArmorSlots = { "Helmet", "Chest", "Legs" }
Config.ArmorSlotNames = { Helmet = "Шлем", Chest = "Нагрудник", Legs = "Поножи" }
-- 23.11: five sets. Drop sets follow the item level (Biome 1..5 =
-- levels 1-32, 33-64, 65-96, 97-128, 129-160); wearing 2 pieces of one
-- set gives Set2, all 3 (the full set) also Set3 (StatService).
Config.ArmorSets = {
	Bone = { Name = "Сет монтажника", Biome = 1, Rarity = "Uncommon", Health = 20, Defense = 0.03, Bonus = 0.10, ItemLevel = 20,
		Set2 = { HealthPct = 0.08 }, Set3 = { DamagePct = 0.12, Regen = 3 },
		Style = { Kind = "Assembly", Main = Color3.fromRGB(70, 74, 84), Trim = Color3.fromRGB(255, 176, 50), Glow = Color3.fromRGB(255, 190, 70), Visor = Color3.fromRGB(30, 34, 40), Material = Enum.Material.Metal } },
	Ice = { Name = "Крио-сет", Biome = 2, Rarity = "Rare", Health = 45, Defense = 0.05, Bonus = 0.20, ItemLevel = 45,
		Set2 = { Defense = 0.05 }, Set3 = { DamagePct = 0.2, SlowOnHit = 1.2 },
		Style = { Kind = "Cryo", Main = Color3.fromRGB(226, 234, 244), Trim = Color3.fromRGB(120, 150, 180), Glow = Color3.fromRGB(46, 230, 255), Visor = Color3.fromRGB(140, 220, 255), Material = Enum.Material.SmoothPlastic } },
	Lava = { Name = "Термо-сет", Biome = 3, Rarity = "Epic", Health = 90, Defense = 0.07, Bonus = 0.35, ItemLevel = 70,
		Set2 = { CritChance = 0.05 }, Set3 = { DamagePct = 0.25, CritDamage = 0.4 },
		Style = { Kind = "Thermo", Main = Color3.fromRGB(46, 42, 44), Trim = Color3.fromRGB(110, 70, 50), Glow = Color3.fromRGB(255, 120, 30), Visor = Color3.fromRGB(255, 140, 40), Material = Enum.Material.DiamondPlate } },
	Abyss = { Name = "Сет Нексуса", Biome = 4, Rarity = "Legendary", Health = 160, Defense = 0.09, Bonus = 0.50, ItemLevel = 95,
		Set2 = { AttackSpeed = 0.1 }, Set3 = { DamagePct = 0.3, Lifesteal = 0.04 },
		Style = { Kind = "Nexus", Main = Color3.fromRGB(34, 26, 52), Trim = Color3.fromRGB(110, 70, 190), Glow = Color3.fromRGB(255, 61, 184), Visor = Color3.fromRGB(255, 61, 184), Material = Enum.Material.Metal } },
	Orbit = { Name = "Орбитальный сет", Biome = 5, Rarity = "Legendary", Health = 220, Defense = 0.1, Bonus = 0.6, ItemLevel = 145,
		Set2 = { HealthPct = 0.12, Luck = 0.15 }, Set3 = { DamagePct = 0.4, CritChance = 0.06, DropChance = 0.03 },
		Style = { Kind = "Orbit", Main = Color3.fromRGB(230, 226, 236), Trim = Color3.fromRGB(226, 182, 92), Glow = Color3.fromRGB(255, 201, 60), Visor = Color3.fromRGB(255, 201, 60), Material = Enum.Material.Metal } },
	-- Robux exclusive (Config.Products "ArmorRoyal")
	Royal = { Name = "Королевский сет", Rarity = "Legendary", Health = 70, Defense = 0.06, Bonus = 0.28, ItemLevel = 60, Robux = true,
		Set2 = { Luck = 0.15 }, Set3 = { DamagePct = 0.2, XpPct = 0.15 },
		Style = { Kind = "Royal", Main = Color3.fromRGB(240, 240, 248), Trim = Color3.fromRGB(255, 201, 60), Glow = Color3.fromRGB(46, 230, 255), Visor = Color3.fromRGB(46, 230, 255), Material = Enum.Material.Metal } },
}
-- names of the set bonus stats (inventory)
Config.SetStatNames = {
	DamagePct = "урона", HealthPct = "HP", Defense = "защиты", CritChance = "шанса крита", CritDamage = "крит. урона",
	AttackSpeed = "скорости атаки", Lifesteal = "вампиризма", Luck = "удачи", DropChance = "шанса добычи",
	Regen = "HP/с регенерации", SlowOnHit = "с замедления от удара", XpPct = "опыта",
}
Config.ArmorSetOrder = { "Bone", "Ice", "Lava", "Abyss", "Orbit", "Royal" }
Config.Armor = {}
do
	local adjective = { Bone = { "Монтажный", "Монтажные" }, Ice = { "Крио-", "Крио-" }, Lava = { "Термо-", "Термо-" }, Orbit = { "Орбитальный", "Орбитальные" }, Royal = { "Королевский", "Королевские" } }
	local noun = { Helmet = "шлем", Chest = "нагрудник", Legs = "поножи" }
	local nounCapital = { Helmet = "Шлем", Chest = "Нагрудник", Legs = "Поножи" }
	for _, setId in ipairs(Config.ArmorSetOrder) do
		local set = Config.ArmorSets[setId]
		set.Id = setId
		for _, slot in ipairs(Config.ArmorSlots) do
			local adj = adjective[setId] and adjective[setId][if slot == "Legs" then 2 else 1]
			local name = if setId == "Abyss" then nounCapital[slot] .. " Нексуса"
				elseif adj and string.sub(adj, -1) == "-" then adj .. noun[slot]
				else adj .. " " .. noun[slot]
			table.insert(Config.Armor, {
				Id = setId .. slot, -- "BoneHelmet", "IceChest", ... (stored in saves)
				Name = name,
				Slot = slot,
				Set = setId,
				Biome = set.Biome,
				Rarity = set.Rarity,
				Health = if slot == "Chest" then math.floor(set.Health * 1.5) else set.Health,
				Defense = set.Defense,
				ItemLevel = set.ItemLevel,
				Color = set.Style.Main,
			})
		end
	end
end

-- Кузница (Фабрикатор). Everything is paid with монеты (credits) and
-- Нано-ядра (cores, from salvaged items).
--   Enhance +1..+Max: each level adds PerLevel to the item's main stats.
--     credits = Enhance.Credits x (1 + L / 10) x Enhance.Growth^(target - 1)
--     cores   = ceil(target x Enhance.CoresPerLevel x rarity index / 2)
--     From +ChanceFrom the attempt can fail (Chance list); the item never
--     breaks or loses levels, and every failure adds Pity to the next
--     attempt on that item ("защита от невезения").
--   Ascend: rarity one step up for credits + cores + one more item of the
--     same base (it is consumed). Missing bonus props are rolled.
--   Salvage: item -> cores (Salvage.Cores by rarity x (1 + L / 50)) plus
--     Salvage.EnhanceRefund of the cores spent on its enhance levels.
--   Reforge: reroll ONE bonus prop for credits.
Config.Forge = {
	AnimationSeconds = 1.6,
	Strikes = 3,
	MaxEnhance = 15,
	PerLevel = 0.06,
	GlowFrom = 10, -- +10 and above: the item glows
	Enhance = { Credits = 12, Growth = 1.32, CoresPerLevel = 1 },
	ChanceFrom = 10, -- attempts to +10 and above can fail:
	Chance = { 0.8, 0.7, 0.6, 0.5, 0.4, 0.3 }, -- +10, +11, ... +15
	Pity = 0.1,
	Ascend = {
		Credits = { Uncommon = 150, Rare = 500, Epic = 1800, Legendary = 6000, Mythic = 20000, Secret = 60000 }, -- by the NEW rarity
		Cores = { Uncommon = 5, Rare = 12, Epic = 30, Legendary = 70, Mythic = 160, Secret = 350 },
	},
	Salvage = {
		Cores = { Common = 1, Uncommon = 2, Rare = 4, Epic = 9, Legendary = 20, Mythic = 45, Secret = 100 },
		EnhanceRefund = 0.5,
	},
	Reforge = { Credits = 60 }, -- x rarity index x (1 + L / 20)
	Texts = {
		Title = "КУЗНИЦА",
		Tabs = { Enhance = "Заточка", Ascend = "Возвышение", Reforge = "Перековка", Salvage = "Разбор" },
		Pick = "Выбери предмет слева",
		Enhance = "Заточить",
		Ascend = "Возвысить",
		Reforge = "Перековать",
		Salvage = "Разобрать",
		Max = "Максимальная заточка",
		MaxRarity = "Выше редкости нет",
		NoCredits = "Не хватает нано-кредитов",
		NoCores = "Не хватает нано-ядер",
		NoTwin = "Нужен ещё один такой же предмет (%s)",
		NoProps = "У предмета нет бонусных свойств (они есть у Эпических и выше)",
		Success = "Заточка удалась: %s",
		Fail = "Неудача. Предмет цел, шанс следующей попытки выше.",
		Ascended = "Возвышение: %s теперь %s!",
		Reforged = "Новое свойство: %s",
		Chance = "Шанс успеха %d%%",
		PityNote = "защита от невезения +%d%%",
		Cost = "%s кр.  •  %s ядер",
		Twin = "Расходуется: %s",
		Gain = "Получишь: %s нано-ядер",
	},
}

-- ARTIFACTS: 3 slots, passive bonuses and special effects. They drop
-- from boss chests (Config.Loot.ArtifactChance) and come from rewards;
-- a duplicate becomes a spare copy, copies upgrade the artifact
-- (level N -> N + 1 costs N copies), at MaxLevel a duplicate turns into
-- DuplicateCores Нано-ядра. Value at a level = Min .. Max (linear).
-- Stats = passive bonuses (same names as StatService bonuses);
-- Effect = special behaviour (ArtifactService):
--   Lightning  every Every-th hit: a bolt for Value x the hit to the
--              target and Targets enemies near it
--   Chain      a crit jumps to Targets enemies nearby for Value x the hit
--   Explode    a kill explodes: Value x damage in Radius
--   Shield     HP below Below: damage taken x (1 - Value) for Seconds,
--              once per Cooldown
--   KillHeal   a kill heals Value x max HP
-- MaxRank: the best artifact rarity a gate rank can drop.
Config.Artifacts = {
	Slots = 3,
	MaxLevel = 5,
	DuplicateCores = { Uncommon = 5, Rare = 12, Epic = 30, Legendary = 80 },
	Weights = { Uncommon = 50, Rare = 30, Epic = 15, Legendary = 5 },
	MaxRank = { E = "Rare", D = "Rare", C = "Epic", B = "Epic", A = "Legendary", S = "Legendary" },
	List = {
		{ Id = "Reactor", Name = "Малый реактор", Rarity = "Uncommon", Icon = "burst", Text = "+%s%% урона", Stats = { DamagePct = { 0.04, 0.12 } } },
		{ Id = "Overclock", Name = "Модуль разгона", Rarity = "Uncommon", Icon = "dash", Text = "+%s%% скорости атаки", Stats = { AttackSpeed = { 0.05, 0.15 } } },
		{ Id = "Plating", Name = "Нано-броня", Rarity = "Uncommon", Icon = "shield", Text = "+%s%% макс. HP", Stats = { HealthPct = { 0.06, 0.18 } } },
		{ Id = "RepairSwarm", Name = "Ремонтный рой", Rarity = "Uncommon", Icon = "regen", Text = "Убийство лечит %s%% макс. HP", Effect = "KillHeal", Value = { 0.02, 0.06 } },
		{ Id = "Vampire", Name = "Нано-вампир", Rarity = "Rare", Icon = "heart", Text = "Вампиризм: %s%% урона в HP", Stats = { Lifesteal = { 0.02, 0.06 } } },
		{ Id = "Scanner", Name = "Сканер добычи", Rarity = "Rare", Icon = "eye", Text = "+%s%% удачи и шанса добычи", Stats = { Luck = { 0.1, 0.3 }, DropChance = { 0.02, 0.06 } }, Show = "Luck" },
		{ Id = "Targeting", Name = "Прицельный модуль", Rarity = "Rare", Icon = "target", Text = "+%s%% шанса крита", Stats = { CritChance = { 0.03, 0.09 }, CritDamage = { 0.1, 0.3 } }, Show = "CritChance" },
		{ Id = "Cryo", Name = "Крио-модуль", Rarity = "Rare", Icon = "vortex", Text = "%s%% шанс замедлить врага ударом", Stats = { SlowOnHit = { 0.1, 0.3 } } },
		{ Id = "Spikes", Name = "Шипастое поле", Rarity = "Rare", Icon = "trap", Text = "Отражает %s%% полученного урона (x3)", Stats = { Thorns = { 0.1, 0.3 } } },
		{ Id = "Aegis", Name = "Аварийный щит", Rarity = "Epic", Icon = "shield", Text = "При HP ниже 30%%: −%s%% урона на 5 с", Effect = "Shield", Value = { 0.4, 0.8 }, Below = 0.3, Seconds = 5, Cooldown = 30 },
		{ Id = "Storm", Name = "Грозовой контур", Rarity = "Epic", Icon = "bolt", Text = "Каждый 5-й удар — молния на %s%% урона", Effect = "Lightning", Value = { 0.6, 1.6 }, Every = 5, Targets = 2, Radius = 14 },
		{ Id = "Detonator", Name = "Детонатор", Rarity = "Epic", Icon = "flame", Text = "Убийство взрывается на %s%% урона", Effect = "Explode", Value = { 0.5, 1.3 }, Radius = 12 },
		{ Id = "Fury", Name = "Ядро ярости", Rarity = "Epic", Icon = "combo", Text = "+%s%% урона при HP ниже 35%%", Stats = { LowHpDamage = { 0.15, 0.45 } } },
		{ Id = "ChainCoil", Name = "Цепная катушка", Rarity = "Legendary", Icon = "wave", Text = "Крит бьёт ещё 2 врагов на %s%% урона", Effect = "Chain", Value = { 0.3, 0.7 }, Targets = 2, Radius = 14 },
		{ Id = "Backup", Name = "Резервное ядро", Rarity = "Legendary", Icon = "reset", Text = "Спасает от смерти раз в %s с", Stats = { CheatDeath = { 1, 1 }, CheatDeathHaste = { 0, 60 } }, Cooldown = { 120, 60 } },
	},
	Texts = {
		Title = "АРТЕФАКТЫ",
		Slot = "Слот %d",
		Empty = "Пусто",
		Equip = "Вставить",
		Unequip = "Снять",
		Upgrade = "Улучшить (%d/%d)",
		Max = "Макс. уровень",
		Level = "Ур. %d / %d",
		None = "Артефакты падают из сундуков боссов и приходят в наградах.",
		Got = "Получен артефакт: %s!",
		Duplicate = "Дубликат: %s (копий: %d)",
		ToCores = "%s уже максимального уровня: +%d нано-ядер",
		NoSlot = "Все 3 слота заняты: сними один артефакт",
		Upgraded = "%s улучшен до уровня %d",
	},
}
Config.ArtifactById = {}
for order, artifact in ipairs(Config.Artifacts.List) do
	artifact.Order = order
	Config.ArtifactById[artifact.Id] = artifact
end

-- Value of an artifact range { min, max } at a level.
function Config.ArtifactValue(range, level: number): number
	local a = (math.clamp(level, 1, Config.Artifacts.MaxLevel) - 1) / (Config.Artifacts.MaxLevel - 1)
	return range[1] + (range[2] - range[1]) * a
end

-- The number shown in an artifact's text at a level.
function Config.ArtifactText(artifact, level: number): string
	local range = artifact.Value or (artifact.Cooldown and type(artifact.Cooldown) == "table" and artifact.Cooldown) or (artifact.Stats and artifact.Stats[artifact.Show or next(artifact.Stats)])
	local value = Config.ArtifactValue(range, level)
	local shown = if artifact.Cooldown and type(artifact.Cooldown) == "table" then math.floor(value + 0.5) else math.floor(value * 100 + 0.5)
	return artifact.Text:format(tostring(shown))
end

-- "System" notifications (client ui/SystemNotice): translucent cyan
-- windows at the top of the screen.
Config.System = {
	Tag = "[ СИСТЕМА ]",
	Width = 440,
	Top = 236, -- px from the top (under the wave panel and the boss bar)
	Seconds = 2.5,
	Max = 2,
	Fill = Color3.fromRGB(8, 26, 38),
	Transparency = 0.22,
	ItemFrom = "Epic", -- picked items of this rarity and above get a notice
	Texts = {
		LevelUp = "Уровень повышен!",
		Level = "Уровень %d",
		SkillPoints = "+%d очко навыка",
		StatPoints = "+%d очка характеристик",
		Rank = "Новое звание: %s",
		Got = "Получено: %s",
		Artifact = "Получен артефакт: %s",
		NewQuest = "Новое задание",
		QuestDone = "Задание выполнено",
		QuestBack = "Вернись к Наставнику за наградой",
	},
}

-- STATUS ("Статус", like Solo Leveling): PointsPerLevel stat points per
-- level above 1, the player puts them into four attributes. Each point
-- gives PerPoint (same names as StatService bonuses). Reset: all points
-- back for ResetCost + ResetPerLevel x level credits.
Config.Attributes = {
	PointsPerLevel = 3,
	ResetCost = 50,
	ResetPerLevel = 10,
	List = {
		{ Id = "Str", Name = "Сила", Short = "СИЛ", Icon = "sword", Text = "Урон", PerPoint = { DamagePct = 0.01 }, Lines = { "+1% урона" } },
		{ Id = "Agi", Name = "Ловкость", Short = "ЛОВ", Icon = "dash", Text = "Скорость атаки и крит", PerPoint = { AttackSpeed = 0.004, CritChance = 0.002 }, Lines = { "+0.4% скорости атаки", "+0.2% шанса крита" } },
		{ Id = "Vit", Name = "Живучесть", Short = "ЖИВ", Icon = "heart", Text = "HP и защита", PerPoint = { Health = 8, Defense = 0.001 }, Lines = { "+8 макс. HP", "+0.1% защиты" } },
		{ Id = "Per", Name = "Восприятие", Short = "ВОС", Icon = "eye", Text = "Удача и шанс добычи", PerPoint = { Luck = 0.01, DropChance = 0.002 }, Lines = { "+1% удачи", "+0.2% шанса добычи" } },
	},
	Texts = {
		Title = "СТАТУС",
		Points = "Свободных очков: %d",
		FreeTitle = "СВОБОДНЫЕ ОЧКИ",
		ResetShort = "Сброс",
		Sure = "Точно сбросить?",
		ResetCost = "%s кр.",
		Reset = "Сбросить  •  %s кр.",
		ResetDone = "Очки характеристик возвращены",
		NoPoints = "Нет свободных очков",
		NoCredits = "Не хватает нано-кредитов",
		Nothing = "Очки ещё не вложены",
	},
}
Config.AttributeById = {}
for _, attribute in ipairs(Config.Attributes.List) do
	Config.AttributeById[attribute.Id] = attribute
end
function Config.StatPointsAtLevel(level: number): number
	return math.max(0, level - 1) * Config.Attributes.PointsPerLevel
end

-- Pacing model for tools/pacing.py (not used by the game itself): how a
-- typical active player plays, and the owner's time targets. The tool
-- simulates dungeon runs (kills -> XP, credits, gear drops), the forge and
-- levels with the formulas above; `--tune` suggests XpBase and the room
-- curve (RecommendedRoom1 / Base / Growth) so that the recommended damage
-- of a room = the real damage of a player who gets there on time;
-- `--readme` writes the minute table into README.md.
Config.Pacing = {
	-- the model of an active player (tools/pacing.py): runs of the
	-- hardest open location they can handle, from the hub and back
	HitsPerSecond = 2.4, -- real attacks per second (Click.Cooldown 0.36 + misses)
	EnemySeconds = 3.5, -- per enemy: stepping in, dodging telegraphs, the next target
	SectionSeconds = 20, -- per section: walking it and the corridor, picking loot
	BossOverhead = 2, -- boss time x (phases, telegraphs, intro)
	RunOverhead = 35, -- results, back to the hub, forge, the gate window
	StrShare = 0.6, -- share of the stat points a typical player puts into Сила
	EntryShare = 0.5, -- a location is taken at its recommended level when damage >= this x the recommended damage of its last section
	Targets = {
		-- tier -> minute the typical player first fights it (the curve of
		-- RecommendedDamage is fitted through these)
		Tiers = { ["1"] = 0, ["4"] = 25, ["7"] = 70, ["11"] = 150, ["15"] = 230 },
		Level = 25,
		LevelMinute = 240,
		-- level -> minute of active play (21.11: a very fast start);
		-- --tune fits XpBase and XpExponent through these
		Levels = { ["5"] = 10, ["10"] = 30, ["25"] = 240 },
	},
	ReportMinutes = { 2, 5, 10, 15, 20, 30, 45, 60, 90, 120, 150, 180, 210, 240, 300, 360, 480 },
}

-- Engagement loop: things to do every few minutes.
-- Rewards are Нано-кредиты / XP / boosts and scale with the record room.
Config.Progression = {
	Daily = {
		CooldownHours = 20, -- can claim again after this
		StreakWindowHours = 48, -- longer gap resets the streak
		Credits = { 25, 40, 60, 90, 130, 180, 300 }, -- day 1..7 (Нано-кредиты), x (1 + record room / 4)
		Crystals = { 0, 0, 3, 0, 5, 0, 20 }, -- day 1..7 Кристаллы (the big one on day 7)
		Day7Boost = true, -- day 7 also grants a boost
	},
	Wheel = {
		CooldownHours = 4,
		Prizes = { -- weights sum does not need to be 100; Credits x (1 + record room / 4)
			{ Kind = "Credits", Amount = 30, Weight = 30, Label = "Кредиты" },
			{ Kind = "Credits", Amount = 80, Weight = 22, Label = "Кредиты+" },
			{ Kind = "Credits", Amount = 250, Weight = 10, Label = "Много кредитов" },
			{ Kind = "Boost", Minutes = 15, Weight = 16, Label = "x2 Опыт 15 мин" },
			{ Kind = "Credits", Amount = 50, Weight = 12, Label = "Кредиты" },
			{ Kind = "Credits", Amount = 160, Weight = 6, Label = "Кредиты+++" },
			{ Kind = "Credits", Amount = 120, Weight = 10, Label = "Кредиты++" },
			{ Kind = "Boost", Minutes = 30, Weight = 4, Label = "x2 Опыт 30 мин" },
		},
	},
	Boost = { Multiplier = 2 }, -- every timed boost (Config.BoostKinds) doubles its stat
	Quests = { -- 3 per day are picked from this pool
		Pool = {
			{ Id = "kill30", Kind = "Kill", Target = 30, Text = "Убей 30 монстров", Credits = 40, Crystals = 3 },
			{ Id = "kill80", Kind = "Kill", Target = 80, Text = "Убей 80 монстров", Credits = 110, Crystals = 5 },
			{ Id = "room5", Kind = "Room", Target = 2, Text = "Закрой Врата «Заброшенный завод»", Credits = 60, Crystals = 3 },
			{ Id = "room10", Kind = "Room", Target = 10, Text = "Закрой Врата «Плавильный реактор»", Credits = 180, Crystals = 5 },
			{ Id = "boss2", Kind = "Boss", Target = 2, Text = "Победи 2 боссов", Credits = 120, Crystals = 4 },
			{ Id = "runs3", Kind = "Run", Target = 3, Text = "Войди во Врата 3 раза", Credits = 45, Crystals = 3 },
		},
		PerDay = 3,
	},
	-- 3 per week, bigger goals, Кристаллы and x XpMult quest XP
	Weekly = {
		Pool = {
			{ Id = "w_kill500", Kind = "Kill", Target = 500, Text = "Убей 500 монстров", Credits = 600, Crystals = 25, XpMult = 5 },
			{ Id = "w_boss15", Kind = "Boss", Target = 15, Text = "Победи 15 боссов", Credits = 700, Crystals = 30, XpMult = 5 },
			{ Id = "w_runs20", Kind = "Run", Target = 20, Text = "Пройди Врата 20 раз", Credits = 500, Crystals = 20, XpMult = 4 },
			{ Id = "w_enhance10", Kind = "Enhance", Target = 10, Text = "Заточи снаряжение 10 раз", Credits = 400, Crystals = 20, XpMult = 3 },
			{ Id = "w_quest10", Kind = "Quest", Target = 10, Text = "Выполни 10 ежедневных заданий", Credits = 500, Crystals = 30, XpMult = 4 },
		},
		PerWeek = 3,
	},
	-- Player level. XP: kills, bosses, quests and a little for training.
	-- Every level: +SkillPointsPerLevel skill point, damage and max HP grow
	-- (Config.Stats), full heal.
	--   XP to the next level = XpBase x level^XpExponent (x LateGrowth per
	--   level above LateFrom); XpBase and XpExponent fitted with
	--   tools/pacing.py --tune to Pacing.Targets.Levels (21.11): level 5
	--   ~10 min, 10 ~30 min, 25 ~4 h of active play, slower after 25
	Level = {
		-- 23.11 (owner): max level 160; level 120 in ~2 h, 160 in ~8 h of
		-- active play. Time per level (minutes) = Fast + level / FastSlope up
		-- to SlowFrom, then SlowBase x SlowGrowth^(level - SlowFrom); a kill
		-- gives XpToNext / (that time x KillsPerMinute), so the pace holds no
		-- matter which location is farmed (far too easy ones give less).
		MaxLevel = 160,
		KillsPerMinute = 3.5, -- 30.11: enemies take ~2x more hits
		Fast = 0.3, FastSlope = 86, SlowFrom = 120, SlowBase = 1.7, SlowGrowth = 1.07,
		BossKills = 8, -- a boss = this many kills
		QuestKills = 12, -- a quest reward = this many kills (x the quest's XpMult)
		-- a location far below the player's level gives less XP
		EasyGap = 25, EasyDrop = 0.04, EasyMin = 0.2,
		XpBase = 44.3,
		XpExponent = 2.025,
		-- after LateFrom every level costs LateGrowth times more on top of
		-- the curve: the fast climb ends around level 25 (~4 hours)
		LateFrom = 25,
		LateGrowth = 1.12,
		XpPerKill = 10, -- x room index
		XpPerBoss = 80, -- x room index
		XpPerQuest = 40, -- x player level, when a quest reward is claimed
		SkillPointsPerLevel = 1,
		RewardEvery = 5, -- levels
		RewardCredits = 20, -- every RewardEvery levels: x level
		Texts = {
			Title = "Новый уровень!",
			Points = "+%d очко навыка",
			Growth = "Урон %s  •  Макс. HP %s",
		},
	},
}

-- XP needed for the next level at `level` (a smooth number to show; the
-- pace comes from Config.KillXp).
function Config.XpToNext(level: number): number
	return math.floor(40 * math.max(1, level) ^ 1.6 + 60)
end

-- Minutes of active play one level takes (Progression.Level).
function Config.LevelMinutes(level: number): number
	local l = Config.Progression.Level
	if level < l.SlowFrom then
		return l.Fast + level / l.FastSlope
	end
	return l.SlowBase * l.SlowGrowth ^ (level - l.SlowFrom)
end

-- XP of one regular kill for a player of `level`.
function Config.KillXp(level: number): number
	local l = Config.Progression.Level
	level = math.clamp(level, 1, l.MaxLevel)
	return Config.XpToNext(level) / (Config.LevelMinutes(level) * l.KillsPerMinute)
end

-- Возвышение (after the max level): every point costs XP and gives a
-- small boost of the line it is spent in; MaxPoints in total.
Config.Ascension = {
	MaxPoints = 400,
	Minutes = 12, -- of active play per point
	Lines = {
		{ Id = "Damage", Name = "Мощь", Icon = "sword", Stat = "DamagePct", Per = 0.006, Text = "+0.6% урона" },
		{ Id = "Health", Name = "Стойкость", Icon = "heart", Stat = "HealthPct", Per = 0.008, Text = "+0.8% HP" },
		{ Id = "Crit", Name = "Точность", Icon = "target", Stat = "CritChance", Per = 0.0015, Text = "+0.15% крита" },
		{ Id = "Luck", Name = "Фортуна", Icon = "eye", Stat = "Luck", Per = 0.01, Text = "+1% удачи" },
	},
	Texts = {
		Title = "ВОЗВЫШЕНИЕ",
		Free = "Очки возвышения: %d",
		Total = "%d / %d",
		Got = "+1 очко возвышения",
		Max = "Все очки возвышения получены",
		NoPoints = "Нет очков возвышения",
	},
}

function Config.AscensionXp(): number
	return math.floor(Config.KillXp(Config.Progression.Level.MaxLevel) * Config.Progression.Level.KillsPerMinute * Config.Ascension.Minutes)
end

-- Equipment on the character (visual only). Grip = offset of the weapon
-- Handle from the hand part.
Config.Equipment = {
	GripR6 = CFrame.new(0, -1, -0.6) * CFrame.Angles(math.rad(-90), 0, 0),
	GripR15 = CFrame.new(0, -0.3, -0.6) * CFrame.Angles(math.rad(-90), 0, 0),
	-- 30.11: per class, measured in the weapon hold pose (Animations.Clips
	-- .Hold, the standard Roblox "arm forward" tool pose that plays all the
	-- time with a weapon): the sword up and a bit forward, the spear
	-- forward-up, the gun's barrel straight ahead (hand-local CFrame of the
	-- weapon Handle; Handle +Y = tip, gun +Z = its top)
	GripClass = {
		Blade = CFrame.new(0, -0.25, 0, 0.997, 0.016, -0.074, 0.073, -0.469, 0.880, -0.021, -0.883, -0.469),
		Pulse = CFrame.new(0, -0.25, 0, 0.997, 0.051, -0.056, 0.073, -0.849, 0.524, -0.021, -0.527, -0.850),
		Gunner = CFrame.new(0, -0.25, 0, 0.997, 0.072, -0.023, 0.073, -0.997, 0.032, -0.021, -0.033, -0.999),
	},
	-- Клинок's energy shield on the left forearm (rim part; X = disc axis)
	Shield = { Size = 2.6, Color = Color3.fromRGB(46, 200, 255), Offset = CFrame.new(-0.35, 0, 0) },
}

-- Character animations of the fight.
-- Clips = animations made with Studio's animation generator (R15,
-- published to the owner's account). A generated clip is long (3-6 s)
-- with a slow start and end, so only its working part is played:
-- From..To seconds of the clip, squeezed into Seconds of game time; Hit
-- = the strike moment inside the clip (found by the arm's peak speed).
-- Id = "" -> the procedural animation (Motor6D.Transform) plays instead;
-- R6 characters always use the procedural one.
-- Acts = what plays for each action, by class: Combo1..3 (Стрелок:
-- Shot1, Shot2, Charged), Idle (loop while standing with the weapon),
-- skills by ability Kind (Config.SkillTrees), and the shared Dash,
-- Block (held), Hurt.
Config.Animations = {
	MaxTracks = 24, -- an Animator never plays more (Roblox errors at 64)
	Clips = {
		SwordSlash1 = { Id = "rbxassetid://136210508179524", From = 0.38, To = 1.23, Hit = 0.83, Seconds = 0.42 },
		SwordSlash2 = { Id = "rbxassetid://93604454715885", From = 1.28, To = 2.13, Hit = 1.73, Seconds = 0.42 },
		SwordSmash = { Id = "rbxassetid://87950893403080", From = 0.5, To = 1.5, Hit = 1.03, Seconds = 0.55 },
		SwordIdle = { Id = "rbxassetid://507766388", Loop = true },
		SwordHeavy = { Id = "rbxassetid://107123547953664", From = 0.55, To = 1.6, Hit = 1.1, Seconds = 0.55 },
		SwordWave = { Id = "rbxassetid://122640080183190", From = 1.3, To = 2.3, Hit = 1.8, Seconds = 0.55 },
		SwordSpin = { Id = "rbxassetid://78714300612876", From = 1.0, To = 2.45, Hit = 1.77, Seconds = 0.65 },
		SpearThrust = { Id = "rbxassetid://76759074633869", From = 0.75, To = 1.6, Hit = 1.2, Seconds = 0.42 },
		SpearSweep = { Id = "rbxassetid://121352172884864", From = 1.0, To = 1.87, Hit = 1.47, Seconds = 0.42 },
		SpearSpin = { Id = "rbxassetid://104179323207140", From = 1.2, To = 2.9, Hit = 2.53, Seconds = 0.6 },
		SpearIdle = { Id = "rbxassetid://507766388", Loop = true },
		SpearLunge = { Id = "rbxassetid://73055006392143", From = 0.03, To = 1.0, Hit = 0.4, Seconds = 0.5 },
		GunShot = { Id = "rbxassetid://84649004068561", From = 1.15, To = 1.9, Hit = 1.47, Seconds = 0.38 },
		GunDouble = { Id = "rbxassetid://127333728223574", From = 0, To = 0.7, Hit = 0.27, Seconds = 0.38 },
		GunCharged = { Id = "rbxassetid://88934243533431", From = 0.2, To = 1.6, Hit = 0.6, Seconds = 0.6 },
		GunIdle = { Id = "rbxassetid://507766388", Loop = true },
		-- the weapon in hand (walking too): Roblox's standard tool pose, the
		-- right arm forward; attacks (Action2+) play over it
		Hold = { Id = "rbxassetid://507768375", Loop = true, Priority = "Action" },
		GunVolley = { Id = "rbxassetid://129533674789949", From = 0.5, To = 2.2, Hit = 1.07, Seconds = 0.7 },
		Throw = { Id = "rbxassetid://118240859467871", From = 1.4, To = 2.7, Hit = 2.23, Seconds = 0.6 },
		Place = { Id = "rbxassetid://126675350485473", From = 0.3, To = 1.8, Hit = 1.3, Seconds = 0.7 },
		Slam = { Id = "rbxassetid://83194661398095", From = 0.9, To = 2.3, Hit = 1.8, Seconds = 0.65 },
		Push = { Id = "rbxassetid://104404196640182", From = 1.3, To = 2.4, Hit = 1.87, Seconds = 0.55 },
		PowerUp = { Id = "rbxassetid://121673287359084", From = 0.8, To = 2.0, Hit = 1.5, Seconds = 0.7 },
		Dash = { Id = "rbxassetid://87760445192930", From = 0.4, To = 1.3, Hit = 0.93, Seconds = 0.3 },
		Block = { Id = "rbxassetid://84003068317087", From = 0.7, To = 1.3, Hit = 1.0, Seconds = 0.2, Hold = true },
		Hurt = { Id = "rbxassetid://93499960758644", From = 0.7, To = 1.4, Hit = 0.87, Seconds = 0.35 },
	},
	Acts = {
		Blade = {
			Combo1 = "SwordSlash1", Combo2 = "SwordSlash2", Combo3 = "SwordSmash", Idle = "SwordIdle",
			Strike = "SwordHeavy", Stun = "SwordHeavy", Wave = "SwordWave", Spin = "SwordSpin",
			Quake = "Slam", Trap = "Slam", Pull = "Push", Rage = "PowerUp", Shield = "PowerUp", Heal = "PowerUp",
		},
		Pulse = {
			Combo1 = "SpearThrust", Combo2 = "SpearSweep", Combo3 = "SpearSpin", Idle = "SpearIdle",
			Strike = "SpearLunge", Stun = "SpearThrust", Wave = "SpearLunge", Spin = "SpearSpin",
			Quake = "Slam", Trap = "Slam", Pull = "Push", Rage = "PowerUp", Shield = "PowerUp", Heal = "PowerUp",
		},
		Gunner = {
			Shot1 = "GunShot", Shot2 = "GunDouble", Charged = "GunCharged", Idle = "GunIdle",
			Shot = "GunCharged", Stun = "GunShot", Volley = "GunVolley", Haste = "PowerUp",
			Barrage = "Throw", Trap = "Throw", Quake = "Slam", Pull = "Push", Turret = "Place", Shield = "PowerUp", Heal = "PowerUp",
		},
		Shared = { Dash = "Dash", Block = "Block", Hurt = "Hurt", Hold = "Hold" },
	},
	-- Procedural fallback (no clip / R6): the right shoulder goes
	-- base -> Wind -> Strike -> base (X = pitch forward, Y = yaw) while the
	-- torso leans by Lean degrees; Combo1..3 use variants 2, 3, 1.
	Swing = {
		WindSeconds = 0.09,
		StrikeSeconds = 0.08,
		ReturnSeconds = 0.12,
		TrailSeconds = 0.35,
		Variants = {
			{ Name = "Overhead", Wind = { Pitch = 165, Yaw = 0 }, Strike = { Pitch = 35, Yaw = 0 }, Lean = 14 },
			{ Name = "Horizontal", Wind = { Pitch = 90, Yaw = -75 }, Strike = { Pitch = 90, Yaw = 60 }, Lean = 6, Twist = 22 },
			{ Name = "Thrust", Wind = { Pitch = -30, Yaw = 0 }, Strike = { Pitch = 95, Yaw = 0 }, Lean = 18 },
		},
	},
}

-- Leaderboards (OrderedDataStore). Scores are written on every save.
Config.Leaderboards = {
	LevelStore = "AuraClicker_TopLevel_v3",
	RoomStore = "AuraClicker_TopRoom_v3",
	RefreshSeconds = 60,
	Top = 10,
}

-- Interaction circles (ProximityPrompt, drawn by the client Prompts.luau):
-- a plain press within Distance studs; only loot is held (Loot.HoldSeconds).
Config.Interact = {
	Distance = 10,
	Size = 54, -- px, the circle
	Key = "E",
}

-- Shop categories (what is owned / equipped and how to describe it).
Config.ItemById = { Weapon = {} } -- [category][id] = base item
for _, item in ipairs(Config.Weapons) do
	Config.ItemById.Weapon[item.Id] = item
end

Config.ItemById.Armor = {}
for order, piece in ipairs(Config.Armor) do
	piece.Order = order
	Config.ItemById.Armor[piece.Id] = piece
end

-- Owner-made models (ServerStorage/GameAssets/<Category>/<Name>, see
-- Shared.Assets and README). Missing model -> procedural fallback.
Config.Assets = {
	Animations = Config.Animations.Clips, -- (see Config.Animations)
	-- sounds of key moments: put your uploaded ids here ("" = silent);
	-- the defaults are built-in engine sounds
	Sounds = {
		LevelUp = "rbxasset://sounds/victory.wav",
	},
	-- Names the game looks for (AssetService reports the missing ones).
	Expected = {
		Weapons = { "Weapon_Sword_1", "Weapon_Sword_2", "Weapon_Spear_1", "Weapon_Spear_2", "Weapon_Blaster_1", "Weapon_Blaster_2", "Weapon_Blaster_3" },
		Mobs = { "Boss_Juggernaut", "Boss_Foreman", "Boss_Cryo", "Boss_Molten", "Boss_HiveMother", "Mob_InfectedCrawler", "Mob_InfectedBrute", "Mob_ShieldBearer", "Mob_MedicDrone", "Mob_Sniper", "Mob_SpiderBot", "Mob_Mech", "Mob_RedAndroid", "Mob_Overseer", "Mob_Robot", "Mob_Android", "Mob_BlueBot", "Mob_Bot2" },
		Props = { "Center_Atrium", "Center_Spawn", "Prop_SupplyMachine", "Landmark_Assembly", "Landmark_Cryo", "Landmark_Smelter", "Landmark_Infected", "Landmark_Nexus", "Prop_Crate", "Prop_Door", "Prop_Lamp", "Prop_Pipes", "Prop_Hologram", "Prop_Barrel", "Prop_Misc_1", "Prop_Misc_2", "Prop_Misc_3", "Prop_Misc_4" },
		Avatars = { "Class_Blade", "Class_Pulse", "Class_Gunner" },
		Trainers = { "Trainer_Dummy", "Trainer_Bag", "Trainer_Machine", "Trainer_Refiner", "Trainer_Weights" },
	},
	-- Weapon look by class (Config.Weapons[i].Class): the first entry whose
	-- UpTo rarity is >= the item's rarity. A model named exactly like the
	-- weapon id (GameAssets/Weapons/<id>) wins over this table.
	-- 27.11, sheet 05: a model per rarity tier (made with the Studio mesh
	-- generator): _C Common/Uncommon bare metal, _R Rare blue lines, _E Epic
	-- violet glow, _L Legendary+ gold (+15 adds the energy rings). Entries
	-- whose model is missing are skipped (the older models stay as fallback).
	WeaponModels = {
		Blade = { { Model = "Weapon_Sword_C", UpTo = "Uncommon" }, { Model = "Weapon_Sword_R", UpTo = "Rare" }, { Model = "Weapon_Sword_E", UpTo = "Epic" }, { Model = "Weapon_Sword_L" }, { Model = "Weapon_Sword_1", UpTo = "Uncommon" }, { Model = "Weapon_Sword_2" } },
		Pulse = { { Model = "Weapon_Spear_C", UpTo = "Uncommon" }, { Model = "Weapon_Spear_R", UpTo = "Rare" }, { Model = "Weapon_Spear_E", UpTo = "Epic" }, { Model = "Weapon_Spear_L" }, { Model = "Weapon_Spear_1", UpTo = "Uncommon" }, { Model = "Weapon_Spear_2" } },
		Gunner = { { Model = "Weapon_Blaster_C", UpTo = "Uncommon" }, { Model = "Weapon_Blaster_R", UpTo = "Rare" }, { Model = "Weapon_Blaster_E", UpTo = "Epic" }, { Model = "Weapon_Blaster_L" }, { Model = "Weapon_Blaster_1", UpTo = "Uncommon" }, { Model = "Weapon_Blaster_2", UpTo = "Epic" }, { Model = "Weapon_Blaster_3" } },
	},
	-- 30.11: armor pieces as generated 3D models (GameAssets/Armor):
	-- [class][slot] = the first entry whose From rarity the item reaches.
	-- A missing model falls back to the procedural pieces (ArmorBuilder).
	ArmorModels = {
		Blade = {
			Helmet = { { Model = "Armor_Blade_Helmet_L", From = "Legendary" }, { Model = "Armor_Blade_Helmet_C" } },
			Chest = { { Model = "Armor_Blade_Chest_L", From = "Legendary" }, { Model = "Armor_Blade_Chest_C" } },
			Legs = { { Model = "Armor_Blade_Legs_L", From = "Legendary" }, { Model = "Armor_Blade_Legs_C" } },
		},
		Pulse = {
			Helmet = { { Model = "Armor_Pulse_Helmet_L", From = "Legendary" }, { Model = "Armor_Pulse_Helmet_C" } },
			Chest = { { Model = "Armor_Pulse_Chest_L", From = "Legendary" }, { Model = "Armor_Pulse_Chest_C" } },
			Legs = { { Model = "Armor_Pulse_Legs_L", From = "Legendary" }, { Model = "Armor_Pulse_Legs_C" } },
		},
		Gunner = {
			Helmet = { { Model = "Armor_Gunner_Helmet_L", From = "Legendary" }, { Model = "Armor_Gunner_Helmet_C" } },
			Chest = { { Model = "Armor_Gunner_Chest_L", From = "Legendary" }, { Model = "Armor_Gunner_Chest_C" } },
			Legs = { { Model = "Armor_Gunner_Legs_L", From = "Legendary" }, { Model = "Armor_Gunner_Legs_C" } },
		},
	},
	-- how a piece sits: Scale = size as a multiple of its body part (Head,
	-- UpperTorso, LowerLeg), Shift = offset as a share of that part's size
	ArmorFit = {
		Helmet = { Scale = Vector3.new(1.4, 1.42, 1.45), Shift = Vector3.new(0, 0.12, 0.02) },
		Chest = { Scale = Vector3.new(1.08, 1.05, 1.55), Shift = Vector3.new(0, -0.04, 0) }, -- X: of the shoulder span
		Legs = { Scale = Vector3.new(1.3, 1.3, 1.45), Shift = Vector3.new(0, -0.14, -0.04) },
	},
	-- How a weapon model is held: Length in studs; GripAt = where the hand
	-- is, 0 = rear end .. 1 = tip (default: the Tool's Handle, else 0.12);
	-- Flip = true when the tip and the grip end come out swapped (checked
	-- in Studio: swords and spears are fine as they are).
	WeaponFit = {
		-- the tiered models are already painted by rarity: Styled = no extra
		-- strips / gold tint, only the light, particles, trail and rings
		Weapon_Sword_C = { Length = 4.6, Styled = true },
		Weapon_Sword_R = { Length = 4.8, Styled = true },
		Weapon_Sword_E = { Length = 5, Styled = true },
		Weapon_Sword_L = { Length = 5.2, Styled = true },
		Weapon_Spear_C = { Length = 7, GripAt = 0.33, Styled = true },
		Weapon_Spear_R = { Length = 7.2, GripAt = 0.33, Styled = true },
		Weapon_Spear_E = { Length = 7.4, GripAt = 0.33, Styled = true },
		Weapon_Spear_L = { Length = 7.6, GripAt = 0.33, Styled = true },
		Weapon_Blaster_C = { Gun = true, Length = 2.1, GripAt = 0.3, Styled = true },
		Weapon_Blaster_R = { Gun = true, Length = 2.4, GripAt = 0.3, Styled = true },
		Weapon_Blaster_E = { Gun = true, Length = 2.7, GripAt = 0.3, Styled = true },
		Weapon_Blaster_L = { Gun = true, Length = 3, GripAt = 0.3, Styled = true },
		Weapon_Sword_1 = { Length = 4.6 },
		Weapon_Sword_2 = { Length = 5 },
		Weapon_Spear_1 = { Length = 7 },
		Weapon_Spear_2 = { Length = 7.5 },
		-- Gun = held like a pistol: barrel = the Handle's (or longest
		-- part's) front, top = its top; GripDown = share of the height
		-- below the center where the hand is.
		Weapon_Blaster_1 = { Gun = true, Length = 2.6, GripAt = 0.3 },
		Weapon_Blaster_2 = { Gun = true, Length = 3, GripAt = 0.3 },
		Weapon_Blaster_3 = { Gun = true, Flip = true, Length = 3.6, GripAt = 0.3 }, -- rifle: muzzle is on its back side
	},
	-- Item icons: [item id] = "rbxassetid://..." uploaded by the owner.
	-- Empty = the icon is rendered from the 3D model (Shared ItemIcon).
	Icons = {},
	-- Interface icons: [icon name] = "rbxassetid://..." replaces the line
	-- icon drawn by ui/Icons (names: see Icons.Names). A Decal / ImageLabel
	-- / Texture named like the icon in ServerStorage/GameAssets/Icons does
	-- the same without editing Config. Sounds: a Sound named like a
	-- Config.Sounds key in ServerStorage/GameAssets/Audio replaces it.
	UiIcons = {},
}


-- All remotes live directly in ReplicatedStorage, created by the server.
Config.Remotes = {
	Market = "RemoteFunction", -- ("List") -> ok, { Offers, EndsIn } | ("Buy", slot) -> ok, message
	ClickHit = "RemoteEvent", -- C->S (mob or nil) on every attack click; S->C ("Hit"|"Kill"|"Credits", ...)
	Items = "RemoteFunction", -- ("Equip", uid) | ("Unequip", slot) | ("Lock", uid) | ("Salvage", { uid, ... }) | ("SalvageRarity", rarityId) -> ok, message
	Forge = "RemoteFunction", -- ("Enhance", uid) | ("Ascend", uid) | ("Reforge", uid, propIndex) -> ok, message, extra
	Artifacts = "RemoteFunction", -- ("Equip", id) | ("Unequip", id) | ("Upgrade", id) -> ok, message
	Gate = "RemoteFunction", -- ("Start", locationId) | ("Again") | ("Red") -> ok, message
	GateState = "RemoteEvent", -- S->C ("Wave", state) | ("Boss", intro) | ("Phase", n) | ("Result", summary) | ("Red", info)
	Party = "RemoteFunction", -- ("Invite", userId) | ("Accept", partyId) | ("Decline", partyId) | ("Leave") | ("Search", locationId) | ("Cancel") -> ok, message
	PartyEvent = "RemoteEvent", -- S->C ("State", party) | ("Invite", info) | ("Search", info)
	Status = "RemoteFunction", -- ("Add", attributeId, count) | ("Reset") -> ok, message
	System = "RemoteEvent", -- S->C (title, { lines }, kind) "[СИСТЕМА]" notification window
	Travel = "RemoteFunction", -- ("Hub") | ("Room", n) -> ok, message
	Notify = "RemoteEvent", -- S->C (text, kind) toast
	RoomState = "RemoteEvent", -- S->C (room, alive, total) for the player's own run
	RunEnded = "RemoteEvent", -- S->C (reason, room, auraEarned, record, isNewRecord)
	Progression = "RemoteFunction", -- ("Status") | ("ClaimDaily") | ("Spin") | ("ClaimQuest", index) -> ok, payload
	Loot = "RemoteEvent", -- S->C ("Spawn", id, kind, payload, position, lifetime) kind = "Item" | "Chest" | "Artifact" | ("Picked", id, kind, payload) | ("Remove", id) | ("Clear"); C->S (id) pick up / open
	Announce = "RemoteEvent", -- S->all (text, color) system chat line + toast
	StoreNotify = "RemoteEvent", -- S->C (text) after a Robux purchase was granted
	LevelUp = "RemoteEvent", -- S->C (level, skillPoints gained, previous level) the "[СИСТЕМА] УРОВЕНЬ ПОВЫШЕН" window
	Afk = "RemoteFunction", -- ("Enter") | ("Leave") -> ok, message
	AfkTick = "RemoteEvent", -- S->C (session { Seconds, Xp, Credits, Crystals, Items, Limited, ResetIn, LeftTicks })
	Engage = "RemoteFunction", -- ("Gift") | ("Code", text) | ("Achievements") | ("Title", id|"") -> ok, message|data
	Gacha = "RemoteFunction", -- ("Info") | ("Pull", bannerId, 1|10) -> ok, results | message, info
	Class = "RemoteFunction", -- ("Choose", classId) | ("Learn", nodeId) | ("Reset") | ("Equip", slot, nodeId|nil) -> ok, message
	Ability = "RemoteEvent", -- C->S ("Use", slot, aim) | ("Dash", direction) | ("Block", on) | ("Charge"); S->C ("Dash", direction, distance, seconds); S->all ("Fx", kind, ...)
	Quest = "RemoteFunction", -- ("Talk", npcId) -> dialog payload | ("Claim") -> ok, message
}

---------------------------------------------------------------------
-- VISUAL: theme
---------------------------------------------------------------------

-- "Нано-Цитадель": world palette (hub and dungeon architecture). Graphite
-- and dark steel as the base, warm white light, thin cyan / magenta
-- neon accents, gold for UI and rarities.
Config.Nano = {
	Graphite = Color3.fromRGB(38, 40, 46),
	Steel = Color3.fromRGB(74, 78, 88),
	SteelLight = Color3.fromRGB(118, 122, 134),
	Concrete = Color3.fromRGB(146, 146, 150),
	ConcreteLight = Color3.fromRGB(184, 184, 188),
	ConcreteDark = Color3.fromRGB(96, 97, 102),
	Glass = Color3.fromRGB(150, 200, 225),
	WarmLight = Color3.fromRGB(255, 226, 190),
	Cyan = Color3.fromRGB(46, 230, 255),
	Magenta = Color3.fromRGB(255, 61, 184),
	Gold = Color3.fromRGB(255, 201, 60),
	Leaf = Color3.fromRGB(70, 170, 95),
}

-- "Цитадель Ауры": bright cartoon brick world. Light lilac stone base,
-- three loud accents. Neon is used only on trims, portals and runes.
Config.Theme = {
	Font = Enum.Font.GothamBold, -- dense bold font with Cyrillic (FredokaOne has none)
	FontTitle = Enum.Font.GothamBlack,
	Magenta = Color3.fromRGB(255, 61, 184), -- #FF3DB8
	Cyan = Color3.fromRGB(46, 230, 255), -- #2EE6FF
	Gold = Color3.fromRGB(255, 201, 60), -- #FFC93C
	Purple = Color3.fromRGB(150, 80, 255),
	Green = Color3.fromRGB(90, 230, 110),
	Red = Color3.fromRGB(240, 70, 80),
	Orange = Color3.fromRGB(255, 150, 50),
	Blue = Color3.fromRGB(70, 140, 255),
	Text = Color3.fromRGB(236, 232, 222),
	Muted = Color3.fromRGB(158, 152, 140),
	Outline = Color3.fromRGB(6, 6, 8),
	Panel = Color3.fromRGB(17, 18, 22), -- window body (dark graphite, reference UI)
	PanelDark = Color3.fromRGB(12, 13, 16), -- HUD plates and every text plate
	Card = Color3.fromRGB(30, 31, 37), -- cards / buttons inside windows
	CardDark = Color3.fromRGB(14, 15, 18), -- slots, viewport backgrounds
	GoldDim = Color3.fromRGB(176, 140, 62), -- thin borders, inactive gold
	Line = Color3.fromRGB(74, 66, 48), -- quiet borders and separators
	Health = Color3.fromRGB(196, 54, 54),
	Xp = Color3.fromRGB(255, 201, 60),
	-- Stone: two close tints alternate in 4x4 / 8x8 blocks for a tile look.
	StoneA = Color3.fromRGB(140, 123, 214), -- #8C7BD6 walls
	StoneB = Color3.fromRGB(110, 95, 192), -- #6E5FC0 walls (alternate)
	StoneLight = Color3.fromRGB(190, 178, 240), -- merlons / caps
	StoneDark = Color3.fromRGB(78, 64, 150), -- pedestals, towers
	TileA = Color3.fromRGB(226, 220, 245), -- courtyard tiles (light)
	TileB = Color3.fromRGB(165, 150, 220), -- courtyard tiles (dark)
	Path = Color3.fromRGB(112, 40, 210), -- player's path (saturated purple)
	Chevron = Color3.fromRGB(255, 220, 70),
	Grass = Color3.fromRGB(96, 190, 80),
	Sky = Color3.fromRGB(120, 190, 255),
}

-- Rarities, lowest to highest. Color is used everywhere (drops, cards,
-- beams). Chance = base chance that a mob drop has this rarity; loot
-- luck multiplies the chances of Rare and above. Fx: particles + sound
-- on the drop; Announce: screen flash + server-wide chat message.
Config.Rarities = {
	{ Id = "Common", Name = "Обычный", Color = Color3.fromRGB(190, 190, 205), Chance = 0.60 },
	{ Id = "Uncommon", Name = "Необычный", Color = Color3.fromRGB(90, 230, 110), Chance = 0.25 },
	{ Id = "Rare", Name = "Редкий", Color = Color3.fromRGB(70, 140, 255), Chance = 0.10 },
	{ Id = "Epic", Name = "Эпический", Color = Color3.fromRGB(170, 90, 255), Chance = 0.04 },
	{ Id = "Legendary", Name = "Легендарный", Color = Color3.fromRGB(255, 201, 60), Chance = 0.009, Fx = true },
	{ Id = "Mythic", Name = "Мифический", Color = Color3.fromRGB(255, 70, 70), Chance = 0.0009, Fx = true, Announce = true },
	{ Id = "Secret", Name = "Секретный", Color = Color3.fromRGB(255, 120, 220), Chance = 0.0001, Fx = true, Announce = true, Rainbow = true },
}
Config.Rarity = {} -- [id] = rarity (+ .Index)
for index, rarity in ipairs(Config.Rarities) do
	rarity.Index = index
	Config.Rarity[rarity.Id] = rarity
end

-- Lighting presets for LightingStyle = Realistic (+ PrioritizeLightingQuality;
-- the owner switches it on in Studio, the server also tries). The server
-- applies Hub at start; the client tweens between presets when the
-- player's "Zone" attribute changes. Rules: Bloom <= 0.05, light color
-- correction, soft shadows, a light Atmosphere, ambient never black.
--   Hub: clear sky with haze, warm white sun.
--   Dungeon: industrial half-dark under ceilings, warm lamps (each biome
--   tints the haze and the ambient: Config.DungeonLayout.Biomes[i]).
Config.Lighting = {
	TransitionSeconds = 1,
	BloomSize = 18,
	BloomThreshold = 1.4, -- only the very brightest pixels may glow
	ShadowSoftness = 0.3,
	Clouds = { Cover = 0, Density = 0, Color = Color3.fromRGB(240, 232, 244) }, -- 27.11: open space over the hub, no clouds
	-- the sky (Atmosphere.luau): many stars, no sun / moon (the planets are
	-- parts, HubIsland.Scenery)
	Sky = { StarCount = 5000, CelestialBodies = false },
	-- Hub = the Atrium interior: the sun only through the skylight, warm
	-- lamps do the rest; ambient a little warm, almost no haze indoors.
	Hub = {
		-- 27.11 owner: open space instead of the sky and clouds - night with
		-- stars, a bright violet-white ambient so the island stays readable
		ClockTime = 0.3, Brightness = 1.2, ExposureCompensation = 0.6,
		Ambient = Color3.fromRGB(128, 120, 156), OutdoorAmbient = Color3.fromRGB(150, 142, 186),
		EnvironmentDiffuseScale = 0.4, EnvironmentSpecularScale = 0.9,
		Saturation = 0.06, Contrast = 0.08, Tint = Color3.fromRGB(240, 236, 255), Bloom = 0.05,
		Atmosphere = { Density = 0.06, Offset = 0, Color = Color3.fromRGB(70, 56, 110), Decay = Color3.fromRGB(24, 18, 48), Glare = 0, Haze = 0 }, -- clear space
	},
	-- AFK zone: a calm evening above the city, warm low sun, soft haze
	Afk = {
		-- the AFK island floats next to the hub: the same space, a bit softer
		ClockTime = 0.3, Brightness = 1.2, ExposureCompensation = 0.55,
		Ambient = Color3.fromRGB(122, 116, 150), OutdoorAmbient = Color3.fromRGB(146, 138, 180),
		EnvironmentDiffuseScale = 0.45, EnvironmentSpecularScale = 0.8,
		Saturation = 0.05, Contrast = 0.05, Tint = Color3.fromRGB(240, 236, 255), Bloom = 0.04,
		Atmosphere = { Density = 0.06, Offset = 0, Color = Color3.fromRGB(70, 56, 110), Decay = Color3.fromRGB(24, 18, 48), Glare = 0, Haze = 0 },
	},
	Dungeon = {
		ClockTime = 14.5, Brightness = 1.4, ExposureCompensation = 0.25,
		Ambient = Color3.fromRGB(86, 82, 80), OutdoorAmbient = Color3.fromRGB(72, 72, 80),
		EnvironmentDiffuseScale = 0.7, EnvironmentSpecularScale = 1,
		Saturation = 0, Contrast = 0.08, Tint = Color3.fromRGB(255, 244, 228), Bloom = 0.05,
		Atmosphere = { Density = 0.42, Offset = 0, Color = Color3.fromRGB(120, 114, 108), Decay = Color3.fromRGB(62, 56, 54), Glare = 0, Haze = 2 },
	},
}

---------------------------------------------------------------------
-- VISUAL: hub layout
---------------------------------------------------------------------

-- Hub "Нано-Цитадель" after the owner's plan docs/design/hub_plan.png.
-- Offsets from the SpawnLocation (ground level); north is -Z, east +X.
-- Rects are { X0, X1, Z0, Z1 } (X0 < X1, Z0 > Z1: south edge first).
--
--                [ 7 ЗАЛ ВРАТ ]                     north
--   [ 5 ]  8 ┌──────────────────────┐ 9   [ 6 ФАБРИКАТОР ]
--   ТРЕНИ-   │   2 АТРИУМ, 2 яруса,  │
--   РОВОЧ-   │   мост, лестницы      │      [ 4 АКАДЕМИЯ ]
--   НЫЙ      └──────────┬───────────┘
--                  [ 1 СПАВН ] 3 Наставник           south
--
-- Every hall has its own colors (Theme), central object and decor groups
-- along the walls and in the corners; the middle and the paths stay free.
-- The sky around the hub (HubIsland): rock under the island, glowing
-- crystals, distant islands { offset from the centre, radius, towers },
-- the clouds, the atrium's hologram cube, the gate ring and its colors.
Config.HubIsland = {
	Seed = 7,
	RockDepth = 150,
	RockLayers = 8,
	Crystals = 10,
	RimColor = Color3.fromRGB(70, 70, 76),
	-- space around the hub (27.11, instead of the sea of clouds): planets
	-- { offset from the centre, radius, color, ring color or nil } and faint
	-- nebula clouds { offset, radius, color }
	Planets = {
		{ Vector3.new(-1500, 260, -2200), 520, Color3.fromRGB(110, 82, 190), Color3.fromRGB(200, 170, 255) },
		{ Vector3.new(1700, -120, -1200), 300, Color3.fromRGB(46, 150, 190), nil },
		{ Vector3.new(900, 520, 1900), 180, Color3.fromRGB(214, 120, 90), Color3.fromRGB(255, 200, 150) },
	},
	Nebulae = {
		{ Vector3.new(0, 300, -3200), 1400, Color3.fromRGB(170, 70, 200) },
		{ Vector3.new(-2600, -400, 600), 1100, Color3.fromRGB(46, 120, 220) },
		{ Vector3.new(2400, 200, 800), 900, Color3.fromRGB(255, 61, 184) },
	},
	RockColor = Color3.fromRGB(88, 80, 78),
	TowerColor = Color3.fromRGB(150, 150, 160),
	Warm = Color3.fromRGB(255, 196, 110),
	Gold = Color3.fromRGB(226, 182, 92),
	CrystalColor = Color3.fromRGB(120, 210, 255),
	FarIslands = {
		{ Vector3.new(-650, 60, -350), 40, 3 },
		{ Vector3.new(700, 120, -520), 55, 4 },
		{ Vector3.new(-520, 170, 420), 34, 2 },
		{ Vector3.new(580, 30, 380), 45, 3 },
		{ Vector3.new(60, 230, -950), 70, 5 },
		{ Vector3.new(-950, 100, -120), 50, 3 },
	},
	Hologram = { Size = 7, Height = 11, Base = 10, Color = Color3.fromRGB(120, 230, 255) },
	PortalColors = { Color3.fromRGB(150, 90, 255), Color3.fromRGB(96, 70, 220) }, -- the gate's violet field (sheet 01)
	-- the Gate hall portal ring and the rank badges over it
	GateRing = {
		Gap = 3, Segments = 40, Thick = 2.6, Depth = 3,
		BadgeSize = 4,
		RankColors = {
			E = Color3.fromRGB(190, 190, 200), D = Color3.fromRGB(90, 220, 110), C = Color3.fromRGB(70, 150, 255),
			B = Color3.fromRGB(170, 90, 255), A = Color3.fromRGB(255, 150, 50), S = Color3.fromRGB(255, 201, 60),
		},
	},
}

-- Нано-Цитадель (HubCitadel, concept sheet 01_hub_map.png, rebuilt from
-- scratch 24.11): an open round floating island. Center = offset of the
-- island centre from the spawn (north is -Z, east +X). Angles (Signs,
-- Boards, decor lists) are degrees clockwise from north; radii from the
-- centre. Ground level: the spawn forecourt (south, |x| < Corridor) and
-- the round atrium (AtriumRadius). The terrace (2nd level, TerraceHeight
-- up) rings the atrium out to the rim wall (WallInner..WallOuter, up to
-- WallTop); the halls stand on it at their Signs angles.
Config.Citadel = {
	Center = Vector3.new(0, 0, -100),
	IslandRadius = 114,
	AtriumRadius = 58,
	TerraceHeight = 10,
	TerraceOuter = 104,
	WallInner = 104,
	WallOuter = 112,
	WallTop = 24,
	SignHeight = 9.5, -- hall signs on the wall, above the terrace
	SlitEvery = 6, -- degrees between the warm slits on the wall
	WindowRows = { 4, 13, 19 }, -- lit windows on the outer face (y)
	PlinthDepth = 14,
	PlinthWindowEvery = 9, -- studs
	Pilasters = 40, -- on the terrace face towards the atrium
	Corridor = 20, -- half width of the spawn forecourt / corridor
	ForecourtFront = 22, -- z of the forecourt's front edge (from the spawn)
	TreeHeight = 10,
	SpawnRing = Color3.fromRGB(80, 220, 255),
	SpawnPylons = { X = 15, Z = -16, Height = 20 },
	BannerCloth = Color3.fromRGB(34, 38, 70),
	AfkColor = Color3.fromRGB(150, 120, 255),
	AfkBridgeWidth = 6,
	-- stairs from the atrium up to the terrace (radial, at these angles)
	Stairs = {
		{ Theta = 0, Width = 22, Run = 18 },
		{ Theta = 90, Width = 10, Run = 18 },
		{ Theta = 270, Width = 10, Run = 18 },
	},
	-- the bridge across the atrium's north part: Z = distance north of the centre
	Bridge = { Z = 28, Width = 10, Columns = { -30, 30 } },
	Signs = { Gates = 0, Forge = 50, Academy = 108, Afk = 145, Supply = 278, RedGate = 312 },
	Boards = { -20, -30 }, -- 8 the leaderboards (Config.HubLayout.Leaderboards in order)
	QuestBoard = 22, -- 9
	GateKeeper = 30,
	Gate = {
		R = 94, Radius = 15, DaisWidth = 50, DaisDepth = 12, DaisHeight = 2, PylonHeight = 30,
		-- towers behind the gate: angle shift, radius, width, height
		Towers = { { -26, 128, 16, 70 }, { 26, 128, 16, 74 }, { -12, 140, 20, 96 }, { 12, 140, 20, 92 }, { 0, 152, 26, 120 }, { -42, 132, 12, 52 }, { 42, 132, 12, 56 } },
	},
	Forge = { R = 84, Platform = 22, ConsoleShift = -9, Arm = Color3.fromRGB(226, 172, 64), Belts = { { -15, -5 }, { 5, 15 } } },
	Academy = { R = 94, Spread = 13, TerminalShift = -24 },
	Supply = { R = 84, CapsuleStep = 6.5 },
	Atrium = {
		Trees = { 35, 145, 215, 325 }, TreeRadius = 30,
		Benches = { 50, 130, 230, 310 }, BenchRadius = 20,
		Lamps = { 20, 160, 200, 340 }, LampRadius = 46,
		WallTrees = { 45, 135, 225, 315 },
		DaisPlanters = { 0, 90, 180, 270 }, DaisPlanterRadius = 12,
	},
	-- roofs over the halls: { hall (Signs key), half angle, depth from the wall }
	Pavilion = { Height = 15, RoofDepth = 8, Halls = { { "Supply", 20, 16 }, { "Forge", 19, 16 }, { "Academy", 21, 16 } } },
	ButtressEvery = 15, -- degrees between the outer wall buttresses
	TerraceDecor = {
		JointEvery = 7.5,
		WallPlanters = { { 200, 236 }, { 240, 255 }, { 72, 86 } }, -- free arcs along the wall
		Trees = { 80, 130, 215, 250, 333 },
		Benches = { 72, 232 },
		Lamps = { 30, 118, 152, 208, 242, 320 }, -- by the rail, never in front of a hall
		Banners = { 86, 127, 210, 238, 254, 326 },
	},
	Colors = {
		Floor = Color3.fromRGB(202, 196, 186), -- light warm stone (sheet 01)
		FloorDark = Color3.fromRGB(160, 154, 146),
		Stone = Color3.fromRGB(118, 114, 112), -- the terrace face over the atrium
		Wall = Color3.fromRGB(64, 64, 72), -- graphite walls, pylons
		WallDark = Color3.fromRGB(44, 44, 50),
		WallLight = Color3.fromRGB(98, 98, 106),
		Trim = Color3.fromRGB(214, 170, 88), -- gold trims
		Slit = Color3.fromRGB(255, 196, 110), -- warm light slits
	},
}

Config.HubLayout = {
	Name = "Нано-Цитадель",
	-- Hall colors. Accent = thin light strips and signs, Light = lamps.
	-- 22.11: one calm palette (warm concrete, graphite floors, warm white
	-- light); halls differ by a muted tint and their central object.
	Themes = {
		Spawn = { Floor = Color3.fromRGB(128, 122, 116), Wall = Color3.fromRGB(150, 146, 140), Accent = Color3.fromRGB(214, 178, 104), Light = Color3.fromRGB(255, 236, 212) },
		Atrium = { Floor = Color3.fromRGB(138, 132, 126), Wall = Color3.fromRGB(168, 160, 150), Accent = Color3.fromRGB(206, 180, 128), Light = Color3.fromRGB(255, 234, 204) },
		Gates = { Floor = Color3.fromRGB(112, 114, 120), Wall = Color3.fromRGB(116, 122, 128), Accent = Color3.fromRGB(122, 196, 206), Light = Color3.fromRGB(226, 240, 246) },
		Supply = { Floor = Color3.fromRGB(128, 124, 130), Wall = Color3.fromRGB(132, 126, 134), Accent = Color3.fromRGB(168, 150, 206), Light = Color3.fromRGB(255, 228, 196) },
		Forge = { Floor = Color3.fromRGB(118, 104, 98), Wall = Color3.fromRGB(128, 104, 94), Accent = Color3.fromRGB(226, 128, 76), Light = Color3.fromRGB(255, 204, 156) },
		Academy = { Floor = Color3.fromRGB(150, 140, 122), Wall = Color3.fromRGB(170, 154, 124), Accent = Color3.fromRGB(220, 182, 96), Light = Color3.fromRGB(255, 236, 198) },
	},
	-- display capsules by the Supply terminal, one per rarity (HubCitadel)
	Capsules = {
		Rarities = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" },
		Height = 8, Diameter = 4.2, ItemSize = 3.3,
	},
	-- the Academy pedestals: the class characters (GameAssets/Avatars) this tall
	Academy = { DisplayHeight = 7 },
	-- Shared colors of the structure.
	Colors = {
		Paint = Color3.fromRGB(176, 140, 62),
		Dado = Color3.fromRGB(54, 52, 52),
		Steel = Color3.fromRGB(92, 92, 96),
		Beam = Color3.fromRGB(60, 60, 64),
		Ceiling = Color3.fromRGB(48, 46, 46),
		Glass = Color3.fromRGB(190, 212, 226),
		Tunnel = Color3.fromRGB(10, 12, 18),
		Screen = Color3.fromRGB(16, 22, 30),
		Runner = Color3.fromRGB(62, 61, 62),
	},
	-- Терминал снабжения (pulls, GachaService): the capsule machine model
	Supply = { Model = "Prop_SupplyMachine", Height = 9 },
	-- Teleport window (HUD button): point { x, z } from the spawn, Y = the
	-- floor height there (the terrace is Config.Citadel.TerraceHeight up),
	-- and the point to face.
	Teleports = {
		{ Id = "Spawn", Name = "Спавн", Icon = "play", At = { 0, 6 }, Face = { 0, -20 } },
		{ Id = "Gates", Name = "Зал Врат", Icon = "gate", At = { 0, -178 }, Y = 10, Face = { 0, -200 } },
		{ Id = "Forge", Name = "Кузница", Icon = "hammer", At = { 54, -145 }, Y = 10, Face = { 64, -154 } },
		{ Id = "Academy", Name = "Академия классов", Icon = "academy", At = { 74, -76 }, Y = 10, Face = { 89, -71 } },
		{ Id = "Supply", Name = "Терминал снабжения", Icon = "crystal", At = { -69, -110 }, Y = 10, Face = { -83, -112 } },
	},
	-- 8 leaderboards beside the gate (angles: Config.Citadel.Boards)
	Leaderboards = {
		{ Kind = "Level", Title = "Топ уровней" },
		{ Kind = "Room", Title = "Глубже всех в данже" },
	},
	Mentor = { Offset = Vector3.new(13, 0, -8), Face = Vector3.new(0, 0, 4) }, -- 3: next to the spawn, facing it
	-- named points of the hub (from the spawn)
	Waypoints = {
		Spawn = Vector3.new(0, 0, 0),
		AtriumSouth = Vector3.new(0, 0, -44),
		AtriumCenter = Vector3.new(0, 0, -100),
		AtriumNorth = Vector3.new(0, 0, -140),
		SupplyDoor = Vector3.new(-62, 10, -100),
		AcademyDoor = Vector3.new(62, 10, -100),
		ForgeDoor = Vector3.new(50, 10, -150),
		GatesDoor = Vector3.new(0, 10, -162),
	},
	-- Floor guide (plan's yellow dashes): gold chevrons on the floor from
	-- the player along the route to the story quest's place (client
	-- QuestGuide). Points are offsets from the spawn, walked in order.
	Guide = {
		-- 23.11 owner: no crawling floor arrows (only the "!" over NPCs)
		Arrows = false,
		Step = 4, -- studs between chevrons
		Max = 36, -- chevrons drawn at most
		Speed = 3, -- studs per second they crawl forward
		Color = Color3.fromRGB(110, 220, 255), -- cyan like the path on sheet 01
		Routes = {
			Mentor = { Vector3.new(0, 0, 0), Vector3.new(10, 0, -5) },
			Academy = { Vector3.new(0, 0, 0), Vector3.new(0, 0, -30), Vector3.new(0, 0, -44), Vector3.new(104, 0, -44), Vector3.new(118, 0, -44) },
			Supply = { Vector3.new(0, 0, 0), Vector3.new(0, 0, -30), Vector3.new(0, 0, -44), Vector3.new(-104, 0, -44), Vector3.new(-124, 0, -86) },
			Forge = { Vector3.new(0, 0, 0), Vector3.new(0, 0, -30), Vector3.new(0, 0, -44), Vector3.new(88, 0, -44), Vector3.new(88, 0, -135), Vector3.new(104, 0, -135), Vector3.new(116, 0, -135) },
			Gates = { Vector3.new(0, 0, 0), Vector3.new(0, 0, -30), Vector3.new(0, 0, -150), Vector3.new(0, 0, -168), Vector3.new(0, 0, -200) },
		},
	},
	Screens = {
		{ Title = "ЦИТАДЕЛЬ · СТАТУС", Line = "Энергосеть: норма" },
		{ Title = "НАНО-ФАБРИКА", Line = "Нежить становится сильнее" },
		{ Title = "ВРАТА", Line = "Канал в подземелье открыт" },
		{ Title = "КУЗНИЦА", Line = "Заточка до +15" },
	},
	CrateSize = 3,
	BarrelHeight = 3.2,
	CanisterHeight = 2.6,
	PipesHeight = 8,
	-- Owner / AI-generated models (GameAssets/Props); procedural if missing.
	Models = {
		Mentor = "NPC_Mentor",
		GateKeeper = "NPC_GateKeeper",
		ForgeCore = "Prop_ForgeCore",
	},
	Texts = {
		Title = "НАНО-ЦИТАДЕЛЬ",
		TitleSub = "Добро пожаловать",
		Portal = "ВРАТА",
		PortalSub = "Подземелье · Нано-фабрика",
		Forge = "ФАБРИКАТОР",
		ForgeSub = "Заточка и возвышение",
		Supply = "ТЕРМИНАЛ СНАБЖЕНИЯ",
		SupplySub = "Крутки за Кристаллы",
		AfkPortal = "АФК-ЗОНА",
		AfkPortalSub = "Награды, пока тебя нет",
		Academy = "АКАДЕМИЯ",
		AcademySub = "Классы: смена и обучение",
		Gates = "ЗАЛ ВРАТ",
		GatesSub = "Режимы и подземелье",
		QuestBoard = "ЗАДАНИЯ",
		QuestBoardSub = "Ежедневные · у Смотрителя",
		Console = "СИСТЕМЫ В НОРМЕ",
		Wheel = "КОЛЕСО УДАЧИ",
		WheelFree = "Бесплатное вращение!",
	},
	-- one short word under the "E" circle (Config.Interact)
	Prompts = {
		Forge = "Кузница",
		Academy = "Классы",
		Talk = "Говорить",
		Board = "Задания",
		Train = "Тренировка",
		Supply = "Крутки",
		Afk = "АФК",
	},
}


-- NPCs (name plate + "Поговорить"). The mentor runs the story chain
-- (Config.Quests.Story), the gate keeper the daily quests.
Config.Npcs = {
	Mentor = { Name = "Наставник Арк", Title = "Наставник", Color = Color3.fromRGB(46, 230, 255) },
	GateKeeper = { Name = "Смотритель Врат", Title = "Ежедневные задания", Color = Color3.fromRGB(40, 230, 200) },
}

-- The mentor's story chain: leads a new player through every system
-- (plan's first path: spawn -> mentor -> academy -> gates -> AFK zone ->
-- forge). Kind: Class (pick a class), Afk (seconds in the AFK zone), Kill,
-- Learn (skill ranks), Stat (stat points spent), Loot (items picked up),
-- Enhance (successful enhances in the forge), Boss, Room (record room), Level. Target = waypoint / place the floor guide leads to.
-- Rewards: XP x player level and credits, on talking to the mentor.
Config.Quests = {
	Story = {
		{ Id = "class", Title = "Выбери свой путь", Text = "Выбери класс в Академии классов.", Kind = "Class", Target = 1, Place = "Academy", Xp = 30, Credits = 40,
			Talk = "Добро пожаловать в Нано-Цитадель! Первым делом выбери свой путь: Клинок, Импульс или Стрелок. Академия — на востоке атриума." },
		{ Id = "kill", Title = "Первый бой", Text = "Победи 5 монстров во Вратах.", Kind = "Kill", Target = 5, Place = "Gates", Xp = 40, Credits = 60,
			Talk = "Отлично! Пора в бой. Зал Врат — на севере. Нажми «Играть» и победи пятерых монстров." },
		{ Id = "afk", Title = "Передышка", Text = "Побудь 1 минуту в АФК-зоне (кнопка АФК).", Kind = "Afk", Target = 60, Place = "Supply", Xp = 30, Credits = 40,
			Talk = "Хороший бой! Когда нужно отойти — жми «АФК»: на парящей платформе награды капают, пока тебя нет. Попробуй минутку." },
		{ Id = "learn", Title = "Первое очко навыка", Text = "Изучи навык в дереве навыков [K].", Kind = "Learn", Target = 1, Xp = 40, Credits = 60,
			Talk = "За уровни ты получаешь очки навыков. Открой дерево навыков [K] и изучи первый приём." },
		{ Id = "stat", Title = "Статус", Text = "Распредели 3 очка характеристик в окне Статус [C].", Kind = "Stat", Target = 3, Xp = 40, Credits = 60,
			Talk = "Каждый уровень даёт 3 очка характеристик. Открой Статус [C] и вложи их: Сила, Ловкость, Живучесть или Восприятие." },
		{ Id = "loot", Title = "Добыча", Text = "Подбери 3 предмета с монстров (удерживай E).", Kind = "Loot", Target = 3, Place = "Gates", Xp = 50, Credits = 80,
			Talk = "Монстры роняют оружие и броню. Луч над предметом показывает редкость. Подходи и удерживай E." },
		{ Id = "craft", Title = "Первая заточка", Text = "Заточи предмет в Кузнице (Фабрикатор).", Kind = "Enhance", Target = 1, Place = "Forge", Xp = 60, Credits = 150,
			Talk = "Ненужные предметы разбирай на нано-ядра, а лучшие — затачивай. Кузница — в Фабрикаторе на северо-востоке." },
		{ Id = "boss", Title = "Первый босс", Text = "Закрой первые Врата ранга E: победи их босса.", Kind = "Boss", Target = 1, Place = "Gates", Xp = 80, Credits = 150, Artifact = "Reactor",
			Talk = "В конце каждых Врат — арена босса. Пройди волны и покажи ему, на что способен твой класс." },
		{ Id = "room7", Title = "Глубже", Text = "Закрой Врата «Криолаборатория».", Kind = "Room", Target = 7, Place = "Gates", Xp = 90, Credits = 180,
			Talk = "Следующие Врата — Криолаборатория. Там холодно и стреляют издалека." },
		{ Id = "skills5", Title = "Сборка", Text = "Вложи 5 очков в дерево навыков.", Kind = "Learn", Target = 5, Xp = 90, Credits = 180,
			Talk = "Собери свою сборку: вложи пять очков в навыки." },
		{ Id = "level10", Title = "Оператор", Text = "Достигни 10-го уровня.", Kind = "Level", Target = 10, Xp = 100, Credits = 220,
			Talk = "Звание Оператора — на 10-м уровне. Продолжай!" },
		{ Id = "room10", Title = "Ранг D", Text = "Закрой Врата «Плавильный реактор».", Kind = "Room", Target = 10, Place = "Gates", Xp = 120, Credits = 300,
			Talk = "Ранг D открыт. Плавильный реактор — первые серьёзные Врата." },
		{ Id = "craft3", Title = "Арсенал", Text = "Сделай 5 успешных заточек в Кузнице.", Kind = "Enhance", Target = 5, Place = "Forge", Xp = 120, Credits = 300,
			Talk = "Сильное снаряжение — главный источник силы. Заточи своё оружие и броню ещё пять раз." },
		{ Id = "room15", Title = "Ядро Нексуса", Text = "Закрой Врата «Ядро Нексуса».", Kind = "Room", Target = 15, Place = "Gates", Xp = 160, Credits = 500,
			Talk = "Последние Врата ранга D — Ядро Нексуса. Возьми группу, если тяжело." },
		{ Id = "level30", Title = "Страж", Text = "Достигни 30-го уровня.", Kind = "Level", Target = 30, Xp = 200, Credits = 800,
			Talk = "Страж Цитадели — 30-й уровень. Ты почти легенда." },
	},
	Done = "Все задания Наставника выполнены. Ежедневные задания — у Смотрителя Врат.",
	Ready = "Задание выполнено! Вернись к Наставнику.",
	ReadyTalk = "Отлично, задание выполнено! Держи награду — и сразу дам следующее.",
	Texts = { Accept = "Принять", Claim = "Получить награду", Later = "Позже", Close = "Закрыть", Reward = "Награда: %s XP, %s кр." },
}
Config.QuestById = {}
for index, q in ipairs(Config.Quests.Story) do
	q.Index = index
	Config.QuestById[q.Id] = q
end

---------------------------------------------------------------------
-- VISUAL: dungeon look
---------------------------------------------------------------------

Config.DungeonLayout = {
	Origin = Vector3.new(0, 0, -1600), -- far from the hub: never visible from it
	RoomSizeMin = 46,
	RoomSizeMax = 56,
	BossRoomScale = 1.7, -- boss room side = RoomSizeMax x this
	WallHeight = 16,
	WallThickness = 4,
	TileSize = 6,
	DoorWidth = 14,
	DoorHeight = 12,
	CorridorLength = 20,
	MerlonSize = 2,
	MaxPartsPerRoom = 220, -- design budget of one room
	LampRows = 2, -- ceiling light rows per room (warm downlights)
	MonitorsPerWall = 2,
	Ceiling = true, -- closed halls: industrial half-dark under warm lamps

	-- Nano-factory: one biome per 5 rooms. Walls (StoneA/B) are lighter
	-- than the floor (Floor/FloorB) so edges read at a glance; Metal =
	-- pipes / frames, Accent = thin neon lines, Light = lamp color, Glow =
	-- the biome's "hot" color (molten channel, cryo tanks, data cores).
	-- Atmosphere / Lighting tint the haze and the ambient per biome.
	-- WallMaterial / FloorMaterial / PanelMaterial = the biome's surfaces;
	-- FloorVariant = AI MaterialVariant of the gate maps (MaterialService,
	-- falls back to FloorMaterial), Landmark = AI model (GameAssets/Props);
	-- Decor = its side-wall set (Assembly: conveyor, Cryo: cryo tanks and
	-- frost, Smelter: molten channel under grating, Nexus: server racks
	-- and data pillars).
	Biomes = {
		{ Name = "Сборочный цех", Theme = "Assembly", FloorVariant = nil, Landmark = "Landmark_Assembly", WallMaterial = Enum.Material.Concrete, FloorMaterial = Enum.Material.DiamondPlate, PanelMaterial = Enum.Material.Metal, Decor = "Assembly",
			StoneA = Color3.fromRGB(128, 130, 138), StoneB = Color3.fromRGB(108, 110, 118), Floor = Color3.fromRGB(62, 64, 70), FloorB = Color3.fromRGB(52, 54, 60),
			Metal = Color3.fromRGB(70, 74, 84), Accent = Color3.fromRGB(255, 190, 60), Light = Color3.fromRGB(255, 222, 180), Glow = Color3.fromRGB(255, 170, 50),
			Atmosphere = { Color = Color3.fromRGB(140, 130, 115), Decay = Color3.fromRGB(80, 70, 60) },
			Lighting = { Ambient = Color3.fromRGB(92, 88, 82), OutdoorAmbient = Color3.fromRGB(80, 78, 76) } },
		{ Name = "Криолаборатория", Theme = "Cryo", FloorVariant = "GateCryoFloor", Landmark = "Landmark_Cryo", WallMaterial = Enum.Material.SmoothPlastic, FloorMaterial = Enum.Material.SmoothPlastic, PanelMaterial = Enum.Material.Glass, Decor = "Cryo",
			StoneA = Color3.fromRGB(176, 196, 214), StoneB = Color3.fromRGB(150, 172, 192), Floor = Color3.fromRGB(64, 78, 96), FloorB = Color3.fromRGB(54, 66, 84),
			Metal = Color3.fromRGB(90, 104, 122), Accent = Color3.fromRGB(46, 230, 255), Light = Color3.fromRGB(220, 240, 255), Glow = Color3.fromRGB(120, 230, 255),
			Atmosphere = { Color = Color3.fromRGB(150, 180, 205), Decay = Color3.fromRGB(80, 105, 135) },
			Lighting = { Ambient = Color3.fromRGB(84, 92, 104), OutdoorAmbient = Color3.fromRGB(80, 88, 100) } },
		{ Name = "Плавильный реактор", Theme = "Smelter", FloorVariant = "GateSmelterFloor", Landmark = "Landmark_Smelter", WallMaterial = Enum.Material.Metal, FloorMaterial = Enum.Material.DiamondPlate, PanelMaterial = Enum.Material.Metal, Decor = "Smelter",
			StoneA = Color3.fromRGB(122, 104, 96), StoneB = Color3.fromRGB(102, 86, 80), Floor = Color3.fromRGB(56, 46, 44), FloorB = Color3.fromRGB(46, 38, 36),
			Metal = Color3.fromRGB(70, 60, 58), Accent = Color3.fromRGB(255, 120, 40), Light = Color3.fromRGB(255, 200, 150), Glow = Color3.fromRGB(255, 110, 30),
			Atmosphere = { Color = Color3.fromRGB(170, 120, 95), Decay = Color3.fromRGB(110, 60, 40) },
			Lighting = { Ambient = Color3.fromRGB(100, 82, 74), OutdoorAmbient = Color3.fromRGB(88, 74, 68) } },
		{ Name = "Ядро Нексуса", Theme = "Nexus", FloorVariant = "GateNexusFloor", Landmark = "Landmark_Nexus", WallMaterial = Enum.Material.Foil, FloorMaterial = Enum.Material.SmoothPlastic, PanelMaterial = Enum.Material.Foil, Decor = "Nexus",
			StoneA = Color3.fromRGB(96, 92, 120), StoneB = Color3.fromRGB(80, 76, 104), Floor = Color3.fromRGB(40, 38, 56), FloorB = Color3.fromRGB(32, 30, 46),
			Metal = Color3.fromRGB(58, 54, 78), Accent = Color3.fromRGB(255, 61, 184), Light = Color3.fromRGB(230, 210, 255), Glow = Color3.fromRGB(46, 230, 255),
			Atmosphere = { Color = Color3.fromRGB(130, 115, 160), Decay = Color3.fromRGB(70, 55, 105) },
			Lighting = { Ambient = Color3.fromRGB(86, 80, 102), OutdoorAmbient = Color3.fromRGB(78, 72, 96) } },
		{ Name = "Заражённый сектор", Theme = "Infected", FloorVariant = "GateInfectedFloor", Landmark = "Landmark_Infected", WallMaterial = Enum.Material.CorrodedMetal, FloorMaterial = Enum.Material.Mud, PanelMaterial = Enum.Material.Metal, Decor = "Infected",
			StoneA = Color3.fromRGB(86, 96, 82), StoneB = Color3.fromRGB(70, 80, 68), Floor = Color3.fromRGB(46, 54, 42), FloorB = Color3.fromRGB(38, 46, 36),
			Metal = Color3.fromRGB(62, 70, 60), Accent = Color3.fromRGB(120, 255, 90), Light = Color3.fromRGB(210, 255, 200), Glow = Color3.fromRGB(120, 255, 90),
			Atmosphere = { Color = Color3.fromRGB(120, 150, 100), Decay = Color3.fromRGB(60, 90, 50) },
			Lighting = { Ambient = Color3.fromRGB(80, 94, 76), OutdoorAmbient = Color3.fromRGB(74, 88, 70) } },
		-- sheet 07: rank C Crystal Caverns, rank S Orbital AI Core
		{ Name = "Кристальные пещеры", Theme = "Crystal", WallMaterial = Enum.Material.Slate, FloorMaterial = Enum.Material.Slate, PanelMaterial = Enum.Material.Rock, Decor = "Crystal",
			StoneA = Color3.fromRGB(70, 74, 96), StoneB = Color3.fromRGB(58, 60, 82), Floor = Color3.fromRGB(56, 60, 78), FloorB = Color3.fromRGB(46, 48, 66),
			Metal = Color3.fromRGB(66, 68, 86), Accent = Color3.fromRGB(80, 220, 255), Light = Color3.fromRGB(190, 220, 255), Glow = Color3.fromRGB(170, 110, 255),
			Atmosphere = { Color = Color3.fromRGB(110, 110, 170), Decay = Color3.fromRGB(60, 50, 110) },
			Lighting = { Ambient = Color3.fromRGB(82, 84, 112), OutdoorAmbient = Color3.fromRGB(78, 80, 108) } },
		{ Name = "Орбитальное ИИ-ядро", Theme = "Orbital", WallMaterial = Enum.Material.Metal, FloorMaterial = Enum.Material.SmoothPlastic, PanelMaterial = Enum.Material.Foil, Decor = "Orbital",
			StoneA = Color3.fromRGB(86, 82, 110), StoneB = Color3.fromRGB(70, 66, 96), Floor = Color3.fromRGB(48, 44, 66), FloorB = Color3.fromRGB(38, 34, 54),
			Metal = Color3.fromRGB(62, 58, 84), Accent = Color3.fromRGB(196, 110, 255), Light = Color3.fromRGB(230, 210, 255), Glow = Color3.fromRGB(255, 61, 184),
			Atmosphere = { Color = Color3.fromRGB(130, 100, 180), Decay = Color3.fromRGB(70, 40, 120) },
			Lighting = { Ambient = Color3.fromRGB(90, 80, 116), OutdoorAmbient = Color3.fromRGB(84, 74, 110) } },
		-- Red Gates: the same dungeon in red light (client Zone, theme "Red")
		{ Name = "Красные Врата", Theme = "Red", Decor = "Assembly",
			StoneA = Color3.fromRGB(110, 70, 70), StoneB = Color3.fromRGB(90, 60, 60), Floor = Color3.fromRGB(50, 34, 34), FloorB = Color3.fromRGB(40, 28, 28),
			Metal = Color3.fromRGB(70, 50, 50), Accent = Color3.fromRGB(255, 50, 60), Light = Color3.fromRGB(255, 120, 110), Glow = Color3.fromRGB(255, 50, 60),
			Atmosphere = { Color = Color3.fromRGB(170, 60, 60), Decay = Color3.fromRGB(110, 20, 30) },
			Lighting = { Ambient = Color3.fromRGB(120, 60, 60), OutdoorAmbient = Color3.fromRGB(110, 54, 54) } },
	},
	BossBarrierColor = Color3.fromRGB(255, 61, 184),

	Texts = {
		Enemies = "%d/%d врагов",
		Stage = "Этап %d",
		Recommended = "Рекомендовано: %s",
		Boss = "БИТВА С БОССОМ",
		Cleared = "Пройдено!",
		Entrance = "ЭТАП %d",
		RunDied = "Ты пал в бою",
		RunLeft = "Забег завершён",
		RunWon = "Подземелье пройдено!",
		RunSummary = "Дошёл до этапа %d  •  получено %s кредитов  •  рекорд %d",
		NewRecord = "Новый рекорд этапа!",
	},
}

-- Mob presentation shared by every kind (the kinds: Config.Mobs).
Config.MobLooks = {
	BossScale = 3, -- bosses = Height x this: ~18 studs, 3-4x the player
	KindsPerBiome = 3,
	-- HP bar above a mob, sized in studs. Normal mobs: shown only after the
	-- first hit, drawn in depth (a nearer bar hides a farther one) and only
	-- within MaxDistance; bosses: always, on top, with the name.
	HealthBar = { MaxDistance = 35, BossMaxDistance = 80, Width = 3.6, Height = 0.6 },
}

---------------------------------------------------------------------
-- VISUAL: HUD
---------------------------------------------------------------------

Config.Hud = {
	TopLeftReserved = Vector2.new(320, 60), -- never put UI here (Roblox buttons)
	ObjectiveSeconds = 0, -- the centre hint shows this long when the goal changes (0 = off: less text)
	Objectives = {
		Hub = "Открой Врата!",
		Quest = "Новая цель: %s",
		Fight = "Уничтожь врагов!",
		Cleared = "Иди дальше!",
		Done = "Улучшай снаряжение и бери Врата выше",
	},
	ToastSeconds = 4,
	ShakeCrit = { Amplitude = 0.25, Seconds = 0.15 },
	ShakeBoss = { Amplitude = 0.8, Seconds = 0.5 },
	DamageHint = "Твой урон %s  •  этап %d: нужно %s", -- HUD plate in the dungeon: the room you stand in or your next record room
	BackKey = Enum.KeyCode.B,
	MobileScaleWidth = 1100, -- UIScale = min(1, viewportWidth / this)
}

-- Interface in the reference style: dark graphite panels with cut corners,
-- thin gold lines, monochrome line icons (ui/Icons), dense bold font.
-- No bright tiles, no emoji. Sizes are for a 1280x720 screen; the HUD is
-- scaled down on small screens (Hud.MobileScaleWidth).
Config.Ui = {
	Cut = 10, -- corner cut of panels (px)
	CutSmall = 6,
	Border = 1.5, -- thin gold line
	PanelTransparency = 0.12, -- HUD panels are slightly see-through
	WindowTransparency = 0.04,
	-- Top-left: profile under the Roblox buttons, the icon bar under it.
	Profile = { Width = 330, Height = 90, Avatar = 64 }, -- round avatar, Ур. pill, gate rank pill (sheet 02)
	-- Icon bar: Id = window, Key = hotkey (shown on the button; hidden on touch).
	Bar = {
		{ Id = "Inventory", Icon = "bag", Label = "Инвентарь", Key = Enum.KeyCode.G },
		{ Id = "Status", Icon = "user", Label = "Статус", Key = Enum.KeyCode.C },
		{ Id = "Skills", Icon = "skills", Label = "Навыки", Key = Enum.KeyCode.K },
		{ Id = "Quests", Icon = "quest", Label = "Задания", Key = Enum.KeyCode.J },
		{ Id = "Shop", Icon = "gem", Label = "Магазин", Key = Enum.KeyCode.M },
		{ Id = "Teleport", Icon = "map", Label = "Телепорт", Key = Enum.KeyCode.T },
		{ Id = "Afk", Icon = "moon", Label = "АФК-зона", Key = Enum.KeyCode.Z },
		{ Id = "Settings", Icon = "gear", Label = "Настройки" },
	},
	BarButton = 44,
	-- the vertical panel under the profile (sheet 02): rows icon + name + [key]
	Nav = { Width = 44, Height = 44, Gap = 6, IconOnly = true }, -- icons only, the key in the corner (less text)
	TrackerTop = 62, -- the quest tracker on the right, under the wallet
	TrackerRows = 1, -- only the main quest on screen; daily ones are in the Задания window
	HealthColor = Color3.fromRGB(74, 206, 96), -- the HP bar (sheet 02)
	-- bottom right: the attack button and the skills on an arc around it
	-- (offsets of the slot centres from the attack button's centre)
	Actions = {
		Width = 300, Height = 250, Attack = 96,
		Slots = { Q = { -116, 4 }, E = { -94, -80 }, R = { -14, -116 }, Dash = { -200, 34 }, Block = { -186, -52 } },
	},
	-- Bottom center: HP and the ability slots (Q / E / R / dash).
	AbilitySlots = {
		{ Slot = "Q", Key = Enum.KeyCode.Q },
		{ Slot = "E", Key = Enum.KeyCode.E },
		{ Slot = "R", Key = Enum.KeyCode.R },
		{ Slot = "Dash", Key = Enum.KeyCode.LeftShift, Label = "Shift", Icon = "dash" },
		{ Slot = "Block", Key = Enum.KeyCode.F, Label = "F", Icon = "shield", Class = "Blade" }, -- hold
	},
	AbilitySize = 62,
	HealthWidth = 420,
	-- Bottom right: the big gold button. In the hub it opens the Gates
	-- window (modes), in the dungeon it brings you back to the hub.
	Play = { Text = "ИГРАТЬ", Back = "В ХАБ", BackKey = Enum.KeyCode.B },
	Modes = {
		{ Id = "Dungeon", Name = "Врата", Text = "Ранги E → S: локации, волны, боссы", Icon = "gate" },
		{ Id = "Bosses", Name = "Испытание боссов", Text = "Скоро", Icon = "skull", Locked = true },
		{ Id = "Raid", Name = "Рейд Нексуса", Text = "Скоро · группы до 4 игроков", Icon = "crown", Locked = true },
	},
	Texts = {
		NoClass = "Без класса",
		Quest = "ЗАДАНИЕ",
		QuestsTitle = "Задания", -- the tracker header: "ЗАДАНИЯ (done/total)" (sheet 02)
		Daily = "Ежедневное",
		NoQuest = "Поговори с Наставником в атриуме",
		Gates = "ВРАТА",
		GatesSub = "Выбери режим",
		Enter = "Войти",
		Locked = "Закрыто",
		CreditsName = "кредитов",
	},
}

-- Ranks by level (shown under the name in the profile).
Config.Ranks = {
	{ Level = 1, Name = "Новобранец" },
	{ Level = 20, Name = "Оператор" },
	{ Level = 55, Name = "Страж" },
	{ Level = 90, Name = "Командор" },
	{ Level = 140, Name = "Легенда Нексуса" },
}

function Config.RankFor(level: number)
	local rank = Config.Ranks[1]
	for _, r in ipairs(Config.Ranks) do
		if level >= r.Level then
			rank = r
		end
	end
	return rank
end

-- Sounds. Only built-in rbxasset:// files that ship with the Roblox
-- client are used (the classic sword / victory / ping sounds, pitched); empty slots are TODO: put your own rbxassetid://
-- there when you have uploaded sounds (never guess IDs).
Config.Sounds = {
	Click = "rbxasset://sounds/electronicpingshort.wav",
	Pickup = "rbxasset://sounds/electronicpingshort.wav",
	RareDrop = "rbxasset://sounds/victory.wav", -- legendary+ drop (pitched up for mythic / secret)
	Swing = "rbxasset://sounds/swordslash.wav",
	Hammer = "rbxasset://sounds/swordlunge.wav", -- forge hammer strike (played low)
	Forged = "rbxasset://sounds/victory.wav",
	Unsheath = "rbxasset://sounds/unsheath.wav",
	Music = "", -- TODO: your uploaded background music (rbxassetid://...)
	-- fight (built-in engine sounds, checked in Studio; replace with your own ids)
	Hit = "rbxasset://sounds/metal.ogg", -- a hit on a robot
	HeavyHit = "rbxasset://sounds/collide.wav", -- 3rd combo hit / finisher / ability, on top of Hit
	Blocked = "rbxasset://sounds/flashbulb.wav", -- energy shield of a shield bearer
	MobDeath = "rbxasset://sounds/glassbreak.wav", -- a robot breaks apart
	GunShot = "rbxasset://sounds/paintball.wav", -- Стрелок's plasma shot (played pitched up)
	Explosion = "rbxasset://sounds/impact_explosion_03.mp3", -- area abilities, boss slam
	Hurt = "rbxasset://sounds/hit.wav", -- the player takes a hit
	Buy = "rbxasset://sounds/electronicpingshort.wav",
	Barrier = "rbxasset://sounds/swordlunge.wav", -- a section's way opens (played low)
	Portal = "", -- TODO: portal whoosh
	BossDeath = "rbxasset://sounds/impact_explosion_03.mp3",
	BossLand = "rbxasset://sounds/collide.wav", -- the boss lands in the arena (played low)
	BossRoar = "", -- TODO: your roar (rbxassetid://...); empty = BossLand only
	Ui = "", -- TODO: button click
}

return Config
