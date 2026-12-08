-- Buffs: built-in presets to start from (Buffs > Lists > New), two per class and spec: Raid, with
-- what the spec's guides recommend, and Dungeon, the cheaper core of it: food, the weapon
-- enhancement, one main elixir and the class's own buffs (and a mage's scrolls). The base is
-- Wowhead's WoW: Forever "Enchants & Consumables" pages (read 2026-11-29), checked against Method's
-- Forever class guides and Warcraft Tavern's (read the same day): what those add is named where it's
-- used. Where a spec's pages only cover leveling, the level-60 picks are taken from them and the
-- rest from the same role's fullest guide (named in a comment). An entry with several items takes
-- any of them (a guide's best and its alternatives). Combat potions and runes aren't buffs: they
-- are the lists' potions (POTIONS below), which only have to be in your bags; explosives are left
-- out. A list made from one of these is the player's own: changing it
-- doesn't change these. tools/buff_templates.py checks every item and spell against the game's own
-- tables.
local _, ns = ...
local Data = ns.BuffData

local CLASS_NAMES = {
	WARRIOR = "Warrior",
	PALADIN = "Paladin",
	HUNTER = "Hunter",
	ROGUE = "Rogue",
	PRIEST = "Priest",
	SHAMAN = "Shaman",
	MAGE = "Mage",
	WARLOCK = "Warlock",
	DRUID = "Druid",
}

-- Entries. Several IDs: any of them counts, and a click uses the first one in your bags.
local function Item(...)
	return { kind = "item", ids = { ... } }
end

local function Weapon(slot, ...)
	return { kind = "weapon", slot = slot, ids = { ... } }
end

local function Buff(...)
	return { kind = "spell", ids = { ... } }
end

local function Potion(...)
	return { kind = "potion", ids = { ... } }
end

local POTIONS -- [class][spec] (or [class]: every spec's) = { Dungeon = { ... }, Raid = { ... } }

-- Adds a template for `spec` ("Arcane"): `kind` "Dungeon" or "Raid", `party` the class buffs it
-- expects beyond the class defaults (nil: none), `blessings` (nil: the class defaults).
local function Add(class, spec, kind, entries, party, blessings)
	local potions = POTIONS[class]
	potions = (potions[spec] or potions)[kind]
	Data.TEMPLATES[#Data.TEMPLATES + 1] = {
		class = class,
		label = spec .. ": " .. kind,
		name = spec .. " " .. CLASS_NAMES[class] .. ": " .. kind,
		preset = { party = party or {}, blessings = blessings, entries = entries, potions = potions },
	}
end

------------------------------------------------------------------------------
-- What the guides use

-- Food (any Well Fed food counts; a click eats the first one you carry).
local SPELL_FOOD = Item(13935, 13933, 13931) -- Baked Salmon, Lobster Stew, Nightfin Soup
-- Sage's Tea, Sunrise Omelette, Nightfin Soup, Wicked Smoothie, Peace Tea
local HEALER_FOOD = Item(249870, 238639, 13931, 249876, 249865)
local TANK_FOOD = Item(250068, 250071, 250070) -- Savory Turtle Stew, Steaming Stag Steak, Bear Bruscitti
local WARRIOR_FOOD = Item(20452, 13934) -- Smoked Desert Dumplings, Mightfish Steak
local ROGUE_FOOD = Item(13928, 238638, 250072) -- Grilled Squid, Filet o' Flank, Swiftstrike Steak
-- Poached Sunscale Salmon, Mightfish Steak (both +40 attack power), Filet o' Flank, Swiftstrike Steak
local HUNTER_FOOD = Item(13932, 13934, 238638, 250072)
-- Steaming Stag Steak, Swiftstrike Steak, Filet o' Flank, Poached Sunscale Salmon
local FERAL_FOOD = Item(250071, 250072, 238638, 13932)
local CHILI = Item(12217) -- Dragonbreath Chili: a buff of its own, beside Well Fed

-- Flasks. The Natural ones give +30 Stamina, and in Mount Hyjal, Hyjal Summit and the Barrow
-- Deeps 2% hit (Accuracy), crit (Aggression) or haste (Swiftness), or 2% less of your attacks
-- dodged or parried (Precision).
local SUPREME_POWER = Item(13512)
local WARLOCK_FLASK = Item(13512, 274274) -- Supreme Power, Natural Aggression
local HEALER_FLASK = Item(13511, 274274, 274276) -- Distilled Wisdom, Natural Aggression, Natural Swiftness
local PHYSICAL_FLASK = Item(274274, 274275) -- Natural Aggression, Natural Precision
local WARRIOR_FLASK = Item(274275, 274274) -- Natural Precision, Natural Aggression
local TITANS = Item(13510)

-- Elixirs
local ARCANE = Item(13454) -- Greater Arcane Elixir
local CRIT = Item(250337, 250338, 250348, 250351, 13452) -- Owl, Sages, Whale, Grizzly, Mongoose: cheapest
local FIRE_POWER = Item(6373)
local SHADOW_POWER = Item(9264)
local NATURE_POWER = Item(250343)
local MAGEBLOOD = Item(250341) -- Greater Mageblood Elixir
local FORTITUDE = Item(250335) -- Elixir of Greater Fortitude
local CLERIC = Item(250333) -- Greater Cleric's Elixir
local HEALER_CRIT = Item(250348, 250337, 250338) -- Whale, Owl, Sages
local PHALANX = Item(250329)
local DEFENSE = Item(250329, 250335) -- Phalanx or Greater Fortitude (they don't stack)
local MONGOOSE = Item(13452)
local AGILITY = Item(13452, 250328) -- Elixir of the Mongoose or of Cunning
local HUNTER_AGILITY = Item(250328, 13452) -- Elixir of Cunning (Agility and Intellect) or the Mongoose
local FEROCITY = Item(250350)
local STRENGTH = Item(12451, 9206) -- Juju Power, Elixir of Greater Strength
local FERAL_STRENGTH = Item(250351, 12451, 9206) -- Elixir of the Grizzly, Juju Power, Greater Strength
local ATTACK_POWER = Item(12460, 12820) -- Juju Might, Winterfall Firewater
local GRIZZLY = Item(250351, 9187) -- Elixir of the Grizzly, Elixir of Greater Agility
local GREATER_INTELLECT = Item(9179)
local GREATER_SPIRIT = Item(250347)
local HOLY_POWER = Item(21546)
local GIFT_OF_ARTHAS = Item(9088)

-- Blasted Lands buffs (one at a time), alcohol, scrolls
local MELEE_ZANZA = Item(8410, 8412) -- R.O.I.D.S., Ground Scorpok Assay
local AGILITY_ZANZA = Item(8412) -- Ground Scorpok Assay
local CASTER_ZANZA = Item(8423) -- Cerebral Cortex Compound
local HEALER_ZANZA = Item(8424, 8423) -- Gizzard Gum, Cerebral Cortex Compound
local TANK_ZANZA = Item(8411, 8410) -- Lung Juice Cocktail, R.O.I.D.S.
local RUM = Item(21151, 18269) -- Rumsey Rum Black Label, Gordok Green Grog
local KREEG = Item(18284, 18269) -- Kreeg's Stout Beatdown, Gordok Green Grog
local ARMOR_SCROLL = Item(10305) -- Scroll of Protection IV
local SPIRIT_SCROLL = Item(10306) -- Scroll of Spirit IV: counts only without Divine Spirit
local CAT_FAMILIAR = Item(277493) -- Scroll of Cat Familiar

-- Weapon enhancements: oils and stones, and Forever's imbues beside them.
local function SpellOil(slot)
	return Weapon(slot or "main", 20749, 20750) -- Brilliant Wizard Oil, Wizard Oil
end
local function ManaOil()
	return Weapon("main", 20748, 20747) -- Brilliant Mana Oil, Lesser Mana Oil
end
-- Brilliant Mana Oil or Brilliant Wizard Oil (the guides differ for healers), `wizard` first.
local function HealerOil(wizard)
	if wizard then
		return Weapon("main", 20749, 20748, 20747)
	end
	return Weapon("main", 20748, 20747, 20749)
end
local function Stone(slot)
	return Weapon(slot, 18262, 12404, 12643) -- Elemental, Dense Sharpening Stone, Dense Weightstone
end
local function Poison(slot)
	if slot == "off" then
		return Weapon(slot, 20844, 8985, 8928, 8927) -- Deadly Poison V, IV, Instant Poison VI, V
	end
	return Weapon(slot, 8928, 8927, 20844, 8985)
end
local SPELLSTONE = Weapon("main", 13603, 13602) -- Major, Greater Spellstone
local FIRESTONE = Weapon("main", 13701, 13700) -- Major, Greater Firestone
local WARLOCK_STONE = Weapon("main", 13603, 13701, 13602, 13700)
-- Dense Weightstone, Dense Sharpening Stone, Frost Oil, Shadow Oil
local FERAL_WEAPON = Weapon("main", 12643, 12404, 3829, 3824)
-- Windfury Weapon, or Rockbiter Weapon: in Forever an imbue, so it sits beside the oil.
local WINDFURY = Buff(16362, 10486, 8235, 8232, 16316, 16315, 16314, 10399, 8019, 8018, 8017)

-- Potions and what's like them: a spec's from Method's Forever class guides (read 2026-12-08; it has
-- no Discipline Priest page: the Holy Priest's). Each row only has to be in your bags; its items are
-- alternatives, the best first (the next rank of a potion for the cheaper). Raid has the guide's
-- combat potion, Dungeon leaves it out where there's something cheaper to carry. Casters and
-- healers whose pages don't name them also get mana potions and runes, as the Balance, Holy Priest
-- and Retribution pages do (runes have their own cooldown, beside a potion's, shared with
-- healthstones); a mage's gems and a warlock's healthstones are the class's own.
local SPELLBLASTING = Potion(250937, 250936) -- Major, Superior Spellblasting Potion (+47, +33 spell damage)
local FRENZY = Potion(250943, 250942) -- Major, Superior Frenzy Potion (+80, +56 attack power)
local FRENZY_OR_SPELLS = Potion(250943, 250937, 250942, 250936) -- Frenzy or Spellblasting (the spec's build)
local MENDER = Potion(250949, 250948) -- Major, Superior Mender's Potion (+88, +62 healing)
local MANA = Potion(13444, 13443) -- Major, Superior Mana Potion
local RUNE = Potion(20520, 12662) -- Dark Rune, Demonic Rune
local GEM = Potion(8008, 8007, 5513) -- Mana Ruby, Citrine, Jade
local HEALING = Potion(13446, 3928) -- Major, Superior Healing Potion
local REJUVENATION = Potion(18253) -- Major Rejuvenation Potion
local RAGE = Potion(13442, 5633) -- Mighty Rage (and +60 Strength), Great Rage Potion
local FERAL_POTION = Potion(13442, 250943, 5633, 250942) -- Mighty Rage or Frenzy
local STONESHIELD = Potion(13455, 4623) -- Greater, Lesser Stoneshield Potion
local TEA = Potion(7676) -- Thistle Tea
local HEALTHSTONE = Potion(9421, 19012, 19013, 5510, 19010, 19011) -- Major, Greater Healthstone
local LIVING_ACTION = Potion(20008) -- Living Action Potion
local FREE_ACTION = Potion(5634) -- Free Action Potion
local BEAST_SLAYING = Potion(250955) -- Potion of Beast Slaying

local HEALER_POTIONS = { Dungeon = { MANA, RUNE }, Raid = { MANA, RUNE } }
POTIONS = {
	MAGE = {
		Dungeon = { MANA, RUNE, GEM, HEALING },
		Raid = { SPELLBLASTING, MANA, RUNE, GEM, HEALING },
	},
	DRUID = {
		Balance = { Dungeon = { MANA, RUNE }, Raid = { SPELLBLASTING, MANA, RUNE } },
		["Feral DPS"] = { Dungeon = { FERAL_POTION, TEA }, Raid = { FERAL_POTION, MANA, RUNE, TEA } },
		["Feral Tank"] = { Dungeon = { STONESHIELD, HEALTHSTONE }, Raid = { STONESHIELD, HEALTHSTONE } },
		Restoration = { Dungeon = { MANA, RUNE }, Raid = { MANA, MENDER, RUNE, REJUVENATION, LIVING_ACTION } },
	},
	HUNTER = { Dungeon = { FRENZY }, Raid = { FRENZY, BEAST_SLAYING } },
	PALADIN = {
		Holy = { Dungeon = { MANA, RUNE }, Raid = { MANA, MENDER, RUNE } },
		Protection = {
			Dungeon = { STONESHIELD, MANA, HEALING },
			Raid = { STONESHIELD, SPELLBLASTING, MANA, RUNE, HEALING, FREE_ACTION },
		},
		Retribution = { Dungeon = { MANA, RUNE }, Raid = { FRENZY_OR_SPELLS, MANA, RUNE } },
	},
	PRIEST = {
		Discipline = HEALER_POTIONS,
		Holy = HEALER_POTIONS,
		Shadow = { Dungeon = { MANA, RUNE }, Raid = { SPELLBLASTING, MANA, RUNE } },
	},
	ROGUE = { Dungeon = { TEA, HEALING }, Raid = { FRENZY, TEA, HEALING } },
	SHAMAN = {
		Elemental = { Dungeon = { MANA, RUNE }, Raid = { SPELLBLASTING, MANA, RUNE } },
		Enhancement = { Dungeon = { FRENZY_OR_SPELLS }, Raid = { FRENZY_OR_SPELLS } },
		Restoration = { Dungeon = { MANA, RUNE }, Raid = { MENDER, MANA, RUNE } },
	},
	WARLOCK = {
		Dungeon = { RUNE, HEALTHSTONE },
		Raid = { SPELLBLASTING, RUNE, REJUVENATION, LIVING_ACTION, HEALTHSTONE },
	},
	WARRIOR = {
		Arms = { Dungeon = { RAGE }, Raid = { RAGE } },
		Fury = { Dungeon = { RAGE }, Raid = { RAGE } },
		Protection = { Dungeon = { STONESHIELD, HEALTHSTONE }, Raid = { STONESHIELD, HEALTHSTONE } },
	},
}

-- Class buffs on yourself (the first one you know is what a click casts).
local MAGE_ARMOR = Buff(22783, 22782, 6117, 10220, 10219, 7320, 7302, 7301, 7300, 168) -- any armor
local ICE_BARRIER = Buff(13033, 13032, 13031, 11426)
local INNER_FIRE = Buff(10952, 10951, 1006, 602, 7128, 588)
local SHADOWFORM = Buff(15473)
local DEMON_ARMOR = Buff(11735, 11734, 11733, 1086, 706, 696, 687) -- or Demon Skin
local SOUL_LINK = Buff(19028, 25228)
local HAWK = Buff(25296, 14322, 14321, 14320, 14319, 14318, 13165) -- Aspect of the Hawk
local LIGHTNING_SHIELD = Buff(10432, 10431, 8134, 945, 905, 325, 324)
local WATER_SHIELD = Buff(408510, 10432, 10431, 8134, 945, 905, 325, 324) -- or Lightning Shield
local RIGHTEOUS_FURY = Buff(25780)
local MOONKIN = Buff(24858)
local CAT_FORM = Buff(768)
local BEAR_FORM = Buff(9634, 5487) -- Dire Bear Form, Bear Form

-- A paladin's aura: any of them counts (every rank, by name); a click casts the first you know.
local AURAS = {
	devotion = { 10293, 10292, 1032, 10291, 643, 10290, 465 },
	retribution = { 10301, 10300, 10299, 10298, 7294 },
	concentration = { 19746 },
	resistance = { 19896, 19898, 19900 }, -- Shadow, Frost and Fire Resistance Aura
}
local function Aura(...)
	local ids = {}
	for _, kind in ipairs({ ... }) do
		for _, id in ipairs(AURAS[kind]) do
			ids[#ids + 1] = id
		end
	end
	return { kind = "spell", ids = ids }
end
local HEALER_AURA = Aura("devotion", "concentration", "retribution", "resistance")
local FRONT_AURA = Aura("retribution", "devotion", "concentration", "resistance")

local TANK = { thorns = true }
local MELEE = { battleShout = true }
local HUNTERS = { trueshot = true }
local MELEE_BLESSINGS = { "kings", "might" }
local HYBRID_BLESSINGS = { "kings", "might", "wisdom" }

------------------------------------------------------------------------------
-- Mage (Arcane and Fire: their raid tables; Frost: its level 60 picks and the same raid list;
-- Method's lists match). Mage scrolls (mage-only, 3 silver, an hour) in both: a Cat Familiar (+12
-- Intellect) and the spec's imbue beside the oil, which only takes a staff (with another weapon
-- it's left out). And Scrolls of Protection IV and Spirit IV (left out while a priest's Divine
-- Spirit is on you or in reach). Frost keeps Ice Barrier up (Method, Warcraft Tavern).

for _, spec in ipairs({
	{ "Arcane", Weapon("main", 277502, 277494), FIRE_POWER }, -- Imbue Precision (crit) or Accuracy (hit)
	{ "Fire", Weapon("main", 277500, 277497), FIRE_POWER }, -- Imbue Greater Flame, Imbue Flame
	{ "Frost", Weapon("main", 277501, 277485), nil, ICE_BARRIER }, -- Imbue Greater Frost, Imbue Frost
}) do
	local name, imbue, school, barrier = spec[1], spec[2], spec[3], spec[4]
	local dungeon = { SPELL_FOOD, SpellOil(), imbue, ARCANE, CAT_FAMILIAR, ARMOR_SCROLL, SPIRIT_SCROLL, MAGE_ARMOR }
	local raid = { SUPREME_POWER, SPELL_FOOD, SpellOil(), imbue, ARCANE, CRIT }
	if school then
		raid[#raid + 1] = school
	end
	for _, entry in ipairs({ MAGEBLOOD, FORTITUDE, ARMOR_SCROLL, CAT_FAMILIAR, SPIRIT_SCROLL, MAGE_ARMOR }) do
		raid[#raid + 1] = entry
	end
	if barrier then
		dungeon[#dungeon + 1] = barrier
		raid[#raid + 1] = barrier
	end
	Add("MAGE", name, "Dungeon", dungeon)
	Add("MAGE", name, "Raid", raid)
end

------------------------------------------------------------------------------
-- Druid

-- Balance: its table (Greater Arcane, Nature Power, Owl, Mageblood, Wizard Oil, Salmon); Method
-- adds Greater Fortitude.
Add("DRUID", "Balance", "Dungeon", { SPELL_FOOD, SpellOil(), ARCANE, MOONKIN })
Add("DRUID", "Balance", "Raid", {
	SUPREME_POWER,
	SPELL_FOOD,
	SpellOil(),
	ARCANE,
	NATURE_POWER,
	Item(250337, 250338, 250348), -- Owl, Sages, Whale
	MAGEBLOOD,
	FORTITUDE,
	MOONKIN,
})
-- Feral DPS: its leveling picks (stones, Swiftstrike Steak) and the Feral Tank guide's melee list;
-- Method's best and alternatives (the Stag Steak, Grizzly, Cunning, oils, Chili) and Cat Form.
Add("DRUID", "Feral DPS", "Dungeon", { FERAL_FOOD, FERAL_WEAPON, AGILITY, CAT_FORM }, MELEE, MELEE_BLESSINGS)
Add("DRUID", "Feral DPS", "Raid", {
	Item(274274, 274275, 13510), -- Natural Aggression, Natural Precision, Flask of the Titans
	FERAL_FOOD,
	CHILI,
	FERAL_WEAPON,
	AGILITY,
	FERAL_STRENGTH,
	ATTACK_POWER,
	MELEE_ZANZA,
	CAT_FORM,
}, MELEE, MELEE_BLESSINGS)
-- Feral Tank: its table; Method's Dirge's Chops, Chili and Gift of Arthas, and Bear Form.
Add("DRUID", "Feral Tank", "Dungeon", { TANK_FOOD, Weapon("main", 12643, 12404), DEFENSE, BEAR_FORM }, {
	thorns = true,
	battleShout = true,
}, MELEE_BLESSINGS)
Add("DRUID", "Feral Tank", "Raid", {
	TITANS,
	Item(21023, 250068, 250071, 250070), -- Dirge's Kickin' Chimaerok Chops or a tank food
	CHILI,
	Weapon("main", 12643, 12404),
	STRENGTH,
	MONGOOSE,
	ATTACK_POWER,
	PHALANX,
	GIFT_OF_ARTHAS,
	RUM,
	TANK_ZANZA,
	BEAR_FORM,
}, { thorns = true, battleShout = true }, MELEE_BLESSINGS)
-- Restoration: its raid checklist; Method puts Brilliant Wizard Oil first.
Add("DRUID", "Restoration", "Dungeon", { HEALER_FOOD, HealerOil(true), MAGEBLOOD })
Add("DRUID", "Restoration", "Raid", {
	HEALER_FLASK,
	HEALER_FOOD,
	HealerOil(true),
	MAGEBLOOD,
	CLERIC,
	HEALER_CRIT,
	PHALANX,
	KREEG,
	HEALER_ZANZA,
})

------------------------------------------------------------------------------
-- Hunter (one table for all three; Survival melee-weaves, so stones instead of Mana Oil). Method:
-- Natural Aggression or Accuracy (Survival: Precision), Elixir of Cunning first, the attack power
-- fish.

for _, spec in ipairs({ "Beast Mastery", "Marksmanship", "Survival" }) do
	local weapons = { Weapon("main", 20748) } -- Brilliant Mana Oil
	local flask = Item(274274, 274273) -- Natural Aggression, Natural Accuracy
	if spec == "Survival" then
		weapons = { Weapon("main", 18262, 12404), Weapon("off", 12404, 18262) }
		flask = PHYSICAL_FLASK
	end
	local dungeon = { HUNTER_FOOD }
	local raid = { flask, HUNTER_FOOD, CHILI }
	for _, weapon in ipairs(weapons) do
		dungeon[#dungeon + 1] = weapon
		raid[#raid + 1] = weapon
	end
	dungeon[#dungeon + 1] = HUNTER_AGILITY
	dungeon[#dungeon + 1] = HAWK
	for _, entry in ipairs({
		HUNTER_AGILITY,
		FEROCITY,
		AGILITY_ZANZA,
		GREATER_INTELLECT,
		ATTACK_POWER,
		MAGEBLOOD,
		FORTITUDE,
		HAWK,
	}) do
		raid[#raid + 1] = entry
	end
	Add("HUNTER", spec, "Dungeon", dungeon, HUNTERS)
	Add("HUNTER", spec, "Raid", raid, HUNTERS)
end

------------------------------------------------------------------------------
-- Paladin (an aura up in every one: Method's guides set it before the pull)

-- Holy: its leveling picks and the Restoration Druid raid checklist; Method puts Brilliant Wizard
-- Oil first.
Add("PALADIN", "Holy", "Dungeon", { HEALER_FOOD, HealerOil(true), MAGEBLOOD, HEALER_AURA })
Add("PALADIN", "Holy", "Raid", {
	HEALER_FLASK,
	HEALER_FOOD,
	HealerOil(true),
	MAGEBLOOD,
	CLERIC,
	HEALER_CRIT,
	PHALANX,
	HEALER_ZANZA,
	HEALER_AURA,
})
-- Protection: its table (spell power: Wizard Oil, Greater Arcane, Salmon) and the tank flask;
-- Method adds Natural Precision, Savory Turtle Stew, Chili and Holy Power.
local PROT_FOOD = Item(13935, 13933, 13931, 250068) -- the spell power foods, or Savory Turtle Stew
Add("PALADIN", "Protection", "Dungeon", { PROT_FOOD, SpellOil(), ARCANE, RIGHTEOUS_FURY, FRONT_AURA }, TANK)
Add("PALADIN", "Protection", "Raid", {
	Item(13510, 13512, 274275), -- Flask of the Titans, Supreme Power, Natural Precision
	PROT_FOOD,
	CHILI,
	SpellOil(),
	ARCANE,
	HOLY_POWER,
	MAGEBLOOD,
	DEFENSE,
	RUM,
	RIGHTEOUS_FURY,
	FRONT_AURA,
}, TANK)
-- Retribution: its table; Method adds Natural Precision, Mongoose beside Grizzly, and Mageblood.
local RET_WEAPON = Weapon("main", 3824, 20749, 3829, 18262, 12404, 12643) -- Shadow Oil first
Add("PALADIN", "Retribution", "Dungeon", { SPELL_FOOD, RET_WEAPON, ARCANE, FRONT_AURA }, MELEE, HYBRID_BLESSINGS)
Add("PALADIN", "Retribution", "Raid", {
	Item(13512, 274275), -- Supreme Power, Natural Precision
	Item(13933, 13935, 13931), -- Lobster Stew first
	CHILI,
	RET_WEAPON,
	HOLY_POWER,
	ARCANE,
	Item(250351, 13452), -- Elixir of the Grizzly or the Mongoose
	MAGEBLOOD,
	PHALANX,
	RUM,
	Item(8410, 8412, 8423), -- R.O.I.D.S., Ground Scorpok Assay, Cerebral Cortex Compound
	ATTACK_POWER,
	FRONT_AURA,
}, MELEE, HYBRID_BLESSINGS)

------------------------------------------------------------------------------
-- Priest (the Wowhead pages cover leveling only: the Restoration Druid raid checklist for healing,
-- the caster raid table of Arcane and Fire for Shadow; Method's Holy and Shadow lists agree)

for _, spec in ipairs({ "Discipline", "Holy" }) do
	Add("PRIEST", spec, "Dungeon", { HEALER_FOOD, ManaOil(), MAGEBLOOD, INNER_FIRE })
	Add("PRIEST", spec, "Raid", {
		HEALER_FLASK,
		HEALER_FOOD,
		ManaOil(),
		MAGEBLOOD,
		CLERIC,
		HEALER_CRIT,
		PHALANX,
		KREEG,
		HEALER_ZANZA,
		INNER_FIRE,
	})
end
Add("PRIEST", "Shadow", "Dungeon", { SPELL_FOOD, SpellOil(), ARCANE, INNER_FIRE, SHADOWFORM })
Add("PRIEST", "Shadow", "Raid", {
	SUPREME_POWER,
	SPELL_FOOD,
	SpellOil(),
	ARCANE,
	SHADOW_POWER,
	CRIT,
	MAGEBLOOD,
	FORTITUDE,
	INNER_FIRE,
	SHADOWFORM,
})

------------------------------------------------------------------------------
-- Rogue (one table for all three: poisons beside stones on both hands; Method adds a Natural
-- flask and Grilled Squid)

for _, spec in ipairs({ "Assassination", "Combat", "Subtlety" }) do
	Add("ROGUE", spec, "Dungeon", { ROGUE_FOOD, Poison("main"), Poison("off"), MONGOOSE }, MELEE)
	Add("ROGUE", spec, "Raid", {
		Item(274273, 274274), -- Natural Accuracy, Natural Aggression
		ROGUE_FOOD,
		Poison("main"),
		Poison("off"),
		Stone("main"),
		Stone("off"),
		FEROCITY,
		MONGOOSE,
	}, MELEE)
end

------------------------------------------------------------------------------
-- Shaman

-- Elemental: its table; Method adds Nature Power and Mageblood, Warcraft Tavern keeps Water Shield
-- up (or Lightning Shield).
Add("SHAMAN", "Elemental", "Dungeon", { SPELL_FOOD, SpellOil(), ARCANE, WATER_SHIELD })
Add("SHAMAN", "Elemental", "Raid", {
	SUPREME_POWER,
	SPELL_FOOD,
	SpellOil(),
	ARCANE,
	NATURE_POWER,
	CRIT,
	MAGEBLOOD,
	GREATER_INTELLECT,
	GREATER_SPIRIT,
	CASTER_ZANZA,
	WATER_SHIELD,
})
-- Enhancement: its table, and Windfury Weapon (or Rockbiter) beside the oil (Warcraft Tavern);
-- Method adds Mightfish Steak, Mongoose and Greater Strength.
local ENHANCEMENT_FOOD = Item(13934, 13928) -- Mightfish Steak, Grilled Squid
Add("SHAMAN", "Enhancement", "Dungeon", {
	ENHANCEMENT_FOOD,
	Weapon("main", 3824), -- Shadow Oil
	WINDFURY,
	GRIZZLY,
	LIGHTNING_SHIELD,
}, MELEE, HYBRID_BLESSINGS)
Add("SHAMAN", "Enhancement", "Raid", {
	SUPREME_POWER,
	ENHANCEMENT_FOOD,
	Weapon("main", 3824),
	WINDFURY,
	Item(250351, 9206), -- Elixir of the Grizzly or of Greater Strength
	Item(13452, 9187), -- Elixir of the Mongoose or of Greater Agility
	ARCANE,
	LIGHTNING_SHIELD,
}, MELEE, HYBRID_BLESSINGS)
-- Restoration: its picks (Cleric's Elixir, Brilliant Mana Oil, Sage's Tea) and the healer checklist.
Add("SHAMAN", "Restoration", "Dungeon", { HEALER_FOOD, HealerOil(false), MAGEBLOOD, WATER_SHIELD })
Add("SHAMAN", "Restoration", "Raid", {
	HEALER_FLASK,
	HEALER_FOOD,
	HealerOil(false),
	MAGEBLOOD,
	CLERIC,
	HEALER_CRIT,
	PHALANX,
	HEALER_ZANZA,
	WATER_SHIELD,
})

------------------------------------------------------------------------------
-- Warlock (their tables: a wizard oil and a Spellstone or Firestone together; Method's flask for
-- Hyjal and the Barrow Deeps, Natural Aggression, beside Supreme Power)

for _, spec in ipairs({
	{ "Affliction", SHADOW_POWER, SPELLSTONE },
	{ "Demonology", SHADOW_POWER, WARLOCK_STONE, SOUL_LINK },
	{ "Destruction", FIRE_POWER, FIRESTONE },
}) do
	local name, school, stone, talent = spec[1], spec[2], spec[3], spec[4]
	local dungeon = { SPELL_FOOD, SpellOil(), stone, ARCANE, DEMON_ARMOR }
	local raid = { WARLOCK_FLASK, SPELL_FOOD, SpellOil(), stone, ARCANE, school, MAGEBLOOD, FORTITUDE, DEMON_ARMOR }
	if talent then
		dungeon[#dungeon + 1] = talent
		raid[#raid + 1] = talent
	end
	Add("WARLOCK", name, "Dungeon", dungeon)
	Add("WARLOCK", name, "Raid", raid)
end

------------------------------------------------------------------------------
-- Warrior (Arms and Protection: their tables; Fury: stones on both hands and the Feral Tank
-- guide's melee list; Method: Natural Precision, Mightfish Steak, and Savory Turtle Stew for
-- tanks)

Add("WARRIOR", "Arms", "Dungeon", { WARRIOR_FOOD, Stone("main"), STRENGTH }, MELEE)
Add("WARRIOR", "Arms", "Raid", {
	WARRIOR_FLASK,
	WARRIOR_FOOD,
	Stone("main"),
	STRENGTH,
	MONGOOSE,
	ATTACK_POWER,
	MELEE_ZANZA,
}, MELEE)
Add("WARRIOR", "Fury", "Dungeon", { WARRIOR_FOOD, Stone("main"), Stone("off"), STRENGTH }, MELEE)
Add("WARRIOR", "Fury", "Raid", {
	WARRIOR_FLASK,
	WARRIOR_FOOD,
	Stone("main"),
	Stone("off"),
	STRENGTH,
	MONGOOSE,
	ATTACK_POWER,
	MELEE_ZANZA,
}, MELEE)
Add("WARRIOR", "Protection", "Dungeon", { TANK_FOOD, Stone("main"), DEFENSE }, {
	thorns = true,
	battleShout = true,
})
Add("WARRIOR", "Protection", "Raid", {
	Item(13510, 274275), -- Flask of the Titans, Natural Precision
	Item(250068, 20452, 250071), -- Savory Turtle Stew, Smoked Desert Dumplings, Steaming Stag Steak
	Stone("main"),
	STRENGTH,
	DEFENSE,
	MONGOOSE,
	RUM,
	TANK_ZANZA,
}, { thorns = true, battleShout = true })
