-- The BiS Tracker (Bis/): the guides' lists, your changes to them, where items come from, what lights up in
-- the instance you are in.
local HEAD, NECK, SHOULDERS, BACK, HANDS, LEGS, FEET = 1, 2, 3, 15, 10, 7, 8
local RING1, RING2, MAIN, OFF = 11, 12, 16, 17
local CROWN, HAT, TURBAN, SORCERER, DRAPE = 280455, 10250, 22267, 226935, 278270
local STAFF, GRIMOIRE, CHANNELER, WYRM = 278229, 17067, 272406, 278395
local RAID, PRE = "mage-arcane:raid", "mage-arcane:pre"
local HYJAL = { name = "Hyjal Summit", type = "raid", map = 2981 }
local ONYXIA = { name = "Onyxia's Lair", type = "raid", map = 249 }
local PREFIX = "|cff4fb3ffTimmyUI|r: "

local function Shown(w)
	return w.ns.BisWindow.Shown()
end

-- A mage with list `key` (the Arcane raid set unless given) in use, the window open.
local function Mage(key, options, sv)
	local w, ns = load(options, sv)
	ns.BisList.Use(key or RAID)
	ns.BisWindow.Show()
	w:Advance(1)
	return w, ns
end

-- The row of slot `slot`'s own item, and those of its alternatives.
local function Row(w, slot)
	local own, alts = nil, {}
	for _, row in ipairs(Shown(w).rows) do
		if row.slot == slot then
			if row.alt then
				alts[#alts + 1] = row
			else
				own = row
			end
		end
	end
	return own, alts
end

-- Opens slot `slot`'s items, and the row of `item` among them.
local function Edit(w, slot, item)
	local open = Shown(w).slot
	if not (open and open.title == w.ns.BisList.SlotName(slot)) then
		Row(w, slot).frame:Click()
	end
	for _, row in ipairs(Shown(w).slot.rows) do
		if row.item == item then
			return row
		end
	end
	return nil
end

local function TooltipText(w)
	local lines = {}
	for _, call in ipairs(w.tooltip) do
		if call[1] == "AddLine" then
			lines[#lines + 1] = call[2]
		end
	end
	return lines
end

test("bis: /timmy bis opens the window and shuts it; first your class's lists, by spec", function()
	local w, ns = load()
	w:Timmy("bis")
	local shown = Shown(w)
	ok(shown.shown)
	eq(shown.subtitle, ns.L.BIS_PICK)
	eq(#shown.rows, 0)
	eq(shown.chooser, nil, "no list to change yet")
	same({ shown.choices[1].text, shown.choices[2].text, shown.choices[3].text }, {
		"Raid BiS",
		"Pre-raid BiS",
		"Pre-raid, budget",
	})
	eq(#shown.choices, 9, "Arcane, Fire and Frost, three each")
	same(shown.sections, { "ARCANE", "FIRE", "FROST" })
	shown.choices[1].frame:Click()
	shown = Shown(w)
	eq(#shown.choices, 0)
	eq(#shown.sections, 0)
	eq(#shown.rows, 17)
	eq(shown.chooser.text:GetText(), "Arcane: Raid BiS")
	ns.BisList.Use("mage-arcane:nonsense")
	eq(ns.BisList.Current(), RAID, "no such list")
	w:Timmy("bis")
	ok(not Shown(w).shown)
	w.env.SlashCmdList.TIMMYUI("bis")
	eq(#Shown(w).rows, 17, "the list is kept")
end)

test("bis: every slot in order, with its item and where it comes from", function()
	local w = Mage()
	local labels, sources = {}, {}
	for index, row in ipairs(Shown(w).rows) do
		labels[index], sources[row.slot] = row.label, row.source
	end
	same(labels, {
		"Head",
		"Neck",
		"Shoulders",
		"Back",
		"Chest",
		"Wrist",
		"Hands",
		"Waist",
		"Legs",
		"Feet",
		"Ring 1",
		"Ring 2",
		"Trinket 1",
		"Trinket 2",
		"Main Hand",
		"Off Hand",
		"Ranged",
	})
	eq(Row(w, HEAD).name, "|cffa335eeManaflare Crown|r", "its name came")
	-- A raid set's piece comes from its token's boss; the gloves' boss isn't known yet.
	eq(sources[HEAD], "Onyxia, Onyxia's Lair")
	eq(sources[SHOULDERS], "Kathris, Hyjal Summit")
	eq(sources[5], "The Wild King, Hyjal Summit")
	eq(sources[FEET], "Tracker Stillwind, Hyjal Summit")
	eq(sources[HANDS], "Hyjal Summit")
	eq(sources[BACK], "Ancient of Decay, Hyjal Summit")
	eq(sources[6], "Tailoring")
	eq(sources[RING1], "Pix Xizzix, Stranglethorn Vale")
	eq(sources[NECK], "Source not known", "nor do the guides")
	eq(Row(w, OFF).name, "-", "a staff: nothing in the off hand")
	eq(sources[OFF], "")
end)

test("bis: in an instance what you can still get there lights up, and the line over the list counts it", function()
	local w = Mage()
	eq(Shown(w).here, "")
	for _, row in ipairs(Shown(w).rows) do
		ok(not row.here, row.label .. " outside")
	end
	w:Zone(HYJAL)
	w:Advance(0.2)
	ok(Row(w, SHOULDERS).here)
	ok(Row(w, BACK).here)
	ok(Row(w, HANDS).here, "the raid is known, if not the boss")
	ok(not Row(w, HEAD).here, "Onyxia's")
	ok(not Row(w, 6).here, "crafted")
	local count = 0
	for _, row in ipairs(Shown(w).rows) do
		count = count + (row.here and 1 or 0)
	end
	eq(Shown(w).here, count .. " items from Hyjal Summit")
	w:Zone(ONYXIA)
	w:Advance(0.2)
	ok(Row(w, HEAD).here and not Row(w, BACK).here)
	eq(Shown(w).here, "1 item from Onyxia's Lair")
	w:Zone(nil)
	w:Advance(0.2)
	ok(not Row(w, HEAD).here)
	eq(Shown(w).here, "")
	-- A battleground isn't one.
	w:Zone({ name = "Alterac Valley", type = "pvp", map = 30 })
	w:Advance(0.2)
	eq(Shown(w).here, "")
end)

test("bis: an item you have is ticked, counted, and no longer lit", function()
	local w = Mage(RAID, { equipped = { [MAIN] = STAFF }, bank = { [CHANNELER] = 1 } })
	eq(Row(w, MAIN).tick, "worn")
	eq(Row(w, RING1).tick, "bags")
	eq(Row(w, BACK).tick, nil)
	eq(Shown(w).subtitle, "2 of 16")
	w:Zone(HYJAL)
	w:Advance(0.2)
	ok(not Row(w, MAIN).here, "you have Kathris' staff")
	ok(Row(w, BACK).here)
	w:SetBags(DRAPE, 1)
	w:Advance(0.2)
	eq(Row(w, BACK).tick, "bags")
	ok(not Row(w, BACK).here)
	w:Equip(BACK, DRAPE)
	w:Advance(0.2)
	eq(Row(w, BACK).tick, "worn")
	eq(Shown(w).subtitle, "3 of 16")
	w:Equip(HEAD, CROWN)
	w:Advance(0.2)
	eq(Row(w, HEAD).tick, "worn")
end)

test("bis: a click on a slot opens its items beside the list: the list's own, then the guide's ranking", function()
	local w = Mage()
	Row(w, HEAD).frame:Click()
	local slot = Shown(w).slot
	eq(slot.title, "Head")
	eq(slot.note, "")
	ok(Row(w, HEAD).picked)
	eq(slot.rows[1].item, CROWN)
	ok(slot.rows[1].bis and not slot.rows[1].alt)
	eq(slot.rows[1].detail, "|cffffffffRaid BiS|r  ·  Onyxia, Onyxia's Lair")
	eq(slot.rows[2].item, SORCERER)
	eq(slot.rows[2].detail, "|cffffffffBiS|r  ·  Tier 0.5 quests")
	eq(slot.rows[3].item, TURBAN)
	eq(slot.rows[3].detail, "|cffffffffBiS|r  ·  General Drakkisath, Upper Blackrock Spire")
	-- Beside it: on its right here, on its left once the list is at the screen's right edge.
	local list = Shown(w).frame
	same(slot.frame.points[1], { "TOPLEFT", list, "TOPRIGHT", 6, 0 })
	Row(w, HEAD).frame:Click()
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", w.env.UIParent, "BOTTOMLEFT", w.env.UIParent:GetWidth() - 700, 900)
	Row(w, HEAD).frame:Click()
	same(slot.frame.points[1], { "TOPRIGHT", list, "TOPLEFT", -6, 0 })
	-- Its own X shuts it: the slot's row is no longer marked.
	slot.close:Click()
	eq(Shown(w).slot, nil)
	ok(not Row(w, HEAD).picked)
	-- Another slot's, then the same again: shut. The list shut: shut too.
	Row(w, NECK).frame:Click()
	eq(Shown(w).slot.title, "Neck")
	Row(w, NECK).frame:Click()
	eq(Shown(w).slot, nil)
	ok(not Row(w, NECK).picked)
	Row(w, NECK).frame:Click()
	Shown(w).frame:Hide()
	eq(Shown(w).slot, nil)
end)

test("bis: an item ID in the box shows the item, and BiS or Enter puts it in the slot", function()
	local w, ns = Mage()
	Row(w, HEAD).frame:Click()
	w:Type(Shown(w).slot.box, tostring(HAT))
	local first = Shown(w).slot.rows[1]
	eq(first.item, HAT)
	eq(first.name, "|cff1eff00Master's Hat|r")
	eq(first.detail, "World drop")
	first.frame.bisButton:Click()
	eq(Row(w, HEAD).item, HAT)
	eq(Row(w, HEAD).source, "World drop")
	ok(Shown(w).slot.rows[1].bis)
	eq(Edit(w, HEAD, CROWN).bis, false, "the list's own is still there to go back to")
	-- Enter does it at once.
	w:Type(Shown(w).slot.box, tostring(TURBAN))
	Shown(w).slot.box:GetScript("OnEnterPressed")(Shown(w).slot.box)
	eq(Row(w, HEAD).item, TURBAN)
	eq(Shown(w).slot.box:GetText(), "")
	-- The item typed before stays to pick from until the slot's window shuts.
	ok(Edit(w, HEAD, HAT) ~= nil)
	Row(w, HEAD).frame:Click()
	eq(Edit(w, HEAD, HAT), nil)
	eq((ns.BisList.Slot(HEAD)), TURBAN)
end)

test("bis: the slot's items: each once, with the guide's rank; nothing of the last slot's stays", function()
	local w = Mage(PRE)
	Row(w, HEAD).frame:Click()
	local slot, times = Shown(w).slot, 0
	for _, row in ipairs(slot.rows) do
		times = times + (row.item == SORCERER and 1 or 0)
	end
	eq(times, 1, "the list's own, also first in the ranking")
	eq(slot.rows[1].detail, "|cffffffffBiS|r  ·  Tier 0.5 quests")
	eq(#slot.rows, 7)
	-- Something typed, and the list scrolled: the next slot starts afresh, with its own rows only.
	w:Type(slot.box, tostring(HAT))
	eq(#Shown(w).slot.rows, 8)
	Row(w, BACK).frame:Click()
	slot = Shown(w).slot
	eq(slot.title, "Back")
	eq(slot.box:GetText(), "")
	eq(#slot.rows, 3)
	eq(slot.offset, 0)
	Row(w, HEAD).frame:Click()
	eq(#Shown(w).slot.rows, 7, "the hat is gone")
end)

test("bis: in the slot's window too: lit where it drops, the tooltip, a Shift-click; Enter lets go", function()
	local w, ns = Mage()
	w:Zone({ name = "Blackrock Spire", type = "party", map = 229 })
	w:Advance(0.2)
	local row = Edit(w, HEAD, TURBAN)
	ok(row.here and not Edit(w, HEAD, CROWN).here)
	w.tooltip = {}
	w:Hover(row.frame)
	same(TooltipText(w), { "General Drakkisath, Upper Blackrock Spire" })
	w:Hover(nil)
	eq(w.tooltip[#w.tooltip][1], "Hide")
	w:Shift(true)
	row.frame:Click()
	eq(w.linked, w:ItemLinkOf(TURBAN))
	w:Shift(false)
	local box = Shown(w).slot.box
	box:SetFocus()
	w:Type(box, tostring(HAT))
	box:GetScript("OnEnterPressed")(box)
	ok(not box:HasFocus())
	-- Reset: the hat goes from the items to pick from as well.
	ok(Edit(w, HEAD, HAT))
	Shown(w).slot.reset:Click()
	eq(Edit(w, HEAD, HAT), nil)
	eq((ns.BisList.Slot(HEAD)), CROWN)
end)

test("bis: the box takes an item ID or a linked item: a Shift-click on one while it has the cursor", function()
	local w, ns = Mage()
	Row(w, HEAD).frame:Click()
	local box = Shown(w).slot.box
	eq(box.Instructions:GetText(), "Item ID or linked item")
	for _, text in ipairs({ "|cff0070dd|Hitem:22267::::::::60:::::|h[Spellweaver's Turban]|h|r", " 22267 " }) do
		w:Type(box, text)
		eq(Shown(w).slot.rows[1].item, TURBAN, text)
	end
	-- Not a web page's address.
	w:Type(box, "https://www.wowhead.com/forever/item=22267/spellweavers-turban")
	eq(Shown(w).slot.rows[1].item, CROWN)
	eq(Shown(w).slot.note, ns.L.BIS_NO_ITEM)
	w:Type(box, "")
	w.env.HandleModifiedItemClick(w:ItemLinkOf(TURBAN))
	eq(box:GetText(), "", "only while it has the cursor")
	box:SetFocus()
	w.env.HandleModifiedItemClick(w:ItemLinkOf(TURBAN))
	eq(box:GetText(), "22267")
end)

test("bis: the box says what is wrong: no such item, or one for another slot", function()
	local w, ns = Mage()
	w.env.INVTYPE_CLOAK = "Back"
	Row(w, HEAD).frame:Click()
	local box = Shown(w).slot.box
	local function Enter()
		box:GetScript("OnEnterPressed")(box)
	end
	for text, note in pairs({
		["999999999"] = ns.L.BIS_NO_ITEM,
		["crown"] = ns.L.BIS_NO_ITEM,
		["99999999999999999999"] = ns.L.BIS_NO_ITEM,
		[tostring(DRAPE)] = "That item goes elsewhere: Back.",
		["279031"] = ns.L.BIS_NOT_WORN,
	}) do
		w:Type(box, text)
		eq(Shown(w).slot.note, note, text)
		eq(Shown(w).slot.rows[1].item, CROWN, "not offered: " .. text)
		Enter()
		eq(Row(w, HEAD).item, CROWN, "not taken: " .. text)
	end
	w:Type(box, "")
	eq(Shown(w).slot.note, "")
	-- A two-hander goes in the main hand only.
	w.env.INVTYPE_2HWEAPON = "Two-Hand"
	Row(w, OFF).frame:Click()
	w:Type(box, tostring(STAFF))
	eq(Shown(w).slot.note, "That item goes elsewhere: Two-Hand.")
	w:Type(box, tostring(GRIMOIRE))
	eq(Shown(w).slot.note, "")
end)

test("bis: alternatives show under their slot, light up too, and can become the slot's item", function()
	local w, ns = Mage()
	Edit(w, HEAD, SORCERER).frame.altButton:Click()
	Edit(w, HEAD, TURBAN).frame.altButton:Click()
	local own, alts = Row(w, HEAD)
	eq(own.item, CROWN)
	eq(#alts, 2)
	-- One under the other, without gaps: a row 26 high, an alternative 21.
	eq(#Shown(w).rows, 19)
	eq(own.y, 0)
	eq(alts[1].y, -26)
	eq(alts[2].y, -47)
	eq(Row(w, NECK).y, -68)
	eq(alts[1].item, SORCERER)
	eq(alts[1].label, "")
	eq(alts[2].source, "General Drakkisath, Upper Blackrock Spire")
	ok(Edit(w, HEAD, TURBAN).alt)
	ok(not Edit(w, HEAD, CROWN).frame.altButton:IsEnabled(), "the slot's own item isn't an alternative")
	w:Zone({ name = "Blackrock Spire", type = "party", map = 229 })
	w:Advance(0.2)
	own, alts = Row(w, HEAD)
	ok(alts[2].here and not own.here and not alts[1].here)
	-- The turban for the slot: no longer an alternative; the crown isn't one by itself.
	Edit(w, HEAD, TURBAN).frame.bisButton:Click()
	own, alts = Row(w, HEAD)
	eq(own.item, TURBAN)
	eq(#alts, 1)
	eq(alts[1].item, SORCERER)
	Edit(w, HEAD, SORCERER).frame.altButton:Click()
	eq(#select(2, Row(w, HEAD)), 0)
	eq(#Shown(w).rows, 17, "no row left over")
	eq(Row(w, NECK).y, -26)
	-- The set's own item again: nothing of the slot is a change.
	Edit(w, HEAD, CROWN).frame.bisButton:Click()
	ok(not ns.BisList.HasChanges())
end)

test("bis: BiS on the slot's own item leaves the slot empty; Reset brings it back", function()
	local w, ns = Mage()
	Edit(w, HEAD, CROWN).frame.bisButton:Click()
	eq(Row(w, HEAD).item, nil)
	eq(Row(w, HEAD).name, "-")
	eq(Shown(w).subtitle, "0 of 15")
	ok(Shown(w).slot.reset, "the slot can be put back")
	Shown(w).slot.reset:Click()
	eq(Row(w, HEAD).item, CROWN)
	eq(Shown(w).slot.reset, nil)
	ok(not ns.BisList.HasChanges())
end)

test("bis: a ring already in the other slot changes places", function()
	local w = Mage()
	eq(Row(w, RING1).item, CHANNELER)
	eq(Row(w, RING2).item, WYRM)
	Edit(w, RING1, 1) -- opens the slot
	w:Type(Shown(w).slot.box, tostring(WYRM))
	Edit(w, RING1, WYRM).frame.bisButton:Click()
	eq(Row(w, RING1).item, WYRM)
	eq(Row(w, RING2).item, CHANNELER)
	-- From the other side, with its alternatives staying where they are; then with this one empty.
	local _, ns = w, w.ns
	ns.BisList.ToggleAlt(RING1, 22339)
	ns.BisList.Set(RING2, WYRM)
	eq(Row(w, RING2).item, WYRM)
	local own, alts = Row(w, RING1)
	eq(own.item, CHANNELER)
	eq(alts[1] and alts[1].item, 22339)
	ns.BisList.Set(RING2, nil)
	ns.BisList.Set(RING2, CHANNELER)
	eq(Row(w, RING2).item, CHANNELER)
	eq(Row(w, RING1).item, nil, "what ring 2 had: nothing")
	-- A ring that was an alternative where it goes now is that slot's item only.
	ns.BisList.Reset()
	ns.BisList.ToggleAlt(RING2, CHANNELER)
	ns.BisList.ToggleAlt(RING2, 22339)
	ns.BisList.Set(RING1, WYRM)
	own, alts = Row(w, RING2)
	eq(own.item, CHANNELER)
	eq(#alts, 1)
	eq(alts[1].item, 22339)
	ns.BisList.Reset()
	-- Trinkets too.
	local first, second = Row(w, 13).item, Row(w, 14).item
	ns.BisList.Set(13, second)
	eq(Row(w, 13).item, second)
	eq(Row(w, 14).item, first)
	ns.BisList.Set(14, second)
	eq(Row(w, 13).item, first)
	eq(Row(w, 14).item, second)
end)

test("bis: both rings and both trinkets have the guide's ranking to pick from", function()
	local w = Mage()
	for _, slot in ipairs({ RING1, RING2, 13, 14 }) do
		Edit(w, slot, 1)
		local rows = Shown(w).slot.rows
		ok(#rows > 5, "slot " .. slot .. ": " .. #rows)
	end
	Edit(w, OFF, 1)
	eq(Shown(w).slot.rows[1].item, 19315, "an empty slot: the ranking alone")
end)

test("bis: alternatives for an empty slot; an item in two slots counts once", function()
	local w, ns = Mage()
	ns.BisList.ToggleAlt(OFF, GRIMOIRE)
	local own, alts = Row(w, OFF)
	eq(own.item, nil)
	eq(own.name, "-")
	eq(alts[1].item, GRIMOIRE)
	w:Zone(ONYXIA)
	w:Advance(0.2)
	ok(alts[1].frame.here:IsShown() and not own.frame.here:IsShown())
	eq(Shown(w).here, "2 items from Onyxia's Lair")
	ns.BisList.ToggleAlt(MAIN, GRIMOIRE)
	eq(Shown(w).here, "2 items from Onyxia's Lair")
	ns.BisList.ToggleAlt(OFF, GRIMOIRE)
	ns.BisList.ToggleAlt(MAIN, GRIMOIRE)
	ok(not ns.BisList.HasChanges())
end)

test("bis: twelve alternatives a slot at most", function()
	local _, ns = Mage()
	for number = 1, 14 do
		ns.BisList.ToggleAlt(HEAD, 1000 + number)
	end
	local _, alts = ns.BisList.Slot(HEAD)
	eq(#alts, 12)
	ns.BisList.ToggleAlt(HEAD, 1003)
	_, alts = ns.BisList.Slot(HEAD)
	eq(#alts, 11)
	eq(alts[3], 1004)
	ns.BisList.ToggleAlt(HEAD, CROWN)
	eq(#select(2, ns.BisList.Slot(HEAD)), 11, "the slot's own item isn't one")
end)

test("bis: a random suffix the guide asks for shows in the name", function()
	local w, ns = load({ class = "WARLOCK" })
	ns.BisList.Use("warlock-affliction:raid")
	ns.BisList.Set(HEAD, HAT)
	ns.BisWindow.Show()
	eq(Row(w, HEAD).name, "|cff1eff00Master's Hat of Shadow Wrath|r")
end)

test("bis: a quest's title is asked for once, also when the game has none", function()
	local w, ns = load()
	ns.BisList.Use(PRE)
	ns.BisList.Set(NECK, 22149) -- a quest's reward
	ns.BisList.Set(BACK, 13209)
	ns.BisWindow.Show()
	w:Advance(5)
	local times = {}
	for _, quest in ipairs(w.questRequests) do
		times[quest] = (times[quest] or 0) + 1
		eq(times[quest], 1, "quest " .. quest)
	end
	ok(times[5102] and times[5213])
	eq(Row(w, BACK).source, "Quest, Stratholme")
end)

test("bis: another list from the menu; each keeps its own changes, also over a /reload", function()
	local w, ns = Mage()
	ns.BisList.Set(HEAD, HAT)
	ns.BisList.ToggleAlt(HEAD, TURBAN)
	w.menu = nil
	Shown(w).chooser:Click()
	local radio
	for _, each in ipairs(w.menu.radios) do
		if each.text == "Pre-raid BiS" and not radio then
			radio = each
		end
	end
	eq(#w.menu.radios, 9)
	same(w.menu.titles, { "Arcane", "Fire", "Frost" })
	eq(w.menu.dividers, 2)
	for _, each in ipairs(w.menu.radios) do
		eq(each.isSelected(each.value), each.value == RAID, each.value)
	end
	radio.setSelected(radio.value)
	eq(ns.BisList.Current(), PRE)
	eq(Shown(w).chooser.text:GetText(), "Arcane: Pre-raid BiS")
	eq(Row(w, HEAD).item, SORCERER)
	eq(Shown(w).reset, nil, "nothing changed on this one")
	ns.BisList.Set(BACK, DRAPE)
	ns.BisList.Use(RAID)
	eq(Row(w, HEAD).item, HAT)
	eq(Row(w, BACK).item, DRAPE, "the raid set's own")
	-- Over a /reload, and only this character's.
	local saved = w.env.TimmyUIDB
	local again = Mage(RAID, nil, saved)
	eq(Row(again, HEAD).item, HAT)
	eq(select(2, Row(again, HEAD))[1].item, TURBAN)
	-- A slot left empty, and one with only an alternative.
	again.ns.BisList.Set(LEGS, nil)
	again.ns.BisList.ToggleAlt(FEET, 16682)
	again = Mage(RAID, nil, again.env.TimmyUIDB)
	eq(Row(again, LEGS).item, nil)
	eq(Row(again, FEET).source, "Tracker Stillwind, Hyjal Summit")
	eq(select(2, Row(again, FEET))[1].item, 16682)
	again.ns.BisList.Use(PRE)
	eq(Row(again, BACK).item, DRAPE)
	local other = load({ guid = "Player-4372-0C000009" }, saved)
	eq(other.ns.BisList.Current(), nil)
end)

test("bis: Reset asks first, then the whole list is the guide's again", function()
	local w, ns = Mage()
	ns.BisList.Set(HEAD, HAT)
	ns.BisList.ToggleAlt(BACK, 11623)
	local reset = Shown(w).reset
	reset:Click()
	eq(reset.text:GetText(), ns.L.BIS_SURE)
	eq(Row(w, HEAD).item, HAT)
	w:Advance(4)
	eq(reset.text:GetText(), ns.L.BIS_RESET, "not answered: nothing")
	reset:Click()
	reset:Click()
	eq(Row(w, HEAD).item, CROWN)
	eq(#select(2, Row(w, BACK)), 0)
	eq(Shown(w).reset, nil)
	-- The next time it asks again.
	ns.BisList.Set(HEAD, HAT)
	eq(Shown(w).reset.text:GetText(), ns.L.BIS_RESET)
	reset:Click()
	eq(Row(w, HEAD).item, HAT)
end)

test("bis: the Horde gets its own version of an item, and its own quests", function()
	local w, ns = load()
	eq(ns.BisList.MySide(12545), 12543)
	ns.BisList.Use(PRE)
	ns.BisWindow.Show()
	eq(Row(w, RING2).item, 12543, "Songstone of Ironforge")
	eq(Row(w, 13).source, "Quest, Blackrock Spire", "its title is on the way")
	w:Advance(1)
	eq(Row(w, 13).source, "Quest: General Drakkisath's Demise, Blackrock Spire")
	local other = World.new({ missingFiles = {} })
	other.faction = "Horde"
	other:Load(ROOT)
	other.ns.BisList.Use(PRE)
	other.ns.BisWindow.Show()
	other:Advance(1)
	eq(#other.errors, 0)
	eq(Row(other, RING2).item, 12545, "Eye of Orgrimmar")
	eq(Row(other, 13).source, "Quest: For The Horde!, Blackrock Spire")
end)

test("bis: the tooltip has the item, every place it comes from and a set piece's token", function()
	local w, ns = Mage()
	w.tooltip = {}
	w:Hover(Row(w, HEAD).frame)
	eq(w.tooltip[2][1], "SetItemByID")
	eq(w.tooltip[2][2], CROWN)
	same(TooltipText(w), { "Onyxia, Onyxia's Lair", ns.L.BIS_TOKEN:format("Corrupted Helm of the Warden") })
	w:Equip(MAIN, STAFF)
	w:Advance(0.2)
	w.tooltip = {}
	w:Hover(Row(w, MAIN).frame)
	same(TooltipText(w), { "Kathris, Hyjal Summit", ns.L.BIS_WORN })
	w.tooltip = {}
	w:Hover(Row(w, OFF).frame)
	eq(#w.tooltip, 1, "an empty slot: nothing but hiding the last one")
end)

test("bis: a Shift-click links the item instead of opening its slot", function()
	local w = Mage()
	w:Shift(true)
	Row(w, MAIN).frame:Click()
	eq(w.linked, w:ItemLinkOf(STAFF))
	eq(Shown(w).slot, nil)
	w:Shift(false)
	Row(w, MAIN).frame:Click()
	ok(Shown(w).slot)
end)

test("bis: an item the client doesn't know yet shows its name all the same", function()
	local w, ns = load({ class = "DRUID" })
	ns.BisList.Use("druid-restoration:raid")
	ns.BisWindow.Show()
	eq(Row(w, MAIN).name, "Taldramir, the Whispering Wood")
	eq(Row(w, MAIN).source, "Legendary questline, Hyjal Summit")
	w.tooltip = {}
	w:Hover(Row(w, MAIN).frame)
	eq(w.tooltip[2][1], "SetText")
	eq(w.tooltip[2][2], "Taldramir, the Whispering Wood")
end)

test("bis: a paladin's, shaman's and druid's ranged slot is their relic's", function()
	local w, ns = load({ class = "PALADIN" })
	ns.BisList.Use("paladin-holy:raid")
	ns.BisWindow.Show()
	eq(Row(w, 18).label, "Relic")
	for class, label in pairs({ SHAMAN = "Relic", DRUID = "Relic", WARRIOR = "Ranged", MAGE = "Ranged" }) do
		eq(load({ class = class }).ns.BisList.SlotName(18), label, class)
	end
end)

test("bis: saved data that can't be used is dropped, the rest kept", function()
	local guid = "Player-4372-00000001"
	local _, ns = load(nil, {
		schema = 4,
		setupDone = true,
		bis = {
			[guid] = {
				list = RAID,
				changes = {
					[RAID] = {
						[HEAD] = { item = HAT, alts = { TURBAN, TURBAN, "x", -3, 2.5 } },
						[BACK] = { item = "cloak" },
						[OFF] = { item = 0 },
						[99] = { item = 5 },
						[LEGS] = 7,
					},
					[PRE] = "nothing",
					[3] = {},
				},
			},
			[7] = { list = RAID },
			other = "text",
		},
	})
	eq(ns.BisList.Current(), RAID)
	eq(ns.db.bis[7], nil)
	eq(ns.db.bis.other, nil)
	local item, alts = ns.BisList.Slot(HEAD)
	eq(item, HAT)
	same(alts, { TURBAN })
	eq((ns.BisList.Slot(BACK)), DRAPE)
	eq((ns.BisList.Slot(OFF)), nil)
	eq((ns.BisList.Slot(LEGS)), 278520)
	-- A list the addon no longer has, or another class's: pick one again.
	local w =
		load(nil, { schema = 4, setupDone = true, bis = { [guid] = { list = "mage-arcane:gone", changes = {} } } })
	eq(w.ns.BisList.Current(), nil)
	w:Timmy("bis")
	eq(#Shown(w).choices, 9)
	w = load(nil, { schema = 4, setupDone = true, bis = { [guid] = { list = "rogue-combat:pre", changes = {} } } })
	eq(w.ns.BisList.Current(), nil)
	w = load(nil, { schema = 4, setupDone = true, bis = "broken" })
	eq(w.ns.BisList.Current(), nil)
end)

test("bis: the settings' button opens the window instead of the settings", function()
	local w, ns = load()
	PageButton(w, "loot", ns.L.BUTTON_BIS_OPEN):Click()
	ok(Shown(w).shown)
	ok(not ns.Window.IsShown())
end)

test("bis: an update installed while the game ran: chat says to restart", function()
	local w = World.new({
		missingFiles = {
			["Bis\\Data.lua"] = true,
			["Bis\\Sources.lua"] = true,
			["Bis\\List.lua"] = true,
			["Bis\\Window.lua"] = true,
		},
		reload = true,
	})
	w:Load(ROOT, { schema = 4, setupDone = true, bis = { x = { list = RAID, changes = {} } } })
	w:Advance(1)
	local line = PREFIX .. w.ns.L.RESTART_NEEDED
	w.printed = {}
	w:Timmy("bis")
	PageButton(w, "loot", w.ns.L.BUTTON_BIS_OPEN):Click()
	same(w.printed, { line, line })
	eq(#w.errors, 0)
	eq(w.env.TimmyUIDB.bis.x.list, RAID, "the saved lists are left alone")
end)

------------------------------------------------------------------------------
-- The data

-- What the guides list and no one knows the source of yet (2026-12-15).
local UNKNOWN = {
	[20525] = true,
	[278223] = true,
	[278323] = true,
	[278408] = true,
	[278444] = true,
	[278446] = true,
	[278448] = true,
	[278452] = true,
	[278460] = true,
	[278486] = true,
	[278495] = true,
	[278498] = true,
	[278506] = true,
	[278507] = true,
	[278522] = true,
	[279518] = true,
	[280205] = true,
	[280208] = true,
	[280209] = true,
	[280211] = true,
	[282027] = true,
}

test("bis: the data: every class has its specs' lists, every item a source but those no one knows", function()
	local _, ns = load()
	local Data, Sources = ns.BisData, ns.BisSources
	local classes, keys, sets, checked = {}, {}, 0, {}
	local function Check(item, where)
		ok(item, where)
		if not checked[item] then
			checked[item] = true
			local known = #Sources.Of(item) > 0
			eq(known, not UNKNOWN[item], where .. ": a source for item " .. item)
			for _, source in ipairs(Sources.Of(item)) do
				local text = Sources.Text(source)
				ok(text ~= "" and not text:find("nil"), where .. ": item " .. item .. " comes from " .. text)
			end
		end
	end
	for _, spec in ipairs(Data.SPECS) do
		classes[spec.class] = (classes[spec.class] or 0) + 1
		ok(not keys[spec.key], spec.key .. " once")
		keys[spec.key] = true
		local names = {}
		for _, set in ipairs(spec.sets) do
			sets = sets + 1
			local key = spec.key .. ":" .. set.key
			ok(not keys[key] and not names[set.name], key .. " once")
			keys[key], names[set.name] = true, true
			local count = 0
			for slot, item in set.items:gmatch("(%d+)=(%d+)") do
				count = count + 1
				ok(ns.L.BIS_SLOTS[tonumber(slot)], key .. ": slot " .. slot)
				Check(tonumber(item), key)
			end
			ok(count >= 15 and count <= 17, key .. " has " .. count .. " items")
		end
		for slot, packed in pairs(spec.options) do
			ok(ns.L.BIS_SLOTS[slot], spec.key)
			local seen = {}
			for item, tag in packed:gmatch("(%d+):(%d+)") do
				ok(Data.TAGS[tonumber(tag)], spec.key .. ": a rank")
				ok(not seen[item], spec.key .. ": item " .. item .. " once")
				seen[item] = true
				Check(tonumber(item), spec.key)
			end
			ok(next(seen), spec.key .. ": slot " .. slot)
		end
	end
	eq(sets, 72)
	for class, count in pairs({ DRUID = 4, MAGE = 3, PRIEST = 3, ROGUE = 3, WARRIOR = 3 }) do
		eq(classes[class], count, class)
	end
	for item in pairs(UNKNOWN) do
		ok(checked[item], item .. " is in no guide any more")
	end
end)

test("bis: the data: every line of sources reads, with a place, an NPC's name or words", function()
	local _, ns = load()
	local Data, Sources = ns.BisData, ns.BisSources
	for index, line in ipairs(Data.SOURCES) do
		local item = tonumber(line:match(",(%d+),"))
		ok(item, "line " .. index)
		ok(line:find("^%l%u?[^,]*,[%d,]+,$"), "line " .. index .. ": " .. line:sub(1, 60))
		if not line:find("^k") then
			local found = false
			for _, source in ipairs(Sources.Of(item)) do
				found = found or Sources.Text(source) ~= ""
			end
			ok(found, "line " .. index .. ": " .. line:sub(1, 60))
		end
	end
	-- A few known ones, of every kind.
	local function First(item)
		local source = Sources.Of(item)[1]
		return source and Sources.Text(source) or nil
	end
	eq(First(16963), nil, "not in Forever yet")
	eq(First(14624), "Several bosses, Scholomance")
	eq(First(287040), "Trash, The Shaper's Terrace")
	eq(First(18495), "Chest, Dire Maul North")
	eq(First(266153), "Legendary questline, Hyjal Summit")
	eq(First(275982), "The Watchers, Exalted")
	eq(First(272603), ns.L.BIS_PVP)
	eq(First(20069), "The League of Arathor, Exalted")
	eq(First(647), ns.L.BIS_WORLD_DROP)
	eq(First(19426), "Gelvas Grimegate, Darkmoon Faire")
	eq(First(278477), "The Wild King, Hyjal Summit")
	eq(First(278457), "Council of Thorns, Hyjal Summit")
	eq(First(11603), "The Behemoth, Blackrock Mountain")
end)
