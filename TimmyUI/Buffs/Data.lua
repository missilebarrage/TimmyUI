-- Buffs: what the game's classes give each other, and the consumable rules the checks need.
-- Spell IDs are WoW Forever's (wago tables, build 1.60.1.71091): every rank, and the group
-- versions (Prayer of Fortitude, Arcane Brilliance...). A buff's aura has the spell's own ID.
-- Buffs are also matched by name, which catches ranks and same-name copies cast by NPCs; the
-- names come from the game, so this works in every client language.
local _, ns = ...

local Data = {}
ns.BuffData = Data

-- Classes that use mana (Arcane Intellect, Divine Spirit and Blessing of Wisdom help them).
Data.MANA = {
	MAGE = true,
	PRIEST = true,
	WARLOCK = true,
	DRUID = true,
	PALADIN = true,
	SHAMAN = true,
	HUNTER = true,
}

-- The class buffs, in the order the lists show them. `key` is part of saved presets and
-- export strings: never change one. `class` gives it, from `level`; `party`: only to the
-- giver's own party (in a raid, their subgroup); `default`: who expects it unless a preset
-- says otherwise ("all", "mana" for mana users, nil for nobody).
Data.PARTY = {
	{
		key = "intellect",
		class = "MAGE",
		level = 1,
		default = "mana",
		ids = { 1459, 1460, 1461, 10156, 10157, 23028 },
	},
	{
		key = "fortitude",
		class = "PRIEST",
		level = 1,
		default = "all",
		ids = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564 },
	},
	{
		key = "spirit",
		class = "PRIEST",
		level = 30,
		default = "mana",
		ids = { 14752, 14818, 14819, 27841, 27681 },
	},
	{
		key = "wild",
		class = "DRUID",
		level = 1,
		default = "all",
		ids = { 1126, 5232, 6756, 5234, 8907, 9884, 9885, 21849, 21850 },
	},
	{ key = "shadow", class = "PRIEST", level = 30, ids = { 976, 10957, 10958, 27683 } },
	{ key = "thorns", class = "DRUID", level = 6, ids = { 467, 782, 1075, 8914, 9756, 9910 } },
	{
		key = "battleShout",
		class = "WARRIOR",
		level = 1,
		party = true,
		ids = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 },
	},
	{
		key = "trueshot",
		class = "HUNTER",
		level = 25,
		party = true,
		ids = { 1299346, 1299348, 19506, 20905, 20906 },
	},
	{ key = "bloodPact", class = "WARLOCK", level = 4, party = true, ids = { 6307, 7804, 7805, 11766, 11767 } },
	{ key = "moonkin", class = "DRUID", level = 40, party = true, ids = { 24907 } },
	{ key = "pack", class = "DRUID", level = 40, party = true, ids = { 24932 } },
	{ key = "amplify", class = "MAGE", level = 18, ids = { 1008, 8455, 10169, 10170 } },
	{ key = "dampen", class = "MAGE", level = 12, ids = { 604, 8450, 8451, 10173, 10174 } },
}
Data.BY_KEY = {}
for _, buff in ipairs(Data.PARTY) do
	Data.BY_KEY[buff.key] = buff
end

-- Paladin blessings: one on you per paladin, each of another kind (a blessing replaces the
-- same paladin's other one). Salvation, Light and Sanctuary don't exist in Forever.
Data.BLESSINGS = {
	kings = { level = 20, ids = { 20217, 25898 } },
	wisdom = { level = 14, ids = { 19742, 19850, 19852, 19853, 19854, 25290, 25894, 25918 } },
	might = { level = 4, ids = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916 } },
}
Data.BLESSING_ORDER = { "kings", "wisdom", "might" }
-- The blessings each class wants unless a preset says otherwise, the most wanted first. Might
-- is melee attack power only, so it suits warriors and rogues.
local MELEE_BLESSINGS = { "kings", "might" }
local OTHER_BLESSINGS = { "kings", "wisdom" }
Data.BLESSING_DEFAULTS = { WARRIOR = MELEE_BLESSINGS, ROGUE = MELEE_BLESSINGS }

-- Items whose buff isn't their own spell, nor food's Well Fed: item ID -> buff spell IDs.
-- Dirge's Kickin' Chimaerok Chops eats as plain "Food" and gives "Increased Stamina".
Data.ITEM_BUFFS = { [21023] = { 25661 } }

