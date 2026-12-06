-- /timmy > Buffs and its Lists tab: the presets, their party buffs and entries, the profile's
-- picks, and the export and import window.

local function Show(ns)
	assert(ns.Window.Open("buffs", "lists"))
	return ns.BuffsPage.Controls()
end

-- Without built-in presets, New makes an empty one at once (with them it opens a menu).
local function NoTemplates(ns)
	for i = #ns.BuffData.TEMPLATES, 1, -1 do
		ns.BuffData.TEMPLATES[i] = nil
	end
end

test("buff presets page: a Buffs page after Dungeons, with a Lists tab", function()
	local w, ns = load()
	same(ns.SettingsPages.GROUPS[4].pages, { "dungeons", "buffs", "loot" })
	ok(PageButton(w, "buffs", "Move") and PageButton(w, "buffs", "Reset"))
	PageButton(w, "buffs", "Customize"):Click()
	same({ ns.Window.Current() }, { "buffs", "lists" }, "Customize opens the Lists tab")
	ok(ns.BuffsPage.Page():IsVisible())
end)

test("buff presets page: without presets, only New and Import", function()
	local _, ns = load()
	local controls = Show(ns)
	ok(controls.empty:IsShown())
	eq(controls.empty:GetText(), "This profile has no lists yet. Click New, or Import one.")
	ok(not controls.name:IsShown())
	ok(not controls.copy:IsEnabled())
	ok(not controls.delete:IsEnabled())
	ok(not controls.export:IsEnabled())
	ok(controls.new:IsEnabled())
	ok(controls.import:IsEnabled())
end)

test("buff presets page: New makes a preset to name; Enter keeps a name, Escape puts the old one back", function()
	local _, ns = load()
	NoTemplates(ns)
	local controls = Show(ns)
	controls.new.scripts.OnClick(controls.new)
	local id = ns.BuffsPage.Selected()
	eq(ns.BuffPresets.Get(id).name, "New list")
	ok(controls.name:HasFocus(), "its name ready to type")
	ok(controls.name.highlight, "and selected")
	eq(controls.preset:GetText(), "New list")
	controls.name:SetText("Arcane Dungeon")
	controls.name.scripts.OnEnterPressed(controls.name)
	eq(ns.BuffPresets.Get(id).name, "Arcane Dungeon")
	controls.name:SetFocus()
	controls.name:SetText("Oops")
	controls.name.scripts.OnEscapePressed(controls.name)
	eq(ns.BuffPresets.Get(id).name, "Arcane Dungeon")
	eq(controls.name:GetText(), "Arcane Dungeon")
	controls.copy.scripts.OnClick(controls.copy)
	eq(ns.BuffPresets.Get(ns.BuffsPage.Selected()).name, "Arcane Dungeon (2)", "Copy edits the copy")
	controls.preset:Pick(id)
	eq(ns.BuffsPage.Selected(), id)
end)

test("buff presets page: the profile uses the preset in dungeons, raids or both", function()
	local _, ns = load()
	local id = ns.BuffPresets.Add({ name = "Arcane" })
	local controls = Show(ns)
	eq(controls.useLabel:GetText(), "This profile uses it in:")
	controls.dungeons:Click()
	eq(ns.BuffPresets.Assigned("dungeon"), id)
	eq(controls.preset:GetText(), "Arcane (dungeons)")
	controls.raids:Click()
	eq(ns.BuffPresets.Assigned("raid"), id)
	eq(controls.preset:GetText(), "Arcane (dungeons, raids)")
	controls.dungeons:Click()
	eq(ns.BuffPresets.Assigned("dungeon"), nil)
	eq(controls.preset:GetText(), "Arcane (raids)")
end)

test("buff presets page: party buff ticks start at the class defaults; Defaults puts them back", function()
	local _, ns = load()
	local id = ns.BuffPresets.Add({ name = "Arcane" })
	local controls, party, blessings = Show(ns)
	ok(party.intellect:GetChecked(), "a mage expects Arcane Intellect")
	ok(party.fortitude:GetChecked())
	ok(not party.thorns:GetChecked())
	eq(party.intellect.label:GetText(), "Arcane Intellect (|cff3fc7ebMage|r)")
	party.thorns:Click()
	eq(ns.BuffPresets.Get(id).party.thorns, true)
	party.intellect:Click()
	eq(ns.BuffPresets.Get(id).party.intellect, false)
	ok(blessings.kings:GetChecked())
	ok(blessings.wisdom:GetChecked())
	ok(not blessings.might:GetChecked())
	blessings.might:Click()
	same(ns.BuffPresets.Get(id).blessings, { "kings", "wisdom", "might" })
	controls.defaults.scripts.OnClick(controls.defaults)
	eq(next(ns.BuffPresets.Get(id).party), nil)
	ok(party.intellect:GetChecked())
	ok(not blessings.might:GetChecked())
end)

