-- Buffs: presets (what a kind of run wants), each profile's own with its picks, how saved data
-- is cleaned and moved, and export strings.

local function Changes(ns)
	local count = { n = 0 }
	ns.On("BUFF_PRESETS_CHANGED", function()
		count.n = count.n + 1
	end)
	return count
end

test("buff presets: add, copy, rename and remove; IDs are never reused; names stay unique", function()
	local _, ns = load()
	local P = ns.BuffPresets
	local a = P.Add({ name = "Arcane Dungeon" })
	local b = P.Add({ name = "arcane dungeon" })
	eq(P.Get(b).name, "arcane dungeon (2)", "names are unique whatever their case")
	local c = P.Copy(a)
	eq(P.Get(c).name, "Arcane Dungeon (3)")
	ok(P.Rename(a, "  Arcane Raid  "))
	eq(P.Get(a).name, "Arcane Raid", "trimmed")
	ok(not P.Rename(a, "   "), "an empty name isn't taken")
	eq(P.Get(a).name, "Arcane Raid")
	ok(P.Rename(b, "Arcane Raid"))
	eq(P.Get(b).name, "Arcane Raid (2)")
	ok(P.Remove(a))
	eq(P.Get(a), nil)
	local d = P.Add({ name = "Frost" })
	ok(d > c, "a new ID, not a removed one")
	local long = P.Add({ name = string.rep("a", 40) })
	eq(P.Get(long).name, string.rep("a", 32), "32 letters at most")
	local again = P.Add({ name = string.rep("a", 40) })
	eq(P.Get(again).name, string.rep("a", 28) .. " (2)", "room made for the number")
	eq(P.Get(P.Add({ name = "Fire|cffff0000Red|r" })).name, "Firecffff0000Redr", "no escape codes")
	eq(P.Get(P.Add({})).name, "New list")
end)

