-- Buffs: the counter of the buffs on you out of those you could have, what counts (class
-- buffs from the group, blessings, a preset's items, weapon enhancements and buffs), and the
-- window it opens (self buffs, party buffs, items and potions, these two with your bags' and
-- banks' counts), whose rows use or cast what's missing.

local DEADMINES = { name = "The Deadmines", type = "party", map = 36 }
local HYJAL = { name = "Hyjal Summit", type = "raid", map = 1200 }
local PRIEST = { name = "Velyndra", class = "PRIEST" }
local DRUID = { name = "Thandor", class = "DRUID" }
local PALADIN = { name = "Aldric", class = "PALADIN" }
local PALADIN2 = { name = "Brenna", class = "PALADIN" }
local YOU = "|cff3fc7ebYou|r"
local VELYNDRA = "|cffffffffVelyndra|r"
local THANDOR = "|cffff7c0aThandor|r"

local function Settle(w)
	w:Advance(0.05)
end

local function In(w, instance)
	w:Zone(instance or DEADMINES)
	Settle(w)
end

local function Counter(ns)
	return ns.Buffs.Shown()
end

local function Names(rows)
	local out = {}
	for i, row in ipairs(rows) do
		out[i] = row.name
	end
	return out
end

-- The window's section titles.
local function Titles(list)
	local out = {}
	for i, section in ipairs(list.sections) do
		out[i] = section.title
	end
	return out
end

local function Missing(ns)
	return Names(ns.Buffs.Result().missing)
end

local function Have(ns)
	return Names(ns.Buffs.Result().have)
end

-- A preset, picked for this character in `context` (dungeons unless given).
local function Preset(ns, raw, context)
	local id = ns.BuffPresets.Add(raw)
	ns.BuffPresets.Assign(context or "dungeon", id)
	return id
end

local function Open(ns)
	local button = ns.Buffs.Button()
	button.scripts.OnClick(button, "LeftButton")
	return ns.BuffList.Shown()
end

test("buffs: the counter shows in dungeons and raids, everywhere with its option, not when off", function()
	local w, ns = load({ knownSpells = { 1459 } })
	Settle(w)
	ok(not Counter(ns).shown, "not outside an instance")
	In(w)
	ok(Counter(ns).shown, "in a dungeon")
	eq(Counter(ns).text, "0/1", "your own Arcane Intellect")
	In(w, HYJAL)
	ok(Counter(ns).shown, "in a raid")
	ns.Set("buffs", false)
	Settle(w)
	ok(not Counter(ns).shown, "switched off")
	ns.Set("buffs", true)
	w:Zone(nil)
	Settle(w)
	ok(not Counter(ns).shown, "back outside")
	ns.Set("buffsEverywhere", true)
	Settle(w)
	ok(Counter(ns).shown, "everywhere with its option")
	eq(Option(w, "buffs", "buffs").kind, "toggle")
	eq(Option(w, "buffs", "buffsEverywhere").kind, "toggle")
end)

test("buffs: class buffs count when someone in the group can give them", function()
	local w, ns = load({ knownSpells = { 1459 } })
	w:SetGroup("party", { PRIEST, DRUID })
	In(w)
	eq(Counter(ns).text, "0/4")
	same(Missing(ns), { "Arcane Intellect", "Power Word: Fortitude", "Divine Spirit", "Mark of the Wild" })
	local hints = {}
	for i, row in ipairs(ns.Buffs.Result().missing) do
		hints[i] = row.hint
	end
	same(hints, { YOU, VELYNDRA, VELYNDRA, THANDOR }, "who can give each")
	w:GainAura(10938, 3600)
	Settle(w)
	eq(Counter(ns).text, "1/4")
	w:GainAura(21850, 3600)
	Settle(w)
	eq(Counter(ns).text, "2/4", "Gift of the Wild counts as Mark of the Wild")
	same(Have(ns), { "Power Word: Fortitude", "Gift of the Wild" })
end)

test("buffs: a giver too low for a buff, or offline, doesn't count", function()
	local w, ns = load({ knownSpells = { 1459 } })
	w:SetGroup("party", { { name = "Velyndra", class = "PRIEST", level = 20 } })
	In(w)
	same(Missing(ns), { "Arcane Intellect", "Power Word: Fortitude" }, "Divine Spirit comes at level 30")
	w:SetMemberLevel("Velyndra", 30)
	Settle(w)
	same(Missing(ns), { "Arcane Intellect", "Power Word: Fortitude", "Divine Spirit" })
	w:SetOnline("Velyndra", false)
	Settle(w)
	same(Missing(ns), { "Arcane Intellect" }, "nobody online gives Fortitude")
end)

test("buffs: you give yourself a buff once you know the spell", function()
	local w, ns = load()
	In(w)
	local counter = Counter(ns)
	ok(counter.shown, "nothing you could have: there all the same, for its right-click")
	same({ counter.text, counter.tick, counter.alpha }, { "0/0", true, 0.5 }, "nothing missing")
	w:Learn(1459)
	Settle(w)
	eq(Counter(ns).text, "0/1")
	eq(ns.Buffs.Result().missing[1].hint, YOU)
end)

test("buffs: a party-only buff needs its giver in your raid group", function()
	local w, ns = load({ class = "WARRIOR" })
	Preset(ns, { name = "Fury Raid", party = { battleShout = true } }, "raid")
	w:SetGroup("raid", { { name = "Grakkar", class = "WARRIOR", subgroup = 2 } }, 1)
	In(w, HYJAL)
	eq(Counter(ns).text, "0/0", "their shout doesn't reach another group")
	w:SetGroup("raid", { { name = "Grakkar", class = "WARRIOR", subgroup = 1 } }, 1)
	Settle(w)
	same(Missing(ns), { "Battle Shout" })
end)

test("buffs: a buff on you counts with nobody around to give it", function()
	local w, ns = load({ knownSpells = { 1459 } })
	w:GainAura(10938, 3600)
	In(w)
	eq(Counter(ns).text, "1/2")
	same(Have(ns), { "Power Word: Fortitude" })
end)

test("buffs: same-name spells and Greater Blessings count", function()
	local w, ns = load()
	w:GainAura(1213408, 3600) -- an NPC's Blessing of Kings
	In(w)
	eq(Counter(ns).text, "1/1")
	same(Have(ns), { "Blessing of Kings" })
	w:LoseAura(1213408)
	w:GainAura(25898, 3600)
	Settle(w)
	same(Have(ns), { "Greater Blessing of Kings" })
end)

test("buffs: one blessing per paladin, the most wanted first; Might doesn't help a mage", function()
	local w, ns = load()
	w:SetGroup("party", { PALADIN })
	In(w)
	same(Missing(ns), { "Blessing of Kings" }, "one paladin: the blessing wanted most")
	eq(ns.Buffs.Result().missing[1].hint, "|cfff48cbaAldric|r")
	w:SetGroup("party", { PALADIN, PALADIN2 })
	Settle(w)
	same(Missing(ns), { "Blessing of Kings", "Blessing of Wisdom" })
	eq(ns.Buffs.Result().missing[1].hint, "|cfff48cbaAldric|r, |cfff48cbaBrenna|r")
	w:GainAura(25894, 3600)
	Settle(w)
	same(Missing(ns), { "Blessing of Kings" })
	same(Have(ns), { "Greater Blessing of Wisdom" })
	same(Names(ns.Buffs.Result().rows), { "Blessing of Kings", "Greater Blessing of Wisdom" }, "in the order wanted")
	w:SetGroup("party", { PALADIN, PALADIN2, { name = "Cedric", class = "PALADIN" } })
	Settle(w)
	eq(Counter(ns).text, "1/2", "a third paladin's Might isn't counted")
	local warrior, warriorNs = load({ class = "WARRIOR" })
	warrior:SetGroup("party", { PALADIN, PALADIN2 })
	In(warrior)
	same(Missing(warriorNs), { "Blessing of Kings", "Blessing of Might" }, "a warrior wants Kings and Might")
end)

test("buffs: a paladin too low for Kings leaves Wisdom; one too low for any adds none", function()
	local w, ns = load()
	w:SetGroup("party", { { name = "Aldric", class = "PALADIN", level = 15 } })
	In(w)
	same(Missing(ns), { "Blessing of Wisdom" })
	w:SetGroup("party", { PALADIN, { name = "Cedric", class = "PALADIN", level = 3 } })
	Settle(w)
	same(Missing(ns), { "Blessing of Kings" }, "Aldric gives one; Cedric none of those wanted yet")
end)

test("buffs: a preset's elixir counts once its buff is on you; the bags say how many you carry", function()
	local w, ns = load()
	Preset(ns, { name = "Arcane Dungeon", entries = { { kind = "item", ids = { 13454 } } } })
	In(w)
	local row = ns.Buffs.Result().missing[1]
	eq(row.name, "Greater Arcane Elixir")
	eq(row.hint, nil)
	eq(row.bags, 0)
	eq(row.action, nil, "nothing to use")
	w:SetBags(13454, 3)
	Settle(w)
	row = ns.Buffs.Result().missing[1]
	eq(row.bags, 3)
	same({ row.action.type, row.action.item }, { "item", "item:13454" })
	w:GainAura(17539, 3600)
	Settle(w)
	eq(Counter(ns).text, "1/1")
	same(Have(ns), { "Greater Arcane Elixir" })
	Preset(ns, { name = "Raid", entries = { { kind = "item", ids = { 13512 } } } })
	w:GainAura(17628, 7200)
	Settle(w)
	same(Have(ns), { "Flask of Supreme Power" }, "a flask whose buff has another name")
end)

test("buffs: food counts with any Well Fed; Rumsey Rum and Dirge's Chops need their own buffs", function()
	local w, ns = load()
	Preset(ns, { name = "D", entries = { { kind = "item", ids = { 13931 } } } })
	In(w)
	eq(Counter(ns).text, "0/1")
	w:GainAura(1248421, 900) -- Well Fed (Intellect) from other food
	Settle(w)
	eq(Counter(ns).text, "1/1")
	Preset(ns, { name = "E", entries = { { kind = "item", ids = { 21151 } }, { kind = "item", ids = { 21023 } } } })
	Settle(w)
	eq(Counter(ns).text, "0/2", "neither gives food's Well Fed")
	w:GainAura(25804, 900)
	w:GainAura(25661, 900)
	Settle(w)
	eq(Counter(ns).text, "2/2")
end)

test("buffs: an item the game hasn't sent yet is asked for once and counts when it arrives", function()
	local w, ns = load()
	Preset(ns, { name = "D", entries = { { kind = "item", ids = { 13457 } } } })
	In(w)
	local row = ns.Buffs.Result().missing[1]
	eq(row.name, "Item 13457")
	eq(row.hint, "Loading...")
	w:Advance(0.5)
	row = ns.Buffs.Result().missing[1]
	eq(row.name, "Greater Fire Protection Potion")
	eq(row.hint, nil)
	eq(row.bags, 0)
	local asked = 0
	for _, id in ipairs(w.itemRequests) do
		asked = asked + (id == 13457 and 1 or 0)
	end
	eq(asked, 1)
	w:GainAura(17543, 3600)
	Settle(w)
	eq(Counter(ns).text, "1/1")
end)

test("buffs: a weapon enhancement counts by the enchant on that weapon", function()
	local w, ns = load({ equipped = { [16] = 18878 } })
	Preset(ns, {
		name = "D",
		entries = {
			{ kind = "weapon", slot = "main", ids = { 20749 } },
			{ kind = "weapon", slot = "off", ids = { 20749 } },
		},
	})
	In(w)
	eq(Counter(ns).text, "0/1", "nothing in the off hand: that one doesn't count")
	eq(#ns.Buffs.Result().rows, 1, "nor is it listed")
	local row = ns.Buffs.Result().missing[1]
	eq(row.name, "Brilliant Wizard Oil")
	eq(row.where, "Main hand")
	eq(row.hint, nil)
	eq(row.bags, 0)
	w:SetBags(20749, 2)
	Settle(w)
	row = ns.Buffs.Result().missing[1]
	same({ row.action.type, row.action.macrotext }, { "macro", "/use item:20749\n/use 16" })
	w:WeaponEnchant("main", 1800, 2628)
	Settle(w)
	eq(Counter(ns).text, "1/1")
	w:Equip(17, 19309)
	Settle(w)
	eq(Counter(ns).text, "1/1", "a tome isn't a weapon")
	eq(#ns.Buffs.Result().rows, 1)
	w:Equip(17, 18878)
	Settle(w)
	eq(Counter(ns).text, "1/2")
	eq(ns.Buffs.Result().missing[1].action.macrotext, "/use item:20749\n/use 17")
	w:WeaponEnchant("off", 1800, 2628, 3)
	Settle(w)
	eq(Counter(ns).text, "2/2", "a shaman's imbue counts too")
	same(Names(Open(ns).rows), {
		"Brilliant Wizard Oil  |cff8c8c8cMain hand|r",
		"Brilliant Wizard Oil  |cff8c8c8cOff hand|r",
	}, "the hand right after the name, on you too")
end)

test("buffs: an oil and an imbue (poison, Spellstone) on one hand count apart", function()
	local w, ns = load({ equipped = { [16] = 18878 } })
	Preset(ns, {
		name = "D",
		entries = {
			{ kind = "weapon", slot = "main", ids = { 20749 } }, -- Brilliant Wizard Oil
			{ kind = "weapon", slot = "main", ids = { 13603 } }, -- Major Spellstone
			{ kind = "weapon", slot = "main", ids = { 8928 } }, -- Instant Poison VI
		},
	})
	In(w)
	eq(Counter(ns).text, "0/3")
	w:WeaponEnchant("main", 1800, 2628)
	Settle(w)
	same(Have(ns), { "Brilliant Wizard Oil" }, "the oil alone")
	w:WeaponEnchant("main", 3600, 8061, 3)
	Settle(w)
	same(Have(ns), { "Brilliant Wizard Oil", "Major Spellstone" }, "a Spellstone beside it")
	same(Missing(ns), { "Instant Poison VI" }, "another imbue isn't the poison")
	w:WeaponEnchant("main", 3600, 625, 3)
	Settle(w)
	same(Missing(ns), { "Major Spellstone" }, "the poison replaced the Spellstone")
end)

test("buffs: what only some weapons take counts with such a weapon; a click uses what fits", function()
	local w, ns = load({ equipped = { [16] = 18878 } }) -- a dagger
	Preset(ns, {
		name = "D",
		entries = {
			{ kind = "weapon", slot = "main", ids = { 277502 } }, -- Scroll of Imbue Precision: staves
			{ kind = "weapon", slot = "main", ids = { 12643, 12404 } }, -- a weightstone or a sharpening stone
		},
	})
	w:SetBags(12643, 2)
	w:SetBags(12404, 1)
	In(w)
	same(Missing(ns), { "Dense Sharpening Stone" }, "a dagger takes no staff scroll, nor a weightstone")
	same(Names(ns.Buffs.Result().rows), { "Dense Sharpening Stone" }, "nor is the scroll listed")
	local stone = ns.Buffs.Result().missing[1]
	eq(stone.where, "Main hand")
	eq(stone.bags, 1, "only what fits counts")
	eq(stone.action.macrotext, "/use item:12404\n/use 16")
	w:Equip(16, 18842) -- a staff
	Settle(w)
	same(Missing(ns), { "Scroll of Imbue Precision", "Dense Weightstone" }, "a staff takes both")
	local missing = ns.Buffs.Result().missing
	eq(missing[1].where, "Main hand")
	eq(missing[1].bags, 0)
	eq(missing[1].action, nil)
	eq(missing[2].action.macrotext, "/use item:12643\n/use 16")
	w:SetBags(277502, 3)
	Settle(w)
	eq(ns.Buffs.Result().missing[1].action.macrotext, "/use item:277502\n/use 16")
	w:WeaponEnchant("main", 3600, 8718, 3)
	Settle(w)
	same(Have(ns), { "Scroll of Imbue Precision" })
end)

test("buffs: a weapon entry with nothing in hand it goes on isn't listed", function()
	local w, ns = load({ knownSpells = { 1459 }, equipped = { [16] = 18842 } }) -- a staff
	Preset(ns, {
		name = "D",
		entries = {
			{ kind = "weapon", slot = "main", ids = { 12404 } }, -- Dense Sharpening Stone: blades only
			{ kind = "weapon", slot = "off", ids = {} }, -- any oil or stone
		},
	})
	w:SetBags(12404, 3)
	In(w)
	same(Names(ns.Buffs.Result().rows), { "Arcane Intellect" }, "a stone for blades on a staff; no off-hand weapon")
	w:Equip(16, nil)
	Settle(w)
	same(Names(ns.Buffs.Result().rows), { "Arcane Intellect" }, "no weapon at all")
	w:Equip(16, 18878) -- a dagger
	Settle(w)
	same(Names(ns.Buffs.Result().rows), { "Arcane Intellect", "Dense Sharpening Stone" }, "a blade takes it")
	eq(Counter(ns).text, "0/2")
end)

local function Row(ns, name)
	for _, row in ipairs(ns.Buffs.Result().rows) do
		if row.name == name then
			return row
		end
	end
	return nil
end

test("buffs: a scroll of a class buff's stat is left out while that buff is on you or here", function()
	local w, ns = load({ knownSpells = { 1459 } })
	local id = Preset(ns, {
		name = "D",
		entries = {
			{ kind = "item", ids = { 10306 } }, -- Scroll of Spirit IV
			{ kind = "item", ids = { 10308 } }, -- Scroll of Intellect IV
			{ kind = "item", ids = { 10305 } }, -- Scroll of Protection IV: no class buff of its kind
		},
	})
	w:SetBags(10306, 2)
	In(w)
	same(
		Names(ns.Buffs.Result().rows),
		{ "Arcane Intellect", "Scroll of Spirit IV", "Scroll of Protection IV" },
		"no Intellect scroll: you cast the stronger Arcane Intellect"
	)
	same(Missing(ns), { "Arcane Intellect", "Scroll of Spirit IV", "Scroll of Protection IV" }, "no priest here")
	same({ Row(ns, "Scroll of Spirit IV").bags, Row(ns, "Scroll of Spirit IV").action.item }, { 2, "item:10306" })
	eq(Counter(ns).text, "0/3")
	w:SetGroup("party", { PRIEST })
	Settle(w)
	local withPriest = { "Arcane Intellect", "Power Word: Fortitude", "Divine Spirit", "Scroll of Protection IV" }
	same(Names(ns.Buffs.Result().rows), withPriest, "the priest gives a stronger Spirit buff")
	eq(Counter(ns).text, "0/4")
	same(Names(Open(ns).rows), withPriest, "nor is it in the list")
	w:SetMemberLevel("Velyndra", 20)
	Settle(w)
	ok(Row(ns, "Scroll of Spirit IV"), "too low for Divine Spirit: the scroll counts")
	w:SetMemberLevel("Velyndra", 60)
	ns.BuffPresets.SetParty(id, "spirit", false, "MAGE")
	Settle(w)
	ok(Row(ns, "Scroll of Spirit IV"), "Divine Spirit isn't in the list: the scroll counts")
	w:GainAura(27841, 3600)
	Settle(w)
	eq(Row(ns, "Scroll of Spirit IV"), nil, "but not while Divine Spirit is on you")
	w:LoseAura(27841)
	w:GainAura(12177, 1800)
	Settle(w)
	same(Have(ns), { "Scroll of Spirit IV" }, "the scroll's own buff counts")
	same({ ns.BuffList.Shown().rows[3].name, ns.BuffList.Shown().rows[3].checked }, { "Scroll of Spirit IV", true })
end)

test("buffs: an entry that also offers something that stacks with the class buff still counts", function()
	local w, ns = load()
	w:SetGroup("party", { PRIEST })
	Preset(ns, { name = "D", entries = { { kind = "item", ids = { 10306, 13454 } } } })
	In(w)
	same(Missing(ns), { "Power Word: Fortitude", "Divine Spirit", "Scroll of Spirit IV" })
end)

test("buffs: a shaman's weapon spell counts by its imbue on the weapon; a click casts it", function()
	local w, ns = load({ class = "SHAMAN", knownSpells = { 8232 }, equipped = { [16] = 18842 } })
	Preset(ns, {
		name = "Enhancement",
		entries = { { kind = "spell", ids = { 16362, 8232, 16316 } } }, -- Windfury Weapon or Rockbiter
	})
	In(w)
	local row = ns.Buffs.Result().missing[1]
	same({ row.name, row.kind, row.available }, { "Windfury Weapon", "weapon", true })
	same({ row.action.type, row.action.spell }, { "spell", "Windfury Weapon" }, "the rank you know")
	local list = Open(ns)
	w.tooltip = {}
	w:Hover(list.rows[1].frame)
	same({ w.tooltip[3][1], w.tooltip[3][2] }, { "AddLine", "Click to put it on your weapon." })
	local cast = w.now
	w:WeaponEnchant("main", 300, 283, 3) -- rank 1's imbue
	Settle(w)
	same(Have(ns), { "Windfury Weapon" }, "on the weapon, not an aura on you")
	near(ns.Buffs.Result().nextExpiry, cast + 300, "the weapon timer runs for it")
	w:WeaponEnchant("main", 300, 1664, 3) -- Rockbiter Weapon
	Settle(w)
	same(Have(ns), { "Rockbiter Weapon" }, "named after the one that's on")
	w:WeaponEnchant("main", nil, nil, 3)
	w:Equip(17, 18878) -- a dagger in the off hand
	w:WeaponEnchant("off", 300, 1669, 3)
	Settle(w)
	same(Have(ns), { "Windfury Weapon" }, "on the off hand counts too")
	w:WeaponEnchant("off", nil, nil, 3)
	w:WeaponEnchant("main", 1800, 2628) -- an oil beside it
	Settle(w)
	same(Missing(ns), { "Windfury Weapon" }, "an oil isn't it")
	w:Equip(16, nil)
	Settle(w)
	eq(Counter(ns).text, "0/0", "no weapon: left out, so nothing to count")
end)

test("buffs: food whose spell is plain Food counts with Well Fed", function()
	local w, ns = load()
	Preset(ns, { name = "D", entries = { { kind = "item", ids = { 238638 } } } })
	In(w)
	eq(Counter(ns).text, "0/1")
	w:GainAura(1225771, 30) -- eating
	Settle(w)
	eq(Counter(ns).text, "0/1", "not while eating")
	w:GainAura(1225779, 900)
	Settle(w)
	eq(Counter(ns).text, "1/1")
end)

test("buffs: a weapon enchant that runs out shows as missing again", function()
	local w, ns = load({ equipped = { [16] = 18842 } })
	Preset(ns, { name = "D", entries = { { kind = "weapon", slot = "main", ids = {} } } })
	w:WeaponEnchant("main", 10, 2628)
	In(w)
	eq(Counter(ns).text, "1/1")
	eq(ns.Buffs.Result().have[1].name, "Weapon enhancement")
	w:Advance(10.3)
	eq(Counter(ns).text, "0/1", "the game says nothing then: the counter looked again")
end)

test("buffs: a preset's buffs match by ID or name, Well Fed only by its exact ID", function()
	local w, ns = load({ knownSpells = { 22783 } })
	Preset(ns, {
		name = "D",
		entries = {
			{ kind = "spell", ids = { 22783 } },
			{ kind = "spell", ids = { 22888 } },
			{ kind = "spell", ids = { 1249520 } },
		},
	})
	In(w)
	local missing = ns.Buffs.Result().missing
	same(Names(missing), { "Mage Armor", "Rallying Cry of the Dragonslayer", "Well Fed" })
	same(
		{ missing[1].action.type, missing[1].action.spell, missing[1].action.unit },
		{ "spell", "Mage Armor", "player" }
	)
	eq(missing[2].action, nil, "a world buff can't be cast")
	w:GainAura(1248421, 900) -- another Well Fed
	Settle(w)
	eq(#ns.Buffs.Result().missing, 3, "not this Well Fed")
	w:GainAura(1249520, 900)
	Settle(w)
	same(Missing(ns), { "Mage Armor", "Rallying Cry of the Dragonslayer" })
end)

test("buffs: a buff the game always keeps from addons doesn't hide the counter", function()
	local w, ns = load({ knownSpells = { 1459 } })
	Preset(ns, { name = "Arcane Dungeon", entries = { { kind = "spell", ids = { 22783 } } } })
	w.alwaysSecret = { [99999] = true }
	w:GainAura(99999, 3600) -- some buff of the game's, nothing to do with the list
	w:GainAura(10157, 3600) -- Arcane Intellect
	In(w)
	ok(Counter(ns).shown)
	same(Have(ns), { "Arcane Intellect" }, "the others still count")
	same(Missing(ns), { "Mage Armor" })
	w:Timmy("status")
	ok(
		w.printed[#w.printed - 1]:find(
			"buff counter: shown, 1/2, list: Arcane Dungeon; 1 of your buffs hidden from addons",
			1,
			true
		)
	)
end)

test("buffs: /grey status says why the counter shows or not", function()
	local w, ns = load({ knownSpells = { 1459 } })
	local function Status()
		w.printed = {}
		w:Slash("status")
		for _, line in ipairs(w.printed) do
			local status = line:match("buff counter: (.*)$")
			if status then
				return status
			end
		end
	end
	ns.Set("buffs", false)
	eq(Status(), "off")
	ns.Set("buffs", true)
	Settle(w)
	eq(Status(), "hidden outside dungeons and raids (Show it everywhere is off)")
	In(w)
	eq(Status(), "shown, 0/1, list: Class defaults")
	w:EnterCombat()
	eq(Status(), "hidden while the game hides buffs (combat, a boss)")
	w:LeaveCombat()
	Settle(w)
	ns.Set("buffsEverywhere", true)
	w:Zone(nil)
	Settle(w)
	eq(Status(), "shown, 0/1, list: Class defaults", "everywhere")
end)

test("buffs: in Move mode its box says where it shows", function()
	local w, ns = load()
	w:Slash("move")
	local box
	for _, each in ipairs(ns.Buffs.Frame().children) do
		box = box or (each.spec and each)
	end
	ok(box:IsVisible())
	eq(box.label:GetText(), "Buffs (in dungeons and raids)")
	ns.Set("buffsEverywhere", true)
	eq(box.label:GetText(), "Buffs", "everywhere")
end)

test("buffs: hidden in combat and boss encounters, not just for being in an instance", function()
	local w, ns = load({ knownSpells = { 1459 } })
	In(w)
	ok(Counter(ns).shown)
	w:EnterCombat()
	ok(not Counter(ns).shown, "hidden in combat")
	w:LeaveCombat()
	Settle(w)
	ok(Counter(ns).shown, "back after the fight")
	w:Fire("ADDON_RESTRICTION_STATE_CHANGED", 1, 2)
	ok(not Counter(ns).shown, "hidden during a boss encounter")
	w:Fire("ADDON_RESTRICTION_STATE_CHANGED", 1, 0)
	Settle(w)
	ok(Counter(ns).shown)
	w:Fire("ADDON_RESTRICTION_STATE_CHANGED", 4, 2)
	Settle(w)
	ok(Counter(ns).shown, "the instance (Map) restriction doesn't hide it")
end)

test("buffs: a burst of changes counts once", function()
	local w, ns = load({ knownSpells = { 1459 } })
	In(w)
	local calls, evaluate = 0, ns.BuffCheck.Evaluate
	ns.BuffCheck.Evaluate = function(...)
		calls = calls + 1
		return evaluate(...)
	end
	w:GainAura(10938, 60)
	w:GainAura(10157, 60)
	w:SetBags(13454, 1)
	Settle(w)
	eq(calls, 1)
end)

test("buffs: the counter is whole while something is missing, half see-through when complete", function()
	local w, ns = load({ knownSpells = { 1459 } })
	In(w)
	local shown = Counter(ns)
	eq(shown.alpha, 1)
	eq(shown.icon, 135932, "the first missing buff's icon")
	ok(not shown.tick)
	same(shown.color, { 1, 1, 1, 1 })
	w:GainAura(10157, 3600)
	Settle(w)
	shown = Counter(ns)
	eq(shown.text, "1/1")
	eq(shown.alpha, 0.5)
	ok(shown.tick, "a green tick")
	eq(shown.icon, nil)
	near(shown.color[2], 0.86, "green")
	local button = ns.Buffs.Button()
	w:Hover(button)
	eq(button:GetAlpha(), 1, "whole under the mouse")
	w:Hover(nil)
	eq(button:GetAlpha(), 0.5)
end)

-- The right-click menu's radio buttons: { text, selected } for each.
local function Radios(w)
	local out = {}
	for i, radio in ipairs(w.menu.radios) do
		out[i] = radio.text .. (radio.isSelected(radio.value) and " *" or "")
	end
	return out
end

local function RightClick(w, ns)
	local button = ns.Buffs.Button()
	button.scripts.OnClick(button, "RightButton")
	return w.menu
end

test("buffs: a right-click switches the list in use, and never what the profile uses where", function()
	local w, ns = load({ knownSpells = { 1459 } })
	local dungeon = Preset(ns, { name = "Arcane Dungeon" })
	local raid = Preset(ns, { name = "Arcane Fire Raid" }, "raid")
	local other = ns.BuffPresets.Add({ name = "Leveling" })
	ns.Set("buffsEverywhere", true)
	Settle(w)
	local menu = RightClick(w, ns)
	eq(menu.owner, ns.Buffs.Button())
	same(menu.titles, { "List in use" })
	same(Radios(w), {
		"None (class buffs only)",
		"Arcane Dungeon (dungeons) *",
		"Arcane Fire Raid (raids)",
		"Leveling",
	}, "where the profile uses each")
	eq(menu.dividers, 1)
	eq(menu.buttons[1].text, "Edit lists...")
	ok(not ns.BuffList.IsShown(), "a right-click doesn't open the list")
	-- In town: another list, then none.
	w.menu.radios[4].setSelected(w.menu.radios[4].value)
	eq(ns.BuffPresets.Active().id, other)
	same({ ns.BuffPresets.Assigned("dungeon"), ns.BuffPresets.Assigned("raid") }, { dungeon, raid }, "as they were")
	RightClick(w, ns)
	eq(Radios(w)[4], "Leveling *")
	w.menu.radios[1].setSelected(w.menu.radios[1].value)
	eq(ns.BuffPresets.Active(), nil)
	same({ ns.BuffPresets.Assigned("dungeon"), ns.BuffPresets.Assigned("raid") }, { dungeon, raid })
	w:SetGroup("raid", { PRIEST })
	Settle(w)
	eq(ns.BuffPresets.Active(), nil, "a raid group in town changes nothing")
	-- A dungeon, then a raid: their lists.
	In(w)
	eq(ns.BuffPresets.Active().id, dungeon)
	RightClick(w, ns)
	w.menu.radios[4].setSelected(w.menu.radios[4].value)
	eq(ns.BuffPresets.Active().id, other, "switched in there too")
	same({ ns.BuffPresets.Assigned("dungeon"), ns.BuffPresets.Assigned("raid") }, { dungeon, raid })
	w:LoadingScreen()
	Settle(w)
	eq(ns.BuffPresets.Active().id, other, "the same dungeon after a loading screen")
	In(w, HYJAL)
	eq(ns.BuffPresets.Active().id, raid)
	w:Zone(nil)
	Settle(w)
	eq(ns.BuffPresets.Active().id, raid, "back in town: as it was")
	In(w)
	eq(ns.BuffPresets.Active().id, dungeon, "the next dungeon: its list again")
end)

test("buffs: the list in use is the profile's, kept over a reload; a deleted one goes", function()
	local w, ns = load({ knownSpells = { 1459 } })
	local dungeon = Preset(ns, { name = "Arcane Dungeon" })
	local other = ns.BuffPresets.Add({ name = "Leveling" })
	In(w)
	RightClick(w, ns)
	w.menu.radios[3].setSelected(w.menu.radios[3].value)
	local _, again = load({ knownSpells = { 1459 }, reload = true }, w.env.TimmyUIDB)
	w:Advance(0.1)
	eq(again.BuffPresets.Active().id, other, "a /reload in the dungeon keeps it")
	again.BuffPresets.Remove(other)
	eq(again.BuffPresets.Active().id, dungeon, "deleted: the profile's for here")
	again.Profiles.New("Druid")
	eq(again.BuffPresets.Active().id, dungeon, "a new profile starts with the same")
end)

test("buffs: another profile in a dungeon: its list for dungeons", function()
	local w, ns = load({ knownSpells = { 1459 } })
	local mine = Preset(ns, { name = "Arcane Dungeon" })
	In(w)
	eq(ns.BuffPresets.Active().id, mine)
	ns.Profiles.New("Druid")
	local druid = ns.BuffPresets.Add({ name = "Feral Dungeon" })
	ns.BuffPresets.Assign("dungeon", druid)
	eq(ns.BuffPresets.Active().id, druid)
	ns.Profiles.Use("Default")
	eq(ns.BuffPresets.Active().id, mine, "each profile its own")
	ns.Profiles.Use("Druid")
	eq(ns.BuffPresets.Active().id, druid)
end)

test("buffs: no list picked for a dungeon: the one in use stays as you enter", function()
	local w, ns = load({ knownSpells = { 1459 } })
	local other = ns.BuffPresets.Add({ name = "Leveling" })
	ns.Set("buffsEverywhere", true)
	Settle(w)
	eq(ns.BuffPresets.Active(), nil, "nothing picked anywhere")
	RightClick(w, ns)
	w.menu.radios[2].setSelected(w.menu.radios[2].value)
	In(w)
	eq(ns.BuffPresets.Active().id, other)
end)

test("buffs: picking the list for the place you're in uses it at once; for another place, there", function()
	local w, ns = load({ knownSpells = { 1459 } })
	local first = Preset(ns, { name = "Arcane Dungeon" })
	local second = ns.BuffPresets.Add({ name = "Arcane Dungeon 2" })
	local raid = ns.BuffPresets.Add({ name = "Arcane Fire Raid" })
	In(w)
	RightClick(w, ns)
	w.menu.radios[1].setSelected(w.menu.radios[1].value)
	ns.BuffPresets.Assign("dungeon", second)
	eq(ns.BuffPresets.Active().id, second, "the Lists tab's Dungeons ticked in a dungeon")
	ns.BuffPresets.Assign("raid", raid)
	eq(ns.BuffPresets.Active().id, second, "the raids' is for raids")
	ns.BuffPresets.Assign("dungeon", nil)
	eq(ns.BuffPresets.Active().id, second, "unticked: it stays in use")
	ok(first)
end)

test("buffs: the dungeon preset applies in dungeons, the raid preset in raids", function()
	local w, ns = load()
	Preset(ns, { name = "Arcane Dungeon", entries = { { kind = "item", ids = { 13454 } } } })
	Preset(ns, {
		name = "Arcane Fire Raid",
		entries = { { kind = "item", ids = { 13454 } }, { kind = "item", ids = { 13512 } } },
	}, "raid")
	In(w)
	eq(Counter(ns).text, "0/1")
	In(w, HYJAL)
	eq(Counter(ns).text, "0/2")
end)

-- Each row's check box: "x" ticked, "-" empty.
local function Checks(rows)
	local out = {}
	for i, row in ipairs(rows) do
		out[i] = row.checked and "x" or "-"
	end
	return table.concat(out)
end

test("buffs: the list is a checklist in a fixed order: ticked when on you, missing dimmed or red", function()
	local w, ns = load({ knownSpells = { 1459 } })
	w:SetGroup("party", { PRIEST })
	Preset(ns, {
		name = "Arcane Dungeon",
		entries = { { kind = "item", ids = { 13454 } }, { kind = "item", ids = { 13512 } } },
	})
	w:SetBags(13454, 2)
	w:GainAura(10157, 200)
	In(w)
	local list = Open(ns)
	ok(list.shown, "open")
	eq(list.title, "Buffs")
	eq(list.subtitle, "Arcane Dungeon  ·  1/5")
	same(Names(list.rows), {
		"Arcane Intellect",
		"Power Word: Fortitude",
		"Divine Spirit",
		"Greater Arcane Elixir",
		"Flask of Supreme Power",
	})
	same(Titles(list), { "PARTY BUFFS", "ITEMS" }, "no self buffs in this list")
	eq(Checks(list.rows), "x----")
	same(list.rows[1].nameColor, { 1, 1, 1, 0.9 }, "a buff on you: white")
	same(list.rows[2].nameColor, { 0.72, 0.72, 0.72, 1 }, "missing, but the priest is here: light grey")
	same(list.rows[4].nameColor, { 0.72, 0.72, 0.72, 1 }, "missing, but in your bags: light grey")
	same(list.rows[5].nameColor, { 1, 0.35, 0.35, 1 }, "missing and none in your bags: red")
	same({ list.rows[1].iconAlpha, list.rows[4].iconAlpha, list.rows[5].iconAlpha }, { 1, 0.5, 1 }, "dimmed icons")
	eq(list.rows[1].hint, "3:20", "time left")
	near(list.rows[1].hintColor[2], 0.7, "amber: running out")
	eq(list.rows[2].hint, VELYNDRA, "who can give it")
	eq(list.heading, "Bags")
	eq(list.rows[4].count, "2")
	eq(list.rows[4].hint, "")
	eq(list.rows[5].count, "0")
	same(list.rows[5].countColor, { 1, 0.35, 0.35, 1 }, "none in your bags: red")
	eq(list.rows[2].count, nil, "a buff has no count")
	w:Advance(1)
	eq(ns.BuffList.Shown().rows[1].hint, "3:19", "it counts down while open")
	w.tooltip = {}
	w:Hover(list.rows[4].frame)
	same({ w.tooltip[1][1], w.tooltip[1][3] }, { "SetOwner", "ANCHOR_RIGHT" }, "towards the middle of the screen")
	same({ w.tooltip[2][1], w.tooltip[2][2] }, { "SetItemByID", 13454 })
	same({ w.tooltip[3][1], w.tooltip[3][2] }, { "AddLine", "Click to use it." })
	w:GainAura(27841, 3600)
	Settle(w)
	list = ns.BuffList.Shown()
	eq(Checks(list.rows), "x-x--", "a row ticks where it is")
	w:SetBags(13454, 0)
	Settle(w)
	same(ns.BuffList.Shown().rows[4].nameColor, { 1, 0.35, 0.35, 1 }, "the last one used: red")
	w:GainAura(10938, 3600)
	w:GainAura(17539, 3600)
	w:GainAura(17628, 7200)
	Settle(w)
	eq(Checks(ns.BuffList.Shown().rows), "xxxxx", "all up")
	w:LoseAura(10157)
	Settle(w)
	list = ns.BuffList.Shown()
	eq(Checks(list.rows), "-xxxx", "a buff that's gone loses its tick")
	eq(list.rows[1].hint, YOU)
	same(list.rows[1].nameColor, { 0.72, 0.72, 0.72, 1 }, "yours to cast: light grey")
	list.close.scripts.OnClick(list.close)
	ok(not ns.BuffList.IsShown(), "its X closes it")
	same(w.env.UISpecialFrames, { "TimmyUIBuffList" }, "Escape closes it")
	Open(ns)
	Open(ns)
	ok(not ns.BuffList.IsShown(), "the counter closes it too")
end)

test("buffs: the window opens in the middle of the screen and stays where you drag it", function()
	local w, ns = load({ knownSpells = { 1459 } })
	In(w)
	local list = Open(ns)
	local frame = list.frame
	local point, relative, relativePoint, x, y = frame:GetPoint(1)
	eq(relative, w.UIParent, "placed on the screen")
	eq(point .. " " .. relativePoint, "TOP CENTER", "by its top edge: it grows downwards")
	same({ x, y }, { 0, math.floor(frame:GetHeight() / 2) }, "in the middle")
	ok(frame.clamped, "kept on the screen")
	ok(frame.dontSave, "not saved over a /reload")
	frame.scripts.OnDragStart(frame)
	frame.center = { 960 + 300, 540 + 100 }
	frame.scripts.OnDragStop(frame)
	local width, height = frame:GetWidth(), frame:GetHeight()
	local dragged = { "TOPLEFT", w.UIParent, "BOTTOMLEFT", 960 + 300 - width / 2, 540 + 100 + height / 2 }
	same({ frame:GetPoint(1) }, dragged, "held by its top left corner")
	w.tooltip = {}
	w:Hover(list.rows[1].frame)
	same({ w.tooltip[1][1], w.tooltip[1][3] }, { "SetOwner", "ANCHOR_LEFT" }, "right of the middle: towards it")
	Open(ns)
	ok(not ns.BuffList.IsShown(), "the counter closes it")
	Open(ns)
	same({ frame:GetPoint(1) }, dragged, "opens where it was")
	w:EnterCombat()
	frame.scripts.OnDragStart(frame)
	ok(not frame.moving, "not in combat")
end)

test("buffs: the window lists self buffs, party buffs, then items with how many are in your bags", function()
	local w, ns = load({
		knownSpells = { 1459, 22783 },
		bags = { [13454] = 2 },
		bank = { [13454] = 40, [13512] = 3 },
		accountBank = { [13512] = 7 },
	})
	w:SetGroup("party", { PRIEST })
	Preset(ns, {
		name = "Arcane Raid",
		entries = {
			{ kind = "item", ids = { 13454 } }, -- Greater Arcane Elixir
			{ kind = "spell", ids = { 22783 } }, -- Mage Armor
			{ kind = "item", ids = { 13512 } }, -- Flask of Supreme Power
		},
	})
	In(w)
	local flask = Row(ns, "Flask of Supreme Power")
	same({ flask.bags, flask.bank, flask.account }, { 0, 3, 7 }, "each apart from the others")
	eq(flask.action, nil, "none in the bags: nothing to use")
	local list = Open(ns)
	same(Titles(list), { "SELF BUFFS", "PARTY BUFFS", "ITEMS" })
	local order = {}
	for i, row in ipairs(list.rows) do
		order[i] = row.category .. " " .. row.name
	end
	same(order, {
		"self Mage Armor",
		"party Arcane Intellect",
		"party Power Word: Fortitude",
		"party Divine Spirit",
		"items Greater Arcane Elixir",
		"items Flask of Supreme Power",
	})
	eq(list.sections[1].y, 0, "the first title at the top")
	ok(list.sections[1].y > list.rows[1].y, "each title over its rows")
	ok(list.rows[1].y > list.sections[2].y and list.sections[2].y > list.rows[2].y)
	eq(list.heading, "Bags")
	eq(list.headingY, list.sections[3].y, "on the items' title line")
	eq(list.headingX, 320 - 6, "over the counts")
	local function Right(region)
		local point, _, relativePoint, x = region:GetPoint(1)
		return point .. " " .. relativePoint .. " " .. x
	end
	local buff, item = list.rows[1].frame, list.rows[5].frame
	eq(Right(item.count), "RIGHT RIGHT -6", "an item's count at the window's right")
	eq(Right(item.hint), "RIGHT RIGHT -46", "its time left before it")
	eq(Right(buff.hint), "RIGHT RIGHT -6", "a buff's time left at the window's right")
	same({ list.frame:GetWidth(), item:GetWidth() }, { 357, 320 }, "a narrow window")
	eq(list.rows[1].icon, 135991)
	same({ list.rows[5].count, list.rows[6].count }, { "2", "0" })
	same(list.rows[6].nameColor, { 1, 0.35, 0.35, 1 }, "none in your bags: red")
	eq(Missing(ns)[1], "Mage Armor")
	eq(Counter(ns).icon, 135991, "the counter shows the window's first missing one")
	w:GainAura(22783, 0)
	w:SetBags(13454, 0)
	Settle(w)
	list = ns.BuffList.Shown()
	eq(list.rows[1].checked, true)
	eq(list.rows[1].hint, "", "a buff without an end: no time")
	eq(list.rows[5].count, "0")
	w:GainAura(17539, 3600)
	Settle(w)
	list = ns.BuffList.Shown()
	same(list.rows[5].countColor, { 1, 1, 1, 0.41 }, "on you: none left is only muted")
	local id = ns.BuffPresets.Assigned("dungeon")
	ns.BuffPresets.RemoveEntry(id, 2) -- Mage Armor
	ns.BuffPresets.AddEntry(id, { kind = "spell", ids = {} }) -- one without a spell yet
	Settle(w)
	list = ns.BuffList.Shown()
	same(Titles(list), { "PARTY BUFFS", "ITEMS" }, "no self buffs left: their title goes")
	same(Names(list.rows), {
		"Arcane Intellect",
		"Power Word: Fortitude",
		"Divine Spirit",
		"Greater Arcane Elixir",
		"Flask of Supreme Power",
	})
end)

test("buffs: the header's button switches the counts between your bags and your banks", function()
	local w, ns = load({
		knownSpells = { 1459 },
		bags = { [13454] = 2 },
		bank = { [13454] = 40 },
		accountBank = { [13454] = 5 },
	})
	Preset(ns, { name = "D", entries = { { kind = "item", ids = { 13454 } }, { kind = "item", ids = { 13512 } } } })
	In(w)
	local list = Open(ns)
	local toggle = list.toggle
	same({ toggle:GetPoint(1) }, { "RIGHT", list.close, "LEFT", -4, 0 }, "beside the X")
	eq(toggle.icon:GetTexture(), "Interface\\Minimap\\Tracking\\Banker", "a click shows the banks")
	near(toggle:GetAlpha(), 0.7, "dim, as the X")
	w.tooltip = {}
	w:Hover(toggle)
	near(toggle:GetAlpha(), 1)
	same({ w.tooltip[2][1], w.tooltip[2][2] }, { "SetText", "Show in banks" })
	w.tooltipOwner = toggle
	toggle.scripts.OnClick(toggle)
	eq(w.tooltip[#w.tooltip - 1][2], "Show in bags", "its tooltip follows")
	eq(ns.db.buffsBanks, true)
	list = ns.BuffList.Shown()
	eq(list.heading, "Banks")
	eq(list.rows[2].count, "45", "your bank and your Warbank together")
	eq(list.rows[3].count, "–")
	same(list.rows[3].countColor, { 1, 1, 1, 0.41 }, "none in a bank isn't red")
	same(list.rows[3].nameColor, { 1, 0.35, 0.35, 1 }, "none in your bags still is")
	eq(toggle.icon:GetAtlas(), "bag-main", "a click shows the bags")
	w:Hover(nil)
	near(toggle:GetAlpha(), 0.7)
	Open(ns)
	Open(ns)
	eq(ns.BuffList.Shown().heading, "Banks", "remembered")
	ns.Profiles.New("Druid")
	ns.Set("buffsBanks", false)
	ns.Profiles.Use("Default")
	eq(ns.BuffList.Shown().heading, "Banks", "each profile its own")
	w.tooltipOwner = nil
	toggle.scripts.OnClick(toggle)
	list = ns.BuffList.Shown()
	eq(list.heading, "Bags")
	eq(list.rows[2].count, "2")
	eq(toggle.icon:GetTexture(), "Interface\\Minimap\\Tracking\\Banker")
end)

test("buffs: the window ends with the list's potions: ticked when in your bags, never counted", function()
	local w, ns = load({
		knownSpells = { 1459 },
		bags = { [13454] = 1, [13443] = 5, [13444] = 2, [12662] = 3 },
		bank = { [250936] = 4 },
		accountBank = { [250937] = 1, [13444] = 20 },
	})
	Preset(ns, {
		name = "Arcane Raid",
		entries = { { kind = "item", ids = { 13454 } } },
		potions = {
			{ ids = { 250937, 250936 } }, -- Major, Superior Spellblasting Potion
			{ ids = {} }, -- one without an item yet
			{ ids = { 13444, 13443 } }, -- Major, Superior Mana Potion
			{ ids = { 20520, 12662 } }, -- Dark Rune, Demonic Rune
		},
	})
	In(w)
	eq(Counter(ns).text, "0/2", "Arcane Intellect and the elixir")
	local list = Open(ns)
	eq(list.subtitle, "Arcane Raid  ·  0/2")
	same(Titles(list), { "PARTY BUFFS", "ITEMS", "POTIONS" })
	same(Names(list.rows), {
		"Arcane Intellect",
		"Greater Arcane Elixir",
		"Major Spellblasting Potion",
		"Major Mana Potion",
		"Demonic Rune",
	}, "each the best one in your bags, or the best")
	eq(Checks(list.rows), "---xx")
	same({ list.rows[3].count, list.rows[4].count, list.rows[5].count }, { "0", "7", "3" }, "any of them counts")
	eq(list.rows[3].category, "potions")
	eq(list.rows[3].icon, 350937)
	same(list.rows[2].nameColor, { 0.72, 0.72, 0.72, 1 }, "the one elixir in your bags: light grey")
	same(list.rows[3].nameColor, { 1, 0.35, 0.35, 1 }, "a potion not in your bags: red")
	same(list.rows[3].countColor, { 1, 0.35, 0.35, 1 })
	same(list.rows[4].nameColor, { 1, 1, 1, 0.9 }, "in your bags: white")
	same(list.rows[4].countColor, { 1, 1, 1, 0.9 })
	same({ list.rows[3].iconAlpha, list.rows[4].iconAlpha }, { 1, 1 })
	same({ list.rows[3].hint, list.rows[4].hint }, { "", "" })
	eq(list.headingY, list.sections[2].y, "one column of counts, named once, over the items")
	w.tooltip = {}
	w:Hover(list.rows[4].frame)
	same({ w.tooltip[2][1], w.tooltip[2][2] }, { "SetItemByID", 13444 })
	eq(w.tooltip[3][1], "Show", "no click to offer")
	eq(list.rows[4].type, nil, "a click doesn't drink it")
	w:GainAura(10157, 3600)
	w:GainAura(17539, 3600)
	Settle(w)
	eq(Counter(ns).text, "2/2", "missing potions don't hold it back")
	ok(Counter(ns).tick)
	w:SetBags(250936, 1)
	w:SetBags(12662, 0)
	Settle(w)
	list = ns.BuffList.Shown()
	eq(Checks(list.rows), "xxxx-", "as your bags change")
	eq(list.rows[3].name, "Superior Spellblasting Potion", "the one you have")
	eq(list.rows[5].name, "Dark Rune", "none: the best")
	list.toggle.scripts.OnClick(list.toggle)
	list = ns.BuffList.Shown()
	same({ list.rows[3].count, list.rows[4].count, list.rows[5].count }, { "5", "20", "–" }, "in your banks")
	eq(Checks(list.rows), "xxxx-", "the ticks stay your bags'")
end)

test("buffs: a list of potions alone keeps the counter, which opens them", function()
	local w, ns = load()
	local id = Preset(ns, { name = "Potions", potions = { { ids = { 13457 } } } })
	In(w)
	same({ Counter(ns).text, Counter(ns).tick }, { "0/0", true })
	local list = Open(ns)
	same(Titles(list), { "POTIONS" })
	same({ list.heading, list.headingY }, { "Bags", 0 }, "the counts named over them")
	same(Names(list.rows), { "Item 13457" })
	w:Advance(0.5)
	same(Names(ns.BuffList.Shown().rows), { "Greater Fire Protection Potion" }, "its name once the game sends it")
	ns.BuffPresets.RemoveEntry(id, 1, "potions")
	Settle(w)
	eq(Counter(ns).text, "0/0", "nothing left: there all the same")
	same(Names(ns.BuffList.Shown().rows), {})
end)

test("buffs: the window fits a raid's whole list; a longer one, or a small screen, scrolls", function()
	local w, ns = load()
	local entries, potions = {}, {}
	for i = 1, 22 do
		entries[i] = { kind = "item", ids = { 13454 } }
	end
	for i = 1, 5 do
		potions[i] = { ids = { 13444 } }
	end
	local id = Preset(ns, { name = "Raid", entries = entries, potions = potions })
	In(w)
	local list = Open(ns)
	local height = 2 * 20 + 8 + 27 * 22 -- titles, the gap between them, rows
	eq(list.scroll:GetHeight(), height)
	eq(list.range, 0, "all in view")
	for _ = 1, 5 do
		ns.BuffPresets.AddEntry(id, { ids = { 13444 } }, "potions")
	end
	Settle(w)
	list = ns.BuffList.Shown()
	eq(list.scroll:GetHeight(), 700)
	eq(list.range, height + 5 * 22 - 700)
	w.UIParent:SetHeight(768)
	ns.Buffs.Refresh()
	eq(ns.BuffList.Shown().scroll:GetHeight(), 537, "at most 70% of the screen")
end)

test("buffs: without the bag atlas, the header's button uses the backpack's texture", function()
	local w, ns = load({ knownSpells = { 1459 }, noAtlases = true }, { buffsBanks = true })
	In(w)
	eq(Open(ns).toggle.icon:GetTexture(), "Interface\\Buttons\\Button-Backpack-Up")
end)

test("buffs: a click uses a missing item, puts an oil on its weapon or casts your own buff", function()
	local w, ns = load({ knownSpells = { 1459 }, equipped = { [16] = 18878 } })
	Preset(ns, {
		name = "D",
		entries = {
			{ kind = "item", ids = { 13454 } },
			{ kind = "weapon", slot = "main", ids = { 20749 } },
			{ kind = "item", ids = { 13512 } },
		},
	})
	w:SetBags(13454, 1)
	w:SetBags(20749, 1)
	w:SetGroup("party", { PRIEST })
	In(w)
	local rows = Open(ns).rows
	same(Names(rows), {
		"Arcane Intellect",
		"Power Word: Fortitude",
		"Divine Spirit",
		"Greater Arcane Elixir",
		"Brilliant Wizard Oil  |cff8c8c8cMain hand|r",
		"Flask of Supreme Power",
	})
	same({ rows[1].type, rows[1].spell, rows[1].unit }, { "spell", "Arcane Intellect", "player" }, "cast on you")
	eq(rows[2].type, nil, "the priest's to give")
	same({ rows[4].type, rows[4].item }, { "item", "item:13454" })
	same({ rows[5].type, rows[5].macrotext }, { "macro", "/use item:20749\n/use 16" })
	eq(rows[6].type, nil, "none in bags")
	local row = rows[1].frame
	ok(row.protected, "the game's secure action button")
	eq(row:GetAttribute("useOnKeyDown"), false, "acts on the click's release")
	same(row.clickButtons, { "LeftButtonUp" })
	w:GainAura(10157, 3600)
	Settle(w)
	rows = ns.BuffList.Shown().rows
	same({ rows[1].name, rows[1].checked }, { "Arcane Intellect", true })
	eq(rows[1].type, nil, "an hour left: no click")
	w:GainAura(10157, 120)
	w:LoseAura(10157)
	w:GainAura(10157, 120)
	Settle(w)
	rows = ns.BuffList.Shown().rows
	eq(rows[1].type, "spell", "running out: a click renews it")
end)

-- A list whose every row has a click, in use everywhere: your own Arcane Intellect, an elixir and an oil.
local function Clickable()
	local w, ns = load({
		knownSpells = { 1459 },
		equipped = { [16] = 18878 },
		bags = { [13454] = 3, [20749] = 1 },
	}, { buffsEverywhere = true })
	ns.BuffPresets.Use(Preset(ns, {
		name = "D",
		entries = { { kind = "item", ids = { 13454 } }, { kind = "weapon", slot = "main", ids = { 20749 } } },
	}))
	Settle(w)
	return w, ns
end

-- What the game does as you click every row of the open list.
local function ClickAll(w, ns)
	w.secureActions = {}
	for _, row in ipairs(ns.BuffList.Shown().rows) do
		row.frame:Press()
	end
	return w.secureActions
end
local CAST, ALL = { "spell" }, { "spell", "item", "/use item:20749\n/use 16" }

-- The padlock as it looks, such as "shut white dim": its shackle, colour and strength.
local function Padlock(ns)
	local lock = ns.BuffList.Shown().lock
	local leg, color = select(5, lock.pieces[2]:GetPoint(1)), {}
	for index, piece in ipairs(lock.pieces) do
		color[index] = ({ [1] = "white", [0.7] = "amber", [0.35] = "red" })[piece.color[2]]
		eq(color[index], color[1], "one colour")
	end
	local strength = ({ [0.7] = "dim", [1] = "bright" })[lock:GetAlpha()]
	return ("%s %s %s"):format(({ [10] = "shut", [13] = "open" })[leg], color[1], strength)
end

test("buffs: outside dungeons and raids the list opens locked: a click uses up no item until you unlock it", function()
	local w, ns = Clickable()
	local list = Open(ns)
	local lock = list.lock
	same({ lock:GetPoint(1) }, { "RIGHT", list.toggle, "LEFT", -4, 0 }, "beside the bags and banks button")
	ok(list.locked)
	eq(Padlock(ns), "shut white dim")
	same(ClickAll(w, ns), CAST, "your own buff costs nothing: still cast")
	eq(Padlock(ns), "shut red bright", "it held a click back")
	w:Advance(0.9)
	eq(Padlock(ns), "shut white dim", "red for a moment only")
	w:Hover(list.rows[2].frame)
	same(w.tooltip[#w.tooltip - 1], { "AddLine", "Locked: click the padlock at the top to use items.", 1, 0.7, 0.2 })
	w:Hover(list.rows[1].frame)
	eq(w.tooltip[#w.tooltip - 1][2], "Click to cast it on you.", "nothing locked about a cast")
	w:Hover(lock)
	eq(w.tooltip[#w.tooltip - 1][2], "Locked: clicking an item won't use it. Click to unlock.")
	ns.Buffs.Refresh()
	eq(Padlock(ns), "shut white bright", "under the mouse, also as the window refreshes")
	w.tooltipOwner = lock
	lock:Press()
	eq(w.tooltip[#w.tooltip - 1][2], "Unlocked: clicking an item uses it. Click to lock.", "its tooltip follows")
	w:Hover(nil)
	eq(Padlock(ns), "open amber bright", "items can be used out here")
	same(ClickAll(w, ns), ALL, "unlocked: the elixir and the oil too")
	eq(Padlock(ns), "open amber bright")
	w:Advance(3)
	w:SetBags(13454, 2)
	Settle(w)
	same(ClickAll(w, ns), ALL, "stays unlocked while the window is open")
	Open(ns)
	Open(ns)
	ok(ns.BuffList.Shown().locked, "opened again: locked again")
	same(ClickAll(w, ns), CAST)
	w:SetBags(13454, 1)
	Settle(w)
	same(ClickAll(w, ns), CAST, "a change of your bags doesn't unlock it")
end)

test("buffs: in a dungeon or a raid the list is unlocked; locking it there lasts until you zone", function()
	local w, ns = Clickable()
	In(w)
	Open(ns)
	eq(Padlock(ns), "open white dim", "as usual in here: not amber")
	same(ClickAll(w, ns), ALL)
	local lock = ns.BuffList.Shown().lock
	lock:Press()
	same(ClickAll(w, ns), CAST, "locked by hand")
	Open(ns)
	Open(ns)
	same(ClickAll(w, ns), CAST, "closing the window doesn't unlock it")
	w:EnterCombat()
	w:LeaveCombat()
	w:Advance(1.5)
	Open(ns)
	same(ClickAll(w, ns), CAST, "nor does a fight")
	In(w, HYJAL)
	ok(not ns.BuffList.Shown().locked, "a raid: unlocked")
	same(ClickAll(w, ns), ALL, "the open window follows")
	w:Zone(nil)
	Settle(w)
	same(ClickAll(w, ns), CAST, "back outside: locked")
	In(w, { name = "Warsong Gulch", type = "pvp", map = 489 })
	same(ClickAll(w, ns), CAST, "a battleground is neither a dungeon nor a raid")
end)

test("buffs: a click on a row with nothing to use doesn't light the padlock", function()
	local w, ns = load({ knownSpells = { 1459 } }, { buffsEverywhere = true })
	w:SetGroup("party", { PRIEST })
	ns.BuffPresets.Use(ns.BuffPresets.Add({
		name = "D",
		entries = { { kind = "item", ids = { 13512 } } }, -- a flask you don't have
		potions = { { ids = { 13444 } } },
	}))
	w:SetBags(13444, 5)
	Settle(w)
	same(Names(Open(ns).rows), {
		"Arcane Intellect",
		"Power Word: Fortitude",
		"Divine Spirit",
		"Flask of Supreme Power",
		"Major Mana Potion",
	})
	same(ClickAll(w, ns), CAST)
	eq(Padlock(ns), "shut white dim")
end)

test("buffs: the list closes as a fight starts, can't open in one, and stays closed after", function()
	local w, ns = load({ knownSpells = { 1459 } })
	In(w)
	Open(ns)
	ok(ns.BuffList.IsShown())
	w:EnterCombat()
	ok(not ns.BuffList.IsShown(), "closed as the fight starts")
	local button = ns.Buffs.Button()
	button.scripts.OnClick(button, "LeftButton")
	ok(not ns.BuffList.IsShown(), "not in combat")
	w:LeaveCombat()
	w:Advance(1.5)
	ok(Counter(ns).shown)
	ok(not ns.BuffList.IsShown(), "stays closed after the fight")
	Open(ns)
	ok(ns.BuffList.IsShown())
	-- Should addon code be late, the game itself closes it as combat starts.
	w.combatLockdown = true
	w:RunStateDrivers()
	ok(not ns.BuffList.IsShown(), "the game closes it")
	w.combatLockdown = false
	w:RunStateDrivers()
	ok(not ns.BuffList.IsShown(), "and doesn't open it again")
end)

test("buffs: the counter moves with the others and resets to its spot", function()
	local w, ns = load({ knownSpells = { 1459 } })
	In(w)
	ns.Mover.Unlock()
	local box
	for _, child in ipairs({ ns.Buffs.Frame():GetChildren() }) do
		if child.spec then
			box = child
		end
	end
	ok(box and box:IsShown(), "a box while moving")
	eq(box.label:GetText(), "Buffs (in dungeons and raids)")
	ns.Mover.Lock()
	ns.Set("buffsX", 100)
	ns.Set("buffsY", -50)
	eq(select(4, ns.Buffs.Frame():GetPoint(1)), 100)
	ns.Buffs.ResetPosition()
	eq(ns.db.buffsX, -360)
	eq(ns.db.buffsY, 120)
end)

-- A list with an elixir, two foods (alternatives), an oil, a class buff by its spell, and potions.
local SHOPPING = {
	name = "Arcane Raid",
	entries = {
		{ kind = "item", ids = { 13454 } }, -- Greater Arcane Elixir
		{ kind = "item", ids = { 13935, 13931 } }, -- Baked Salmon or Nightfin Soup
		{ kind = "weapon", slot = "main", ids = { 20749 } }, -- Brilliant Wizard Oil
		{ kind = "spell", ids = { 1459 } }, -- Arcane Intellect
	},
	potions = { { ids = { 13444 } }, { ids = { 20520, 12662 } } }, -- Major Mana Potion; a rune
}

local function Terms(search)
	local names = {}
	for index, term in ipairs(search.terms) do
		names[index] = term.searchString
		ok(term.isExact, term.searchString .. ": its exact name")
	end
	return names
end

test("buffs: with the auction house open, Shop searches Auctionator for the whole list", function()
	local w, ns = load({ knownSpells = { 1459 } })
	w:InstallAuctionator({})
	In(w)
	Preset(ns, SHOPPING)
	Settle(w)
	ok(Open(ns).shop == nil, "no Shop with the auction house closed")
	local height = ns.BuffList.Shown().frame:GetHeight()
	w:OpenAuctionHouse()
	local shown = ns.BuffList.Shown()
	ok(shown.shop ~= nil, "Shop, the auction house open")
	eq(shown.frame:GetHeight(), height + 32, "on a line of its own")
	w.printed = {}
	shown.shop:Click()
	eq(#w.auctionSearches, 1)
	eq(w.auctionSearches[1].caller, "Grey Tools: Arcane Raid", "the list's name in Auctionator")
	same(Terms(w.auctionSearches[1]), {
		"Greater Arcane Elixir",
		"Baked Salmon",
		"Nightfin Soup",
		"Brilliant Wizard Oil",
		"Major Mana Potion",
		"Dark Rune",
		"Demonic Rune",
	}, "its items and oils with every alternative, its potions; no spells")
	eq(#w.printed, 0)
	-- The auction house closed: no Shop; opened with the window open already: at once.
	w:CloseAuctionHouse()
	eq(ns.BuffList.Shown().shop, nil)
	eq(ns.BuffList.Shown().frame:GetHeight(), height)
	w:OpenAuctionHouse()
	ok(ns.BuffList.Shown().shop ~= nil)
end)

test(
	"buffs: Shop needs Auctionator and a list; soulbound items are left out, names not loaded yet asked for",
	function()
		local w, ns = load({ knownSpells = { 1459 } })
		In(w)
		Preset(ns, {
			name = "Oils",
			entries = { { kind = "item", ids = { 13454 } }, { kind = "weapon", slot = "main", ids = { 20748 } } },
			potions = { { ids = { 13444 } } },
		})
		Settle(w)
		w:OpenAuctionHouse()
		eq(Open(ns).shop, nil, "no Auctionator: no Shop")
		w:InstallAuctionator({})
		ns.BuffList.Update(ns.Buffs.Result())
		ok(ns.BuffList.Shown().shop ~= nil, "Auctionator there")
		-- A potion bound when picked up, and an oil whose name the game hasn't loaded.
		w.itemInfo[13444] = { bind = 1 }
		w.printed = {}
		ns.BuffList.Shown().shop:Click()
		same(Terms(w.auctionSearches[1]), { "Greater Arcane Elixir" })
		eq(w.printed[1], "|cff4fb3ffGrey Tools|r: " .. ns.L.BUFFS_SHOP_LOADING:format(1))
		ok((" " .. table.concat(w.itemRequests, " ") .. " "):find(" 20748 ", 1, true), "its name asked for")
		w.itemCache[20748] = true
		ns.BuffList.Shown().shop:Click()
		same(Terms(w.auctionSearches[2]), { "Greater Arcane Elixir", "Brilliant Mana Oil" }, "once it's loaded")
		-- Auctionator refusing the search: chat says so, nothing breaks.
		w.env.Auctionator.API.v1.MultiSearchAdvanced = function()
			error("no")
		end
		w.printed = {}
		ns.BuffList.Shown().shop:Click()
		eq(w.printed[1], "|cff4fb3ffGrey Tools|r: " .. ns.L.BUFFS_SHOP_FAILED)
		-- A list with nothing to buy.
		ns.BuffPresets.Use(
			ns.BuffPresets.Add({ name = "Buffs only", entries = { { kind = "spell", ids = { 1459 } } } })
		)
		Settle(w)
		w.printed = {}
		ns.BuffList.Shown().shop:Click()
		eq(w.printed[1], "|cff4fb3ffGrey Tools|r: " .. ns.L.BUFFS_SHOP_EMPTY)
		-- No list in use: no Shop.
		ns.BuffPresets.Use(nil)
		Settle(w)
		ns.BuffList.Update(ns.Buffs.Result())
		eq(ns.BuffList.Shown().shop, nil)
	end
)