test("buff presets page: entry rows take a kind, IDs, a weapon's hand; remove and move them", function()
	local w, ns = load()
	local id = ns.BuffPresets.Add({ name = "Arcane" })
	local controls = Show(ns)
	controls.add.scripts.OnClick(controls.add)
	local rows = ns.BuffsPage.Rows()
	local row = rows[1]
	ok(row.ids:HasFocus(), "ready for IDs")
	row.ids:SetText("13931, 99999999")
	row.ids:ClearFocus()
	local entry = ns.BuffPresets.Get(id).entries[1]
	same(entry.ids, { 13931, 99999999 })
	same({ row.ids:GetTextColor() }, { 1, 0.35, 0.35, 1 }, "an unknown ID shows red")
	eq(row.label:GetText(), "Nightfin Soup, Item 99999999 (any Well Fed)")
	eq(row.icon:GetTexture(), 113931)
	w.tooltip = {}
	row.ids.scripts.OnEnter(row.ids)
	same({ w.tooltip[3][1], w.tooltip[3][2], w.tooltip[3][3] }, { "AddDoubleLine", "13931", "Nightfin Soup" })
	same({ w.tooltip[4][1], w.tooltip[4][2] }, { "AddLine", "Unknown item ID: 99999999" })
	ok(not row.slot:IsShown(), "only weapons have a hand")
	row.kind:Pick("weapon")
	ok(row.slot:IsShown())
	eq(row.slot:GetText(), "Main hand")
	row.slot:Pick("off")
	eq(entry.slot, "off")
	row.ids:SetFocus()
	row.ids:SetText("")
	row.ids:ClearFocus()
	eq(row.label:GetText(), "Any oil or stone")
	row.kind:Pick("spell")
	row.ids:SetFocus()
	row.ids:SetText("22888")
	row.ids.scripts.OnEnterPressed(row.ids)
	eq(row.label:GetText(), "Rallying Cry of the Dragonslayer")
	row.ids:SetFocus()
	row.ids:SetText("16362, 8232, 16316")
	row.ids.scripts.OnEnterPressed(row.ids)
	eq(row.label:GetText(), "Windfury Weapon, Rockbiter Weapon", "a spell's ranks named once")
	row.ids:SetFocus()
	row.ids:SetText("22888")
	row.ids.scripts.OnEnterPressed(row.ids)
	controls.add.scripts.OnClick(controls.add)
	rows[2].ids:SetText("13454")
	rows[2].ids:ClearFocus()
	ok(not rows[1].up:IsEnabled())
	ok(not rows[2].down:IsEnabled())
	rows[2].up.scripts.OnClick(rows[2].up)
	eq(rows[1].label:GetText(), "Greater Arcane Elixir")
	rows[1].remove.scripts.OnClick(rows[1].remove)
	eq(#ns.BuffPresets.Get(id).entries, 1)
	eq(rows[1].label:GetText(), "Rallying Cry of the Dragonslayer")
	ok(not rows[2]:IsShown())
end)

test("buff presets page: Delete asks once, then deletes", function()
	local w, ns = load()
	local id = ns.BuffPresets.Add({ name = "Arcane" })
	local controls = Show(ns)
	controls.delete.scripts.OnClick(controls.delete)
	eq(controls.delete:GetText(), "|cffff5959Sure?|r")
	ok(ns.BuffPresets.Get(id), "not yet")
	w:Advance(4.1)
	eq(controls.delete:GetText(), "Delete", "the question goes away")
	controls.delete.scripts.OnClick(controls.delete)
	controls.delete.scripts.OnClick(controls.delete)
	eq(ns.BuffPresets.Get(id), nil)
	ok(controls.empty:IsShown())
end)

test("buff presets page: another profile shows its own lists, from its first", function()
	local _, ns = load()
	local P = ns.BuffPresets
	local dungeon = P.Add({ name = "Arcane Dungeon" })
	local raid = P.Add({ name = "Arcane Raid" })
	ns.Profiles.New("Druid")
	P.Rename(dungeon, "Feral Dungeon")
	P.Rename(raid, "Feral Raid")
	P.Assign("raid", raid)
	ns.Profiles.Use("Default")
	local controls = Show(ns)
	ns.BuffsPage.Select(raid)
	eq(controls.name:GetText(), "Arcane Raid")
	eq(controls.preset:GetText(), "Arcane Raid")
	controls.delete.scripts.OnClick(controls.delete)
	ok(ns.Profiles.Use("Druid"), "/tui profile Druid, the tab open")
	eq(controls.delete:GetText(), "Delete", "Delete asks again")
	eq(ns.BuffsPage.Selected(), dungeon, "the profile's first list")
	eq(controls.name:GetText(), "Feral Dungeon")
	ns.BuffsPage.Select(raid)
	eq(controls.preset:GetText(), "Feral Raid (raids)", "its own picks")
	controls.delete.scripts.OnClick(controls.delete)
	controls.delete.scripts.OnClick(controls.delete)
	eq(P.Get(raid), nil)
	ns.Profiles.Use("Default")
	eq(P.Get(raid).name, "Arcane Raid", "the other profile's stays")
end)

test("buff presets page: a row shows an item's name once the game sends it", function()
	local w, ns = load()
	ns.BuffPresets.Add({ name = "Arcane", entries = { { kind = "item", ids = { 13457 } } } })
	Show(ns)
	local row = ns.BuffsPage.Rows()[1]
	eq(row.label:GetText(), "Item 13457")
	w:Advance(0.5)
	eq(row.label:GetText(), "Greater Fire Protection Potion")
end)

test("buff presets page: Export shows the preset's text selected, above the options window", function()
	local w, ns = load()
	local id = ns.BuffPresets.Add({ name = "Arcane", entries = { { kind = "item", ids = { 13454 } } } })
	local controls = Show(ns)
	controls.export.scripts.OnClick(controls.export)
	local share = ns.BuffShare.Shown()
	ok(share.shown)
	eq(share.title, "Export list")
	eq(share.text, ns.BuffPresets.Export(id))
	ok(share.box:HasFocus(), "ready for Ctrl+C")
	ok(share.box.highlight, "selected")
	eq(share.frame:GetFrameStrata(), "FULLSCREEN_DIALOG")
	ok(not share.cancel:IsShown())
	eq(share.primary:GetText(), "Close")
	w:Type(share.box, "typed over")
	eq(share.box:GetText(), ns.BuffPresets.Export(id), "the text can't be changed")
	share.box.scripts.OnEscapePressed(share.box)
	ok(not ns.BuffShare.Shown().shown, "Escape closes it")
	local special = {}
	for _, name in ipairs(w.env.UISpecialFrames) do
		special[name] = true
	end
	ok(special.TimmyUIBuffShare)
end)

test("buff presets page: Import previews a pasted preset, adds it and edits it", function()
	local w, ns = load()
	local source = ns.BuffPresets.Add({ name = "Arcane", entries = { { kind = "item", ids = { 13454 } } } })
	local text = ns.BuffPresets.Export(source)
	local controls = Show(ns)
	controls.import.scripts.OnClick(controls.import)
	local share = ns.BuffShare.Shown()
	eq(share.title, "Import list")
	ok(not share.primary:IsEnabled(), "nothing to import yet")
	w:Type(share.box, "nonsense")
	share = ns.BuffShare.Shown()
	eq(share.status, "That isn't a TimmyUI buff list.")
	ok(not share.primary:IsEnabled())
	w:Type(share.box, text)
	share = ns.BuffShare.Shown()
	eq(share.status, 'Arcane: 1 entries, 0 party buff changes. Added as "Arcane (2)".')
	ok(share.primary:IsEnabled())
	share.primary.scripts.OnClick(share.primary)
	ok(not ns.BuffShare.Shown().shown, "done")
	local id = ns.BuffsPage.Selected()
	eq(ns.BuffPresets.Get(id).name, "Arcane (2)")
	eq(w.printed[#w.printed], '|cff4fb3ffTimmyUI|r: Imported buff list "Arcane (2)".')
	controls.import.scripts.OnClick(controls.import)
	ns.BuffsPage.Page():Hide()
	ok(not ns.BuffShare.Shown().shown, "it closes with the page")
end)

test("buff presets page: typing a name survives the page refreshing", function()
	local _, ns = load()
	ns.BuffPresets.Add({ name = "Arcane" })
	local controls = Show(ns)
	controls.name:SetFocus()
	controls.name:SetText("Arc")
	ns.BuffPresets.Add({ name = "Other" })
	eq(controls.name:GetText(), "Arc")
end)

test("buff presets page: built-in presets are offered under New, your class's first", function()
	local w, ns = load()
	NoTemplates(ns)
	ns.BuffData.TEMPLATES[1] = {
		name = "Arms Warrior: Raid",
		label = "Arms: Raid",
		class = "WARRIOR",
		preset = { entries = { { kind = "item", ids = { 13512 } } } },
	}
	ns.BuffData.TEMPLATES[2] = {
		name = "Arcane Mage: Raid",
		label = "Arcane: Raid",
		class = "MAGE",
		preset = { party = { thorns = true }, entries = { { kind = "item", ids = { 13454 } } } },
	}
	ns.BuffData.TEMPLATES[3] = {
		name = "Holy Priest: Raid",
		label = "Holy: Raid",
		class = "PRIEST",
		preset = { entries = {} },
	}
	local controls = Show(ns)
	controls.new.scripts.OnClick(controls.new)
	local function Texts(level)
		local out = {}
		for i, button in ipairs(level.buttons) do
			out[i] = button.text
		end
		return out
	end
	same(Texts(w.menu), { "Empty list", "Arcane: Raid", "Other classes" })
	same(w.menu.titles, { "Mage presets" })
	local other = w.menu.buttons[3]
	same(Texts(other), { "|cffffffffPriest|r", "|cffc69b6dWarrior|r" }, "a submenu per class, by name")
	same(Texts(other.buttons[2]), { "Arms: Raid" })
	w.menu.buttons[2].callback()
	local preset = ns.BuffPresets.Get(ns.BuffsPage.Selected())
	eq(preset.name, "Arcane Mage: Raid")
	eq(preset.entries[1].ids[1], 13454)
	eq(preset.party.thorns, true)
	ok(ns.BuffData.TEMPLATES[2].preset.name == nil, "the built-in one stays as it was")
	other.buttons[2].buttons[1].callback()
	eq(ns.BuffPresets.Get(ns.BuffsPage.Selected()).name, "Arms Warrior: Raid")
end)

test("buff presets page: built-in presets for every class and spec, a dungeon and a raid one each", function()
	local w, ns = load()
	local per = {}
	for _, template in ipairs(ns.BuffData.TEMPLATES) do
		per[template.class] = (per[template.class] or 0) + 1
	end
	for class, count in pairs({
		DRUID = 8,
		HUNTER = 6,
		MAGE = 6,
		PALADIN = 6,
		PRIEST = 6,
		ROGUE = 6,
		SHAMAN = 6,
		WARLOCK = 6,
		WARRIOR = 6,
	}) do
		eq(per[class], count, class)
	end
	local controls = Show(ns)
	controls.new.scripts.OnClick(controls.new)
	local texts = {}
	for i, button in ipairs(w.menu.buttons) do
		texts[i] = button.text
	end
	same(texts, {
		"Empty list",
		"Arcane: Dungeon",
		"Arcane: Raid",
		"Fire: Dungeon",
		"Fire: Raid",
		"Frost: Dungeon",
		"Frost: Raid",
		"Other classes",
	}, "a mage's own first")
	eq(#w.menu.buttons[8].buttons, 8, "the eight other classes")
	w.menu.buttons[3].callback()
	local preset = ns.BuffPresets.Get(ns.BuffsPage.Selected())
	eq(preset.name, "Arcane Mage: Raid")
	eq(#preset.entries, 13)
	same(preset.entries[1].ids, { 13512 }, "Flask of Supreme Power first")
	local rows = ns.BuffsPage.Rows()
	eq(rows[12].label:GetText(), "Scroll of Spirit IV (only without Divine Spirit)", "a scroll Divine Spirit covers")
	eq(rows[10].label:GetText(), "Scroll of Protection IV", "nothing covers an armor scroll")
end)

test("buff presets page: without built-in presets, New makes an empty one at once", function()
	local w, ns = load()
	NoTemplates(ns)
	local controls = Show(ns)
	w.menu = nil
	controls.new.scripts.OnClick(controls.new)
	eq(w.menu, nil, "no menu")
	eq(ns.BuffPresets.Get(ns.BuffsPage.Selected()).name, "New list")
end)

test("buff presets page: the counter's Edit presets opens it on the profile's preset", function()
	local w, ns = load({ knownSpells = { 1459 } })
	local id = ns.BuffPresets.Add({ name = "Arcane" })
	ns.BuffPresets.Assign("dungeon", id)
	ns.BuffPresets.Add({ name = "Other" })
	w:Zone({ name = "The Deadmines", type = "party", map = 36 })
	w:Advance(0.05)
	local button = ns.Buffs.Button()
	button.scripts.OnClick(button, "RightButton")
	w.menu.buttons[1].callback()
	same({ ns.Window.Current() }, { "buffs", "lists" })
	eq(ns.BuffsPage.Selected(), id)
end)