test("buff presets: entries are added, changed, moved and removed, within their limits", function()
	local _, ns = load()
	local P = ns.BuffPresets
	local id = P.Add({ name = "D" })
	eq(P.AddEntry(id, { kind = "item", ids = { 13454 } }), 1)
	eq(P.AddEntry(id, { kind = "weapon", ids = { 20749 } }), 2)
	eq(P.AddEntry(id, { kind = "nope" }), nil, "unknown kinds aren't taken")
	local entries = P.Get(id).entries
	eq(entries[2].slot, "main", "a weapon's slot: the main hand unless given")
	local first = entries[1]
	ok(P.UpdateEntry(id, 1, { kind = "spell", ids = { 22888, 22888, 1 } }))
	ok(entries[1] == first, "the same table")
	same(first.ids, { 22888, 1 }, "no duplicates")
	eq(first.slot, nil, "only weapons have a slot")
	ok(P.UpdateEntry(id, 2, { slot = "off" }))
	eq(entries[2].slot, "off")
	ok(not P.UpdateEntry(id, 2, { kind = "bogus" }))
	eq(entries[2].kind, "weapon")
	local many = {}
	for i = 1, 25 do
		many[i] = 1000 + i
	end
	P.UpdateEntry(id, 1, { ids = many })
	eq(#entries[1].ids, 20, "20 IDs at most")
	ok(P.MoveEntry(id, 1, 1))
	eq(entries[1].kind, "weapon")
	ok(not P.MoveEntry(id, 2, 1), "not past the end")
	ok(P.RemoveEntry(id, 1))
	eq(#entries, 1)
	for _ = 1, 39 do
		P.AddEntry(id, { kind = "spell", ids = { 22888 } })
	end
	eq(#entries, 40)
	eq(P.AddEntry(id, { kind = "spell", ids = { 22888 } }), nil, "40 entries at most")
	ok(P.HasItem(20749) == false, "spells aren't items")
	P.AddEntry(P.Add({ name = "E" }), { kind = "item", ids = { 13931 } })
	ok(P.HasItem(13931))
end)

-- A list's potions as "first ID, second ID..." each.
local function Potions(preset)
	local out = {}
	for i, potion in ipairs(preset.potions) do
		out[i] = table.concat(potion.ids, ", ")
	end
	return out
end

test("buff presets: potions are a list of their own, beside the entries", function()
	local _, ns = load()
	local P = ns.BuffPresets
	local id = P.Add({ name = "D", entries = { { kind = "item", ids = { 13454 } } } })
	local preset = P.Get(id)
	eq(#preset.potions, 0, "none at first")
	local changes = Changes(ns)
	eq(P.AddEntry(id, { kind = "potion", ids = { 13444, 13443 } }, "potions"), 1)
	eq(P.AddEntry(id, { ids = { 20520, 12662, 20520 } }, "potions"), 2)
	same(Potions(preset), { "13444, 13443", "20520, 12662" }, "no duplicates")
	eq(changes.n, 2)
	ok(P.HasItem(12662), "their names matter too")
	ok(not P.HasItem(250937))
	local first = preset.potions[1]
	ok(P.UpdateEntry(id, 1, { ids = { 250937 }, kind = "weapon", slot = "off" }, "potions"))
	ok(preset.potions[1] == first, "the same table")
	eq(first.ids[1], 250937)
	eq(first.kind, "potion", "a potion stays one")
	eq(first.slot, nil)
	ok(P.MoveEntry(id, 2, -1, "potions"))
	same(Potions(preset), { "20520, 12662", "250937" })
	ok(not P.MoveEntry(id, 2, 1, "potions"), "not past the end")
	ok(not P.RemoveEntry(id, 3, "potions"))
	ok(P.RemoveEntry(id, 1, "potions"))
	same(Potions(preset), { "250937" })
	eq(#preset.entries, 1, "the entries as they were")
	eq(preset.entries[1].ids[1], 13454)
	eq(changes.n, 5, "each change announced once")
	for _ = 1, 19 do
		ok(P.AddEntry(id, { ids = {} }, "potions"))
	end
	eq(#preset.potions, 20)
	eq(P.AddEntry(id, { ids = { 13444 } }, "potions"), nil, "20 potions at most")
	eq(P.AddEntry(id, { kind = "item", ids = {} }), 2, "the entries have their own limit")
	eq(P.AddEntry(999, { ids = {} }, "potions"), nil, "no such list")
	eq(P.UpdateEntry(999, 1, { ids = {} }, "potions"), false)
end)

test("buff presets: copies, reloads and export strings keep the potions", function()
	local w, ns = load()
	local P = ns.BuffPresets
	local id = P.Add({ name = "D", potions = { { ids = { 13444, 13443 } }, { ids = { 20520 } } } })
	local copy = P.Get(P.Copy(id))
	same(Potions(copy), { "13444, 13443", "20520" })
	P.RemoveEntry(copy.id, 1, "potions")
	same(Potions(P.Get(id)), { "13444, 13443", "20520" }, "a copy of its own")
	same(Potions(P.Get(P.Import(P.Export(id)))), { "13444, 13443", "20520" })
	local old = P.Get(P.Import(World.ShareString({ v = 1, name = "From 0.1.5" })))
	eq(#old.potions, 0, "a string from before potions")
	local _, again = load(nil, w.env.TimmyUIDB)
	same(Potions(again.BuffPresets.Get(id)), { "13444, 13443", "20520" })
	same(Potions(again.BuffPresets.Get(copy.id)), { "20520" })
end)

test("buff presets: saved potions are cleaned when they load", function()
	local many = {}
	for i = 1, 25 do
		many[i] = { ids = { 1000 + i } }
	end
	local _, ns = load(nil, {
		profiles = {
			Default = {
				buffPresets = {
					{ id = 1, name = "A", potions = { { ids = { 13444, "x", -5, 1.5 } }, "junk", { kind = "item" } } },
					{ id = 2, name = "B", potions = many },
					{ id = 3, name = "C", potions = "junk" },
				},
			},
		},
	})
	local a, b, c = unpack(ns.BuffPresets.All())
	same(Potions(a), { "13444", "" }, "only item IDs; one without any is still being made")
	eq(a.potions[2].kind, "potion")
	eq(#b.potions, 20, "20 at most")
	eq(#c.potions, 0)
end)

test("buff presets: party buffs are kept only where they differ from the class defaults", function()
	local _, ns = load()
	local P = ns.BuffPresets
	local id = P.Add({ name = "D" })
	local preset = P.Get(id)
	ok(P.Party(preset, "intellect", "MAGE"), "a mage expects Arcane Intellect")
	ok(not P.Party(preset, "intellect", "WARRIOR"), "a warrior doesn't")
	ok(P.Party(preset, "spirit", "PRIEST"))
	ok(not P.Party(preset, "thorns", "MAGE"))
	P.SetParty(id, "intellect", true, "MAGE")
	eq(preset.party.intellect, nil, "the default: not stored")
	P.SetParty(id, "thorns", true, "MAGE")
	eq(preset.party.thorns, true)
	P.SetParty(id, "intellect", false, "MAGE")
	eq(preset.party.intellect, false)
	ok(not P.Party(preset, "intellect", "MAGE"))
	same(P.WantedBlessings(preset, "MAGE"), { "kings", "wisdom" })
	same(P.WantedBlessings(preset, "ROGUE"), { "kings", "might" })
	P.SetBlessing(id, "might", true, "MAGE")
	same(preset.blessings, { "kings", "wisdom", "might" })
	P.SetBlessing(id, "might", false, "MAGE")
	eq(preset.blessings, nil, "back to the default")
	P.SetBlessing(id, "kings", false, "MAGE")
	same(preset.blessings, { "wisdom" })
	same(P.WantedBlessings(preset, "WARRIOR"), { "wisdom" }, "a preset's own blessings apply to anyone")
	ok(P.ResetParty(id))
	eq(next(preset.party), nil)
	eq(preset.blessings, nil)
end)

test("buff presets: the profile picks one for dungeons and one for raids; removing one drops its picks", function()
	local w, ns = load()
	local P = ns.BuffPresets
	local a = P.Add({ name = "A" })
	local b = P.Add({ name = "B" })
	eq(P.Context(), "dungeon")
	ok(P.Assign("dungeon", a))
	ok(P.Assign("raid", b))
	ok(not P.Assign("raid", 999), "no such preset")
	ok(not P.Assign("battleground", a), "dungeons and raids only")
	eq(P.Assigned("dungeon"), a)
	eq(P.Active(), P.Get(a))
	w.group = "raid"
	eq(P.Context(), "raid", "in a raid group, outside instances")
	w:Zone({ name = "The Deadmines", type = "party", map = 36 })
	eq(P.Context(), "dungeon", "inside, the instance decides")
	P.Remove(a)
	eq(P.Assigned("dungeon"), nil, "its pick goes")
	eq(P.Assigned("raid"), b)
	local _, profile = ns.Profiles.Current()
	eq(profile.buffPicks.raid, b, "saved in the profile")
	eq(w.env.TimmyUIDB.buffPicks, nil, "not on the account")
	P.Remove(b)
	eq(next(profile.buffPicks), nil, "none picked: nothing kept")
	ok(not P.Remove(b), "gone already")
	profile.buffPicks.dungeon = 999
	eq(P.Assigned("dungeon"), nil, "a pick of a list that's gone counts as none")
end)

test("buff presets: each profile has its own lists and picks; switching profiles switches them", function()
	local w, ns = load()
	local P = ns.BuffPresets
	local changes = Changes(ns)
	local arcane = P.Add({ name = "Arcane Dungeon" })
	P.Assign("dungeon", arcane)
	ns.Profiles.New("Druid")
	eq(P.Get(arcane).name, "Arcane Dungeon", "a new profile starts as a copy of the one in use")
	eq(P.Assigned("dungeon"), arcane)
	P.Remove(arcane)
	local feral = P.Add({ name = "Feral Raid" })
	P.Assign("raid", feral)
	local before = changes.n
	ok(ns.Profiles.Use("Default"))
	ok(changes.n > before, "the counter and the Lists tab hear of it")
	eq(#P.All(), 1)
	eq(P.All()[1].name, "Arcane Dungeon", "Default's own")
	eq(P.Assigned("dungeon"), arcane)
	eq(P.Assigned("raid"), nil)
	ok(ns.Profiles.Use("Druid"))
	eq(#P.All(), 1)
	eq(P.All()[1].name, "Feral Raid")
	eq(P.Assigned("dungeon"), nil)
	eq(P.Assigned("raid"), feral)
	eq(ns.Profiles.Get("Default").buffPresets[1].name, "Arcane Dungeon", "saved in each profile")
	eq(w.env.TimmyUIDB.buffPresets, nil, "none on the account")
	local _, again = load(nil, w.env.TimmyUIDB)
	eq(again.BuffPresets.All()[1].name, "Feral Raid", "kept over a reload")
	eq(again.BuffPresets.Assigned("raid"), feral)
end)

test("buff presets: Copy from brings another profile's lists; Reset leaves none", function()
	local _, ns = load()
	local P = ns.BuffPresets
	local raid = P.Add({ name = "Arcane Raid" })
	P.Assign("raid", raid)
	ns.Profiles.New("Alt")
	ok(ns.Profiles.Reset())
	eq(#P.All(), 0, "Reset: no lists")
	eq(P.Assigned("raid"), nil)
	eq(P.Add({ name = "Fresh" }), 1)
	ok(ns.Profiles.CopyFrom("Default"))
	eq(#P.All(), 1, "in place of its own")
	eq(P.All()[1].name, "Arcane Raid")
	eq(P.Assigned("raid"), raid, "with its picks")
	P.Rename(raid, "Mine")
	eq(ns.Profiles.Get("Default").buffPresets[1].name, "Arcane Raid", "a copy")
end)

-- Saved variables of TimmyUI 0.1.1: buff lists on the account, each character's picks by GUID.
local function From011(fields)
	local sv = {
		schema = 3,
		buffPresets = { { id = 2, name = "Arcane Dungeon" }, { id = 4, name = "Arcane Raid" } },
		buffPresetNext = 5,
		profiles = { Default = { hold = 4 }, ["Tim Ashvale"] = {}, Druid = {} },
		defaultProfile = "Default",
	}
	for key, value in pairs(fields) do
		sv[key] = value
	end
	return sv
end

local function Names(ns, profile)
	local names = {}
	for i, preset in ipairs(ns.Profiles.Get(profile).buffPresets) do
		names[i] = preset.id .. " " .. preset.name
	end
	return names
end

test("buff presets: from 0.1.1, the account's lists go to the profiles whose characters picked one", function()
	local w, ns = load(
		nil,
		From011({
			buffPresetFor = { ["Player-4372-00000001"] = { dungeon = 4, raid = 4 } },
			profileKeys = { ["Player-4372-00000001"] = "Tim Ashvale", ["Player-4372-00000002"] = "Druid" },
		})
	)
	local P = ns.BuffPresets
	eq(ns.Profiles.Current(), "Tim Ashvale")
	same(Names(ns, "Tim Ashvale"), { "2 Arcane Dungeon", "4 Arcane Raid" }, "the same lists, their IDs kept")
	eq(P.Assigned("dungeon"), 4, "with this character's picks")
	eq(P.Assigned("raid"), 4)
	eq(P.Add({ name = "Next" }), 5, "IDs go on from where they were")
	same(Names(ns, "Druid"), {}, "no character of it picked one: it starts with none")
	same(Names(ns, "Default"), {})
	eq(ns.Profiles.Get("Default").hold, 4, "its settings as they were")
	local db = w.env.TimmyUIDB
	eq(db.buffPresets, nil, "none left on the account")
	eq(db.buffPresetNext, nil)
	eq(db.buffPresetFor, nil)
	eq(db.buffPicks, nil)
end)

test(
	"buff presets: from 0.1.1, a character without a profile of its own picked for the one new characters use",
	function()
		local _, ns = load(
			nil,
			From011({
				buffPresetFor = {
					["Player-4372-00000009"] = { raid = 2 },
					["Player-4372-00000008"] = { dungeon = 2 },
					["Player-4372-00000007"] = "junk",
				},
				profileKeys = { ["Player-4372-00000009"] = "Druid" },
				defaultProfile = "Tim Ashvale",
			})
		)
		same(Names(ns, "Tim Ashvale"), { "2 Arcane Dungeon", "4 Arcane Raid" })
		same(Names(ns, "Druid"), { "2 Arcane Dungeon", "4 Arcane Raid" }, "each profile a character of picked in")
		same(Names(ns, "Default"), {})
		local mine, druid = ns.Profiles.Get("Tim Ashvale").buffPicks, ns.Profiles.Get("Druid").buffPicks
		eq(mine.dungeon, 2, "each with its character's picks")
		eq(mine.raid, nil)
		eq(druid.dungeon, nil)
		eq(druid.raid, 2)
		ok(ns.Profiles.Get("Druid").buffPresets[1] ~= ns.Profiles.Get("Tim Ashvale").buffPresets[1], "copies")
	end
)

test("buff presets: from 0.1.1, two characters of one profile: the first one's picks", function()
	local _, ns = load(
		nil,
		From011({
			buffPresetFor = { ["Player-4372-00000003"] = { raid = 4 }, ["Player-4372-00000002"] = { dungeon = 2 } },
			profileKeys = { ["Player-4372-00000002"] = "Druid", ["Player-4372-00000003"] = "Druid" },
		})
	)
	local picks = ns.Profiles.Get("Druid").buffPicks
	eq(picks.dungeon, 2)
	eq(picks.raid, nil)
end)

test("buff presets: from 0.1.1, when no profile was picked in, every profile gets the lists", function()
	local _, ns = load(
		nil,
		From011({
			buffPresetFor = { ["Player-4372-00000005"] = { dungeon = 2 } },
			profileKeys = { ["Player-4372-00000005"] = "Gone" },
		})
	)
	for _, name in ipairs({ "Default", "Druid", "Tim Ashvale" }) do
		same(Names(ns, name), { "2 Arcane Dungeon", "4 Arcane Raid" }, name)
		eq(next(ns.Profiles.Get(name).buffPicks), nil, "the picks of a profile that's gone go")
	end
	local _, none = load(nil, From011({ buffPresets = {} }))
	same(Names(none, "Default"), {}, "no lists: nothing to move")
end)

test("buff presets: a profile with lists of its own keeps them; the account's join them", function()
	-- TimmyUI 0.1.1 ran after a later one (its lists on the account again, the profiles' kept).
	local _, ns = load(
		nil,
		From011({
			buffPresets = { { id = 1, name = "Arcane Raid" }, { id = 2, name = "Made meanwhile" } },
			buffPresetNext = 3,
			buffPresetFor = {
				["Player-4372-00000001"] = { dungeon = 2 },
				["Player-4372-00000002"] = { dungeon = 1 },
			},
			profiles = {
				Default = {
					buffPresets = { { id = 1, name = "Arcane Raid" } },
					buffPresetNext = 2,
					buffPicks = { raid = 1 },
				},
				Druid = { buffPresets = {}, buffPresetNext = 1, buffPicks = {} },
			},
			profileKeys = { ["Player-4372-00000002"] = "Druid" },
		})
	)
	same(Names(ns, "Default"), { "1 Arcane Raid", "3 Arcane Raid (2)", "2 Made meanwhile" })
	eq(ns.BuffPresets.Assigned("raid"), 1, "its own picks")
	eq(ns.BuffPresets.Assigned("dungeon"), nil)
	eq(ns.BuffPresets.Add({ name = "Next" }), 4)
	same(Names(ns, "Druid"), { "1 Arcane Raid", "2 Made meanwhile" }, "one without lists takes them as they were")
	eq(ns.Profiles.Get("Druid").buffPicks.dungeon, 1, "with its character's picks")
end)

-- The potions of built-in preset `name`.
local function BuiltIn(ns, name)
	for _, template in ipairs(ns.BuffData.TEMPLATES) do
		if template.name == name then
			return Potions(template.preset)
		end
	end
	error("no built-in preset " .. name)
end

test("buff presets: from 0.1.5, lists named after a built-in preset get its potions, once", function()
	local saved = {
		profiles = {
			Default = {
				buffPresets = {
					{ id = 1, name = "Arcane Mage: Raid", entries = { { kind = "item", ids = { 13454 } } } },
					{ id = 2, name = "Arcane Mage: Raid (2)" },
					{ id = 3, name = "My raid" },
					{ id = 4, name = "Arcane Mage: Dungeon", potions = { { ids = { 13444 } } } },
				},
			},
			Shaman = { buffPresets = { { id = 1, name = "Elemental Shaman: Raid" } } },
			Broken = { buffPresets = { "junk", { id = 1 } } },
			Empty = {},
		},
		defaultProfile = "Default",
	}
	local w, ns = load(nil, saved)
	local P = ns.BuffPresets
	local raid = BuiltIn(ns, "Arcane Mage: Raid")
	eq(raid[1], "250937, 250936", "Spellblasting first")
	same(Potions(P.Get(1)), raid)
	eq(#P.Get(1).entries, 1, "its entries as they were")
	same(Potions(P.Get(2)), raid, "a copy of it too")
	eq(#P.Get(3).potions, 0, "a list of your own starts without")
	same(Potions(P.Get(4)), { "13444" }, "one that has them keeps them")
	local shaman = ns.Profiles.Get("Shaman").buffPresets[1]
	same(Potions(shaman), BuiltIn(ns, "Elemental Shaman: Raid"), "in every profile")
	eq(#ns.Profiles.Get("Broken").buffPresets, 1)
	P.UpdateEntry(1, 1, { ids = { 13444 } }, "potions")
	for _ = 1, #raid do
		P.RemoveEntry(2, 1, "potions")
	end
	same(BuiltIn(ns, "Arcane Mage: Raid"), raid, "the built-in preset isn't the list's")
	local _, again = load(nil, w.env.TimmyUIDB)
	eq(#again.BuffPresets.Get(2).potions, 0, "removed for good")
	eq(Potions(again.BuffPresets.Get(1))[1], "13444", "changed for good")
end)

test("buff presets: lists from before profiles had them get their potions too", function()
	local _, ns = load(nil, From011({ buffPresets = { { id = 1, name = "Frost Mage: Dungeon" } } }))
	local frost = BuiltIn(ns, "Frost Mage: Dungeon")
	same(Potions(ns.Profiles.Get("Druid").buffPresets[1]), frost, "on the account until 0.1.1")
	same(Potions(ns.Profiles.Get("Default").buffPresets[1]), frost)
	local _, older = load(nil, { schema = 1, buffPresets = { { id = 1, name = "Frost Mage: Dungeon" } } })
	same(Potions(older.BuffPresets.Get(1)), frost, "before there were profiles")
end)

test("buff presets: saved presets and picks are cleaned when they load", function()
	local _, ns = load(nil, {
		buffPresets = {
			{
				id = 7,
				name = "Good|cffff0000 red|r",
				party = { intellect = false, bogus = true, thorns = "yes" },
				blessings = { "kings", "salvation", "kings", "might", "wisdom" },
				entries = {
					{ kind = "item", ids = { 13454, "x", -5, 1.5 } },
					{ kind = "nope" },
					"junk",
					{ kind = "weapon", slot = "back", ids = {} },
					{ kind = "spell", ids = { 22888 }, slot = "main" },
				},
			},
			"junk",
			{ id = 7, name = "Goodcffff0000 redr" },
			{ name = "" },
		},
		buffPresetNext = 3,
		buffPresetFor = {
			["Player-1"] = { dungeon = 7, raid = 99 },
			[5] = { dungeon = 7 },
			["Player-2"] = { raid = 99 },
			["Player-3"] = "junk",
		},
	})
	local list = ns.BuffPresets.All()
	eq(#list, 3)
	eq(list[1].id, 7)
	eq(list[1].name, "Goodcffff0000 redr")
	same({ list[2].id, list[2].name }, { 8, "Goodcffff0000 redr (2)" }, "a taken ID and name made unique")
	same({ list[3].id, list[3].name }, { 9, "New list" })
	eq(ns.db.buffPresetNext, 10)
	local first = list[1]
	same({ next(first.party) }, { "intellect", false }, "known keys with on/off values only")
	same(first.blessings, { "kings", "might", "wisdom" }, "no Salvation in Forever, no repeats")
	eq(#first.entries, 3)
	same(first.entries[1].ids, { 13454 })
	same({ first.entries[2].kind, first.entries[2].slot }, { "weapon", "main" })
	same({ first.entries[3].kind, first.entries[3].slot }, { "spell", nil })
	-- From before profiles: they become the Default profile's, with the first character's picks.
	eq(ns.db.buffPicks.dungeon, 7)
	eq(ns.db.buffPicks.raid, nil, "picks of presets that are gone go")
	eq(ns.Profiles.Current(), "Default")
	eq(ns.db.buffPresetFor, nil)
end)

test("buff presets: saved data within limits: 50 presets, 40 entries", function()
	local presets = {}
	for i = 1, 51 do
		presets[i] = { id = i, name = "P" .. i }
	end
	local entries = {}
	for i = 1, 45 do
		entries[i] = { kind = "spell", ids = { 22888 } }
	end
	presets[1].entries = entries
	local _, ns = load(nil, { buffPresets = presets })
	eq(#ns.BuffPresets.All(), 50)
	eq(#ns.BuffPresets.All()[1].entries, 40)
	local id, reason = ns.BuffPresets.Add({ name = "One more" })
	same({ id, reason }, { nil, "FULL" })
end)

test("buff presets: they survive a reload with the profile's picks", function()
	local w, ns = load()
	local id = ns.BuffPresets.Add({ name = "Arcane Raid", entries = { { kind = "item", ids = { 13454 } } } })
	ns.BuffPresets.Assign("raid", id)
	local _, again = load(nil, w.env.TimmyUIDB)
	eq(again.BuffPresets.Get(id).name, "Arcane Raid")
	eq(again.BuffPresets.Assigned("raid"), id)
end)

test("buff presets: an export string imports as the same preset under a free name", function()
	local _, ns = load()
	local P = ns.BuffPresets
	local id = P.Add({
		name = "Arcane Raid",
		party = { thorns = true },
		blessings = { "wisdom" },
		entries = { { kind = "item", ids = { 13454 } }, { kind = "weapon", slot = "off", ids = { 20749 } } },
	})
	local text = P.Export(id)
	ok(text:find("^!TUIB1!"), "marked as one of the addon's buff lists")
	local copy = P.Get(P.Import(text))
	eq(copy.name, "Arcane Raid (2)")
	same({ next(copy.party) }, { "thorns", true })
	same(copy.blessings, { "wisdom" })
	same({ copy.entries[1].kind, copy.entries[1].ids[1] }, { "item", 13454 })
	same({ copy.entries[2].kind, copy.entries[2].slot, copy.entries[2].ids[1] }, { "weapon", "off", 20749 })
	local spaced = text:sub(1, 10) .. " \n\t " .. text:sub(11)
	ok(P.Import(spaced), "spaces and line breaks in a pasted string don't matter")
end)

test("buff presets: an import that can't be read adds nothing and says why", function()
	local w, ns = load()
	local P = ns.BuffPresets
	local function Reason(text)
		return select(2, P.Import(text))
	end
	eq(Reason(""), "EMPTY")
	eq(Reason("hello"), "NOT_OURS")
	eq(Reason("!TUIB1!zz"), "BROKEN", "not base64")
	eq(Reason("!TUIB1!" .. World.Hex("not compressed")), "BROKEN")
	eq(Reason("!TUIB1!" .. World.Hex("Z{garbage")), "BROKEN", "not data")
	eq(Reason(World.ShareString("just text")), "BROKEN")
	eq(Reason(World.ShareString({ name = "No version" })), "BROKEN")
	eq(Reason(World.ShareString({ v = 0, name = "Old" })), "BROKEN")
	eq(Reason(World.ShareString({ v = 2, name = "Future" })), "NEWER")
	eq(Reason("!TUIB1!" .. string.rep("a", 20001)), "TOO_LONG")
	eq(#P.All(), 0, "nothing added")
	for i = 1, 50 do
		P.Add({ name = "P" .. i })
	end
	eq(Reason(World.ShareString({ v = 1, name = "Fine" })), "FULL")
	eq(#w.errors, 0, "no errors")
end)

test("buff presets: without the game's encoding there is nothing to share", function()
	local _, ns = load({ noEncoding = true })
	local P = ns.BuffPresets
	ok(not P.CanShare())
	eq(P.Export(P.Add({ name = "D" })), nil)
	same({ P.Import("!TUIB1!00") }, { nil, "UNSUPPORTED" })
end)

test("buff presets: each change is announced once; a change to nothing isn't", function()
	local _, ns = load()
	local P = ns.BuffPresets
	local changes = Changes(ns)
	local id = P.Add({ name = "D" })
	eq(changes.n, 1)
	P.Rename(id, "D")
	P.SetParty(id, "intellect", true, "MAGE")
	P.SetBlessing(id, "kings", true, "MAGE")
	P.ResetParty(id)
	P.Assign("dungeon", nil)
	eq(changes.n, 1, "nothing changed")
	P.Rename(id, "E")
	P.SetParty(id, "thorns", true, "MAGE")
	P.SetBlessing(id, "might", true, "MAGE")
	P.AddEntry(id, { kind = "item", ids = { 13454 } })
	P.UpdateEntry(id, 1, { ids = { 13512 } })
	P.Assign("dungeon", id)
	P.Remove(id)
	eq(changes.n, 8)
end)