-- Scrolls that stand in for a class buff: item ID -> the class buff's key. A scroll of a stat
-- doesn't stack with the class buff of that stat, and a weaker one can't replace a stronger one
-- (seen in game: no Scroll of Spirit IV over Divine Spirit), so it's needed only without that
-- buff. Ranks aren't compared: every Divine Spirit beats every Scroll of Spirit, and the other
-- class buffs lose only at low ranks (Arcane Intellect +15 from a mage below level 42 against a
-- Scroll of Intellect IV's +16; Fortitude +10 below level 24 against +12 or +16). Elixirs stack
-- with them, and Scrolls of Strength, Agility and Protection have no such buff.
-- tools/buff_templates.py checks this against the game's tables: each is a scroll that raises
-- only that stat, and every such scroll is here.
Data.STAND_INS = {
	[955] = "intellect", -- Scroll of Intellect I-IV
	[2290] = "intellect",
	[4419] = "intellect",
	[10308] = "intellect",
	[1181] = "spirit", -- Scroll of Spirit I-IV
	[1712] = "spirit",
	[4424] = "spirit",
	[10306] = "spirit",
	[1180] = "fortitude", -- Scroll of Stamina I-IV
	[1711] = "fortitude",
	[4422] = "fortitude",
	[10307] = "fortitude",
}

-- Food and drink: each has its own "Nutritious Food" or "Nutritious Drink" spell (some older
-- foods plain "Food"), which gives one of 30 "Well Fed" buffs (one per stat) after eating. Known
-- by these names.
Data.FOOD_SPELLS = { 1249513, 1249906, 1131 }
Data.WELL_FED = 1249520

-- What weapon enhancements put on a weapon, item ID -> enchant ID: oils and stones a temporary
-- enchant, imbues (poisons, Spellstones, Firestones, mage scrolls) one of their own beside it.
-- And the weapons those that take only some go on, item ID -> a bit per weapon subclass (a mage's
-- imbue scroll: staves; a weightstone: blunt weapons). And a shaman's weapon spells (Windfury
-- Weapon...: imbues in Forever, beside an oil), spell ID -> enchant ID. Filled by WeaponItems.lua
-- (generated from the game's tables).
Data.WEAPON_ENCHANTS = {}
Data.WEAPON_IMBUES = {}
Data.WEAPON_TYPES = {}
Data.WEAPON_SPELLS = {}

-- Presets ready to copy, by class (phase 2: default presets from the class guides).
-- Each: { name = text, class = "MAGE", preset = { party, blessings, entries } }.
Data.TEMPLATES = {}

local names = setmetatable({}, { __mode = "k" }) -- ids table -> set of names

--- The names of spells `ids` (the client's language), as a set.
---@param ids integer[]
---@return table<string, boolean>
function Data.Names(ids)
	local set = names[ids]
	if not set then
		set = {}
		for _, id in ipairs(ids) do
			local name = ns.SpellName(id)
			if name then
				set[name] = true
			end
		end
		names[ids] = set
	end
	return set
end

--- Whether class `class` (a class file name) expects class buff `key` by default.
function Data.Default(key, class)
	local buff = Data.BY_KEY[key]
	if not buff or not buff.default then
		return false
	end
	if buff.default == "mana" then
		return Data.MANA[class] == true
	end
	return true
end

--- The blessings class `class` wants by default, the most wanted first (a new list).
function Data.DefaultBlessings(class)
	local list = {}
	for i, kind in ipairs(Data.BLESSING_DEFAULTS[class] or OTHER_BLESSINGS) do
		list[i] = kind
	end
	return list
end

local foodNames

--- Whether `name` is the name of an item spell that gives Well Fed.
function Data.IsFoodSpell(name)
	if not foodNames then
		foodNames = {}
		for _, id in ipairs(Data.FOOD_SPELLS) do
			local food = ns.SpellName(id)
			if food then
				foodNames[food] = true
			end
		end
	end
	return name ~= nil and foodNames[name] == true
end

--- The name of the Well Fed buffs, or nil.
function Data.WellFedName()
	return ns.SpellName(Data.WELL_FED)
end
