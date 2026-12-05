-- Buffs: presets (what a kind of run wants), each character's picks, how saved data is
-- cleaned, and export strings.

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

test("buff presets: each character picks one for dungeons and one for raids; removing one drops its picks", function()
	local w, ns = load(nil, { buffPresetFor = {} })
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
	ns.db.buffPresetFor["Player-1-OTHER"] = { dungeon = a, raid = b }
	P.Remove(a)
	eq(P.Assigned("dungeon"), nil)
	eq(P.Assigned("raid"), b)
	same({ next(ns.db.buffPresetFor["Player-1-OTHER"]) }, { "raid", b }, "everyone's picks of it go")
	P.Remove(b)
	eq(ns.db.buffPresetFor["Player-1-OTHER"], nil, "and empty picks with them")
	P.Assign("dungeon", P.Add({ name = "C" }))
	P.Assign("dungeon", nil)
	eq(ns.db.buffPresetFor[w.env.UnitGUID("player")], nil, "none picked: nothing kept")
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
	local picks = ns.db.buffPresetFor
	same({ picks["Player-1"].dungeon, picks["Player-1"].raid }, { 7, nil })
	eq(picks[5], nil)
	eq(picks["Player-2"], nil)
	eq(picks["Player-3"], nil)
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

test("buff presets: they survive a reload with each character's picks", function()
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
	ok(text:find("^!TUIB1!"), "marked as a TimmyUI buff preset")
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
