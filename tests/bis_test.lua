-- The BiS Tracker (Bis/): the guides' lists, your changes to them, where items come from, what lights up in
-- the instance you are in.
local HEAD, NECK, SHOULDERS, BACK, HANDS, LEGS, FEET = 1, 2, 3, 15, 10, 7, 8
local RING1, RING2, TRINKET1, MAIN, OFF = 11, 12, 13, 16, 17
local CROWN, HAT, TURBAN, SORCERER, DRAPE = 280455, 10250, 22267, 226935, 278270
local STAFF, GRIMOIRE, SIGNET, WYRM = 278229, 17067, 278981, 278395
local SIGIL = 20525 -- a trinket no one knows the source of
local SPAULDERS = 278987 -- a Barrow Deeps item no one is sure whose it is
local RAID, PRE = "mage-arcane:raid", "mage-arcane:pre"
local HYJAL = { name = "Hyjal Summit", type = "raid", map = 2981 }
local BARROW = { name = "The Barrow Deeps", type = "raid", map = 3052 }
local ONYXIA = { name = "Onyxia's Lair", type = "raid", map = 249 }
local PREFIX = "|cff4fb3ffGrey Tools|r: "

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

-- A mage with a list of their own made from list `key` (the Arcane raid set unless given), named `name`
-- ("Mine" unless given), in use, the window open.
local function Yours(key, name, options, sv)
	local w, ns = Mage(key, options, sv)
	ns.BisList.New(name or "Mine")
	w:Advance(0.2)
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
	for _, key in ipairs({ "newList", "nameBox", "rename", "delete" }) do
		eq(shown[key], nil, key)
	end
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
	-- A raid set's piece comes from its token's boss.
	eq(sources[HEAD], "Onyxia, Onyxia's Lair")
	eq(sources[SHOULDERS], "Kathris the Haunted, Hyjal Summit")
	eq(sources[5], "The Wild King, Hyjal Summit")
	eq(sources[FEET], "Tracker Stillwind, Hyjal Summit")
	eq(sources[HANDS], "Ravus, The Barrow Deeps")
	eq(sources[BACK], "Ancient of Decay, Hyjal Summit")
	eq(sources[6], "Tailoring")
	eq(sources[NECK], "The Wild King, Hyjal Summit")
	eq(sources[RING1], "Sonya Darkhallow, The Barrow Deeps", "whose loot is in a chest")
	eq(Row(w, OFF).name, "-", "a staff: nothing in the off hand")
	eq(sources[OFF], "")
	-- On a list of yours, an item whose raid is known but not its boss, and one no one knows the source of.
	w.ns.BisList.New()
	w.ns.BisList.Set(SHOULDERS, SPAULDERS)
	w.ns.BisList.Set(TRINKET1, SIGIL)
	w:Advance(0.2)
	eq(Row(w, SHOULDERS).source, "The Barrow Deeps")
	eq(Row(w, TRINKET1).source, "Source not known")
	w:Zone(BARROW)
	w:Advance(0.2)
	ok(Row(w, SHOULDERS).here, "somewhere in there")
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
	ok(not Row(w, HANDS).here, "the gloves' token drops in the Barrow Deeps")
	ok(not Row(w, HEAD).here, "Onyxia's")
	ok(not Row(w, 6).here, "crafted")
	local count = 0
	for _, row in ipairs(Shown(w).rows) do
		count = count + (row.here and 1 or 0)
	end
	eq(Shown(w).here, count .. " items from Hyjal Summit")
	w:Zone(BARROW)
	w:Advance(0.2)
	ok(Row(w, HANDS).here and not Row(w, BACK).here)
	ok(Row(w, RING1).here)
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
	local w = Mage(RAID, { equipped = { [MAIN] = STAFF }, bank = { [SIGNET] = 1 } })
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
	eq(slot.note, w.ns.L.BIS_READ_ONLY, "a guide's list: to look at only")
	eq(slot.box, nil)
	ok(Row(w, HEAD).picked)
	eq(slot.rows[1].item, CROWN)
	ok(not slot.rows[1].buttons)
	eq(slot.rows[1].detail, "|cffffffffBiS|r  ·  Onyxia, Onyxia's Lair")
	eq(slot.rows[2].item, 278280)
	eq(slot.rows[2].detail, "|cffffffffGreat|r  ·  Sylvestris and Stormwraith, Hyjal Summit")
	eq(slot.rows[4].item, SORCERER)
	eq(slot.rows[4].detail, "|cffffffffPre-raid BiS|r  ·  Tier 0.5 quests")
	eq(slot.rows[5].item, TURBAN)
	eq(slot.rows[5].detail, "|cffffffffGood|r  ·  General Drakkisath, Upper Blackrock Spire")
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
	local w, ns = Yours()
	Row(w, HEAD).frame:Click()
	eq(Shown(w).slot.note, "")
	ok(Shown(w).slot.rows[1].buttons, "a list of yours: BiS and Alt")
	w:Type(Shown(w).slot.box, tostring(HAT))
	local first = Shown(w).slot.rows[1]
	eq(first.item, HAT)
	eq(first.name, "|cff1eff00Master's Hat|r")
	eq(first.detail, "World drop")
	first.frame.bisButton:Click()
	eq(Row(w, HEAD).item, HAT)
	eq(Row(w, HEAD).source, "World drop")
	ok(Shown(w).slot.rows[1].bis)
	eq(Edit(w, HEAD, CROWN).bis, false, "the guide's is still there to go back to")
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
	-- The guide's list it came from is as it was.
	ns.BisList.Use(RAID)
	eq(Row(w, HEAD).item, CROWN)
	eq(Shown(w).slot.box, nil)
end)

test("bis: the slot's items: each once, with the guide's rank; nothing of the last slot's stays", function()
	local w = Yours(PRE)
	Row(w, HEAD).frame:Click()
	local slot, times = Shown(w).slot, 0
	for _, row in ipairs(slot.rows) do
		if row.item == SORCERER then
			times = times + 1
			eq(row.detail, "|cffffffffPre-raid BiS|r  ·  Tier 0.5 quests")
			ok(row.bis, "the list's own")
		end
	end
	eq(times, 1, "the list's own, also in the ranking")
	eq(#slot.rows, 10)
	-- Something typed, and the list scrolled: the next slot starts afresh, with its own rows only.
	w:Type(slot.box, tostring(HAT))
	eq(#Shown(w).slot.rows, 11)
	Row(w, BACK).frame:Click()
	slot = Shown(w).slot
	eq(slot.title, "Back")
	eq(slot.box:GetText(), "")
	eq(#slot.rows, 5)
	eq(slot.offset, 0)
	Row(w, HEAD).frame:Click()
	eq(#Shown(w).slot.rows, 10, "the hat is gone")
end)

test("bis: in the slot's window too: lit where it drops, the tooltip, a Shift-click; Enter lets go", function()
	local w = Yours()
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
	eq(Row(w, HEAD).item, HAT)
end)

test("bis: the box takes an item ID or a linked item: a Shift-click on one while it has the cursor", function()
	local w, ns = Yours()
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
	local w, ns = Yours()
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
	local w = Yours()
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
	-- The guide's item again.
	Edit(w, HEAD, CROWN).frame.bisButton:Click()
	eq(Row(w, HEAD).item, CROWN)
end)

test("bis: BiS on the slot's own item leaves the slot empty; BiS again brings it back", function()
	local w = Yours()
	Edit(w, HEAD, CROWN).frame.bisButton:Click()
	eq(Row(w, HEAD).item, nil)
	eq(Row(w, HEAD).name, "-")
	eq(Shown(w).subtitle, "0 of 15")
	Edit(w, HEAD, CROWN).frame.bisButton:Click()
	eq(Row(w, HEAD).item, CROWN)
	eq(Shown(w).subtitle, "0 of 16")
end)

test("bis: a ring already in the other slot changes places", function()
	local w = Yours()
	eq(Row(w, RING1).item, SIGNET)
	eq(Row(w, RING2).item, WYRM)
	Edit(w, RING1, 1) -- opens the slot
	w:Type(Shown(w).slot.box, tostring(WYRM))
	Edit(w, RING1, WYRM).frame.bisButton:Click()
	eq(Row(w, RING1).item, WYRM)
	eq(Row(w, RING2).item, SIGNET)
	-- From the other side, with its alternatives staying where they are; then with this one empty.
	local _, ns = w, w.ns
	ns.BisList.ToggleAlt(RING1, 22339)
	ns.BisList.Set(RING2, WYRM)
	eq(Row(w, RING2).item, WYRM)
	local own, alts = Row(w, RING1)
	eq(own.item, SIGNET)
	eq(alts[1] and alts[1].item, 22339)
	ns.BisList.Set(RING2, nil)
	ns.BisList.Set(RING2, SIGNET)
	eq(Row(w, RING2).item, SIGNET)
	eq(Row(w, RING1).item, nil, "what ring 2 had: nothing")
	-- A ring that was an alternative where it goes now is that slot's item only.
	ns.BisList.Use(RAID)
	ns.BisList.New("Fresh")
	ns.BisList.ToggleAlt(RING2, SIGNET)
	ns.BisList.ToggleAlt(RING2, 22339)
	ns.BisList.Set(RING1, WYRM)
	own, alts = Row(w, RING2)
	eq(own.item, SIGNET)
	eq(#alts, 1)
	eq(alts[1].item, 22339)
	ns.BisList.Use(RAID)
	ns.BisList.New("Fresh again")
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
	eq(Shown(w).slot.rows[1].item, GRIMOIRE, "an empty slot: the ranking alone")
end)

test("bis: alternatives for an empty slot; an item in two slots counts once", function()
	local w, ns = Yours()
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
	eq(Shown(w).here, "1 item from Onyxia's Lair")
end)

test("bis: twelve alternatives a slot at most", function()
	local _, ns = Yours()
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
	ns.BisList.New()
	ns.BisList.Set(HEAD, HAT)
	ns.BisWindow.Show()
	eq(Row(w, HEAD).name, "|cff1eff00Master's Hat of Shadow Wrath|r")
end)

test("bis: a quest's title is asked for once, also when the game has none", function()
	local w, ns = load()
	ns.BisList.Use(PRE)
	ns.BisList.New()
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

test("bis: the menu has the guides' lists, then yours; each keeps its own items, also over a /reload", function()
	local w, ns = Yours(RAID, "Hit capped")
	ns.BisList.Set(HEAD, HAT)
	ns.BisList.ToggleAlt(HEAD, TURBAN)
	local mine = ns.BisList.Current()
	ns.BisList.Use(PRE)
	ns.BisList.New("Dungeons")
	ns.BisList.Set(BACK, DRAPE)
	w.menu = nil
	Shown(w).chooser:Click()
	same(w.menu.titles, { "Arcane", "Fire", "Frost", "Your lists" })
	eq(w.menu.dividers, 3)
	eq(#w.menu.radios, 11)
	same({ w.menu.radios[10].text, w.menu.radios[11].text }, { "Hit capped", "Dungeons" })
	local dungeons = ns.BisList.Current()
	for _, each in ipairs(w.menu.radios) do
		eq(each.isSelected(each.value), each.value == dungeons, each.value)
	end
	w.menu.radios[10].setSelected(w.menu.radios[10].value)
	eq(ns.BisList.Current(), mine)
	eq(Shown(w).chooser.text:GetText(), "Hit capped")
	eq(Row(w, HEAD).item, HAT)
	eq(Row(w, BACK).item, DRAPE, "the raid set's own")
	-- Over a /reload, and only this character's.
	local saved = w.env.TimmyUIDB
	local again = Mage(mine, nil, saved)
	eq(Row(again, HEAD).item, HAT)
	eq(select(2, Row(again, HEAD))[1].item, TURBAN)
	-- A slot left empty, and one with only an alternative.
	again.ns.BisList.Set(LEGS, nil)
	again.ns.BisList.ToggleAlt(FEET, 16682)
	again = Mage(mine, nil, again.env.TimmyUIDB)
	eq(Row(again, LEGS).item, nil)
	eq(Row(again, FEET).source, "Tracker Stillwind, Hyjal Summit")
	eq(select(2, Row(again, FEET))[1].item, 16682)
	again.ns.BisList.Use(dungeons)
	eq(Row(again, BACK).item, DRAPE)
	eq(Row(again, HEAD).item, SORCERER)
	local other = load({ guid = "Player-4372-0C000009" }, saved)
	eq(other.ns.BisList.Current(), nil)
	eq(#other.ns.BisList.Choices(), 3, "no lists of the other character's")
	other.ns.BisList.Use(mine)
	eq(other.ns.BisList.Current(), nil)
end)

test("bis: Delete asks first; then the guide's list it came from is in use", function()
	local w, ns = Yours()
	local first = ns.BisList.Current()
	ns.BisList.New("Copy of mine")
	local copy = ns.BisList.Current()
	local delete = Shown(w).delete
	delete:Click()
	eq(delete.text:GetText(), ns.L.BIS_SURE)
	eq(ns.BisList.Current(), copy)
	w:Advance(4)
	eq(delete.text:GetText(), ns.L.BIS_DELETE, "not answered: nothing")
	delete:Click()
	delete:Click()
	eq(ns.BisList.Current(), RAID, "a copy of yours goes back to the guide's list too")
	eq(Shown(w).delete, nil, "a guide's list can't be deleted")
	eq(Shown(w).rename, nil)
	ok(Shown(w).newList)
	ns.BisList.Use(copy)
	eq(ns.BisList.Current(), RAID, "gone")
	ns.BisList.Use(first)
	eq(ns.BisList.Current(), first, "the other one is still there")
	-- "Sure?" is for the list it was asked on.
	ns.BisList.New("Third")
	local third = ns.BisList.Current()
	Shown(w).delete:Click()
	ns.BisList.Use(first)
	Shown(w).delete:Click()
	eq(ns.BisList.Current(), first, "asked again, for this one")
	eq(Shown(w).delete.text:GetText(), ns.L.BIS_SURE)
	ns.BisList.Use(third)
	eq(ns.BisList.Current(), third)
	-- A guide's list shown meanwhile: asked afresh after.
	Shown(w).delete:Click()
	ns.BisList.Use(RAID)
	ns.BisList.Use(third)
	eq(Shown(w).delete.text:GetText(), ns.L.BIS_DELETE)
	-- One the guide's list of has gone: pick one.
	ns.BisList.Use(first)
	w:Advance(4)
	ns.db.bis[w.playerGUID].lists[1].from = "mage-arcane:gone"
	Shown(w).delete:Click()
	Shown(w).delete:Click()
	eq(ns.BisList.Current(), nil)
	eq(Shown(w).subtitle, ns.L.BIS_PICK)
end)

test("bis: a guide's list can't be changed: no BiS, Alt or box, and a list of its own to change", function()
	local w, ns = Mage()
	eq(Shown(w).newList and Shown(w).newList.tooltip, ns.L.BIS_NEW_TIP)
	ns.BisList.Set(HEAD, HAT)
	ns.BisList.ToggleAlt(HEAD, TURBAN)
	eq(Row(w, HEAD).item, CROWN)
	eq(#select(2, Row(w, HEAD)), 0)
	ok(not ns.BisList.IsYours())
	Row(w, HEAD).frame:Click()
	local slot = Shown(w).slot
	eq(slot.box, nil)
	eq(slot.note, ns.L.BIS_READ_ONLY)
	for _, row in ipairs(slot.rows) do
		ok(not row.buttons, "item " .. row.item)
	end
	eq(#ns.BisList.Options(4), 0, "a shirt: no ranking")
	-- Typed in the box while it was yours: gone on a guide's list.
	ns.BisList.New()
	w:Type(Shown(w).slot.box, tostring(HAT))
	eq(Shown(w).slot.rows[1].item, HAT)
	ns.BisList.Use(RAID)
	eq(Shown(w).slot.rows[1].item, CROWN)
end)

test("bis: a guide's item its ranking lacks shows with the list's kind, one it doesn't rate without any", function()
	local w, ns = load({ class = "DRUID" })
	ns.BisWindow.Show()
	ns.BisList.Use("druid-feral-dps:raid")
	Row(w, HEAD).frame:Click()
	local first = Shown(w).slot.rows[1]
	same({ first.item, first.detail }, { 278488, "|cffffffffRaid BiS|r  ·  The Wild King, Hyjal Summit" })
	ns.BisList.Use("druid-restoration:raid")
	eq(Edit(w, FEET, 278455).detail, "|cffffffffGreat|r  ·  Council of Thorns, Hyjal Summit")
	eq(Edit(w, FEET, 278556).detail, "Darlissa, The Barrow Deeps")
end)

test("bis: New list copies the list shown and asks for its name where the list's button was", function()
	local w, ns = Mage()
	Shown(w).newList:Click()
	local shown = Shown(w)
	local box = shown.nameBox
	ok(box and box:HasFocus(), "the name box, ready to type")
	eq(shown.chooser, nil)
	eq(box:GetText(), "Arcane Raid BiS")
	ok(ns.BisList.IsYours())
	eq(Row(w, HEAD).item, CROWN, "a copy of every slot")
	ok(shown.rename and shown.delete)
	w:Type(box, "  Tanky   |cffff0000Arcane|r  ")
	box:GetScript("OnEnterPressed")(box)
	shown = Shown(w)
	eq(shown.nameBox, nil)
	eq(shown.chooser.text:GetText(), "Tanky Arcane")
	-- The header's buttons, right to left before the X: Delete, Rename, New list.
	same({ shown.delete:GetPoint(1) }, { "RIGHT", shown.close, "LEFT", -6, 0 })
	same({ shown.rename:GetPoint(1) }, { "RIGHT", shown.delete, "LEFT", -6, 0 })
	same({ shown.newList:GetPoint(1) }, { "RIGHT", shown.rename, "LEFT", -6, 0 })
	-- Escape keeps the name it had; a name taken gets a number. A copy of yours has your alternatives too.
	ns.BisList.ToggleAlt(HEAD, TURBAN)
	shown.newList:Click()
	box = Shown(w).nameBox
	eq(box:GetText(), "Tanky Arcane 2", "a copy of yours")
	w:Type(box, "Something else")
	box:GetScript("OnEscapePressed")(box)
	eq(Shown(w).chooser.text:GetText(), "Tanky Arcane 2")
	eq(select(2, ns.BisList.Slot(HEAD))[1], TURBAN)
	-- Rename: the box again; a name another list has gets a number, nothing typed keeps the one it had.
	Shown(w).rename:Click()
	box = Shown(w).nameBox
	eq(box:GetText(), "Tanky Arcane 2")
	w:Type(box, "TANKY arcane")
	box:GetScript("OnEnterPressed")(box)
	eq(Shown(w).chooser.text:GetText(), "TANKY arcane 2")
	Shown(w).rename:Click()
	w:Type(Shown(w).nameBox, "   ")
	Shown(w).nameBox:GetScript("OnEnterPressed")(Shown(w).nameBox)
	eq(ns.BisList.Name(), "TANKY arcane 2")
	-- At most 40 letters; one taken gets its number within them.
	ok(ns.BisList.Rename(string.rep("é", 30)))
	eq(ns.BisList.Name(), string.rep("é", 20))
	ns.BisList.New(string.rep("é", 30))
	eq(ns.BisList.Name(), string.rep("é", 18) .. " 2")
	ok(not ns.BisList.Rename("   "), "nothing to call it")
	ok(ns.BisList.Rename("Direct"))
	eq(Shown(w).chooser.text:GetText(), "Direct", "the open window keeps up")
	-- The window shut while naming: the name typed is kept.
	Shown(w).rename:Click()
	w:Type(Shown(w).nameBox, "Last one")
	Shown(w).frame:Hide()
	eq(ns.BisList.Name(), "Last one")
	ns.BisWindow.Show()
	ok(Shown(w).chooser and not Shown(w).nameBox)
	-- A guide's list has no name of yours to change; its only button: New list.
	ns.BisList.Use(RAID)
	ok(not ns.BisList.Rename("Mine"))
	eq(ns.BisList.Name(), "Arcane: Raid BiS")
	same({ Shown(w).newList:GetPoint(1) }, { "RIGHT", Shown(w).close, "LEFT", -6, 0 })
end)

test("bis: what was typed for one list's slot isn't offered on another's", function()
	local w, ns = Yours(RAID, "One")
	local one = ns.BisList.Current()
	ns.BisList.Use(RAID)
	ns.BisList.New("Two")
	ns.BisList.Use(one)
	Row(w, HEAD).frame:Click()
	w:Type(Shown(w).slot.box, tostring(HAT))
	Shown(w).slot.box:GetScript("OnEnterPressed")(Shown(w).slot.box)
	ok(Edit(w, HEAD, HAT), "the hat, on One")
	ns.BisList.Use("yours:2")
	eq(Edit(w, HEAD, HAT), nil, "not on Two")
	ns.BisList.Use(one)
	ok(Edit(w, HEAD, HAT), "One's own")
end)

test("bis: fifty lists of your own at most", function()
	local w, ns = Mage()
	for _ = 1, 50 do
		ok(ns.BisList.New())
		ns.BisList.Use(RAID)
	end
	w.printed = {}
	Shown(w).newList:Click()
	eq(w.printed[1], PREFIX .. ns.L.BIS_TOO_MANY)
	eq(Shown(w).nameBox, nil)
	eq(ns.BisList.Current(), RAID)
end)

test("bis: changes made to a guide's list before become a list of yours, in use if it was", function()
	local guid = "Player-4372-00000001"
	local sv = {
		schema = 4,
		setupDone = true,
		bis = {
			[guid] = {
				list = PRE,
				changes = {
					[RAID] = { [13] = { item = 22268 }, [OFF] = { alts = { GRIMOIRE } } },
					[PRE] = { [6] = { alts = { 272393, 11662 } } },
					["mage-arcane:gone"] = { [HEAD] = { item = HAT } },
				},
			},
			["Player-4372-00000002"] = {
				list = "rogue-combat:pre",
				changes = { ["rogue-combat:pre"] = { [1] = { item = 7 } } },
			},
		},
	}
	local w, ns = load(nil, sv)
	eq(ns.BisList.Current(), "yours:1", "the one in use")
	eq(ns.BisList.Name(), "Arcane Pre-raid BiS, edited")
	ns.BisList.Use("yours:2")
	eq(ns.BisList.Name(), "Arcane Raid BiS, edited")
	ok(ns.BisList.IsYours())
	eq((ns.BisList.Slot(13)), 22268, "the change")
	eq((ns.BisList.Slot(HEAD)), CROWN, "the guide's item in the other slots")
	local none, under = ns.BisList.Slot(OFF)
	eq(none, nil, "a slot the guide leaves empty")
	eq(under[1], GRIMOIRE, "with the alternative under it")
	ns.BisList.Use("yours:1")
	local item, alts = ns.BisList.Slot(6)
	same({ item, alts[1], alts[2] }, { 18405, 272393, 11662 }, "alternatives under the guide's item")
	eq(ns.db.bis[guid].changes, nil, "taken over")
	-- Without a list in use, yours are there to pick too.
	ns.db.bis[guid].list = nil
	w:Timmy("bis")
	same(Shown(w).sections, { "ARCANE", "FIRE", "FROST", "YOUR LISTS" })
	eq(#Shown(w).choices, 11)
	Shown(w).choices[10].frame:Click()
	eq(ns.BisList.Current(), "yours:1")
	-- Another character's wait until they log in.
	ok(ns.db.bis["Player-4372-00000002"].changes)
	local saved = w.env.TimmyUIDB
	local rogue = load({ guid = "Player-4372-00000002", class = "ROGUE" }, saved)
	eq(rogue.ns.BisList.Name(), "Combat Pre-raid BiS, edited")
	eq((rogue.ns.BisList.Slot(1)), 7)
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
	same(TooltipText(w), { "Kathris the Haunted, Hyjal Summit", ns.L.BIS_WORN })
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
				list = "yours:4",
				lists = {
					[4] = {
						name = "  Mine  ",
						spec = "mage-arcane",
						from = RAID,
						slots = {
							[HEAD] = { item = HAT, alts = { TURBAN, TURBAN, "x", -3, 2.5 } },
							[BACK] = { item = "cloak" },
							[OFF] = { item = 0 },
							[99] = { item = 5 },
							[LEGS] = 7,
						},
					},
					[5] = { name = "", slots = {} },
					[6] = "nothing",
					x = { name = "Mine" },
					[2.5] = { name = "Half" },
				},
				nextID = "x",
			},
			[7] = { list = RAID },
			other = "text",
		},
	})
	eq(ns.BisList.Current(), "yours:4")
	eq(ns.BisList.Name(), "Mine")
	eq(ns.db.bis[7], nil)
	eq(ns.db.bis.other, nil)
	local item, alts = ns.BisList.Slot(HEAD)
	eq(item, HAT)
	same(alts, { TURBAN })
	eq((ns.BisList.Slot(BACK)), nil, "no item")
	eq((ns.BisList.Slot(OFF)), nil)
	eq((ns.BisList.Slot(LEGS)), nil)
	eq(#ns.BisList.Choices()[4].sets, 1, "only the list that can be used")
	ok(#ns.BisList.Options(HEAD) > 0, "its spec's ranking")
	ns.BisList.New()
	eq(ns.BisList.Current(), "yours:5", "numbered after the highest kept")
	ns.BisList.Delete()
	eq(ns.BisList.Current(), RAID, "the guide's list the first came from")
	-- A list the addon no longer has, or another class's: pick one again.
	local w = load(nil, { schema = 4, setupDone = true, bis = { [guid] = { list = "mage-arcane:gone" } } })
	eq(w.ns.BisList.Current(), nil)
	w:Timmy("bis")
	eq(#Shown(w).choices, 9)
	w = load(nil, { schema = 4, setupDone = true, bis = { [guid] = { list = "rogue-combat:pre" } } })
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

-- What the guides list and no one knows the source of (2026-12-26): not AllTheThings, Wowhead nor the
-- DungeonJournal addon.
local UNKNOWN = {
	[SIGIL] = true,
	[284716] = true, -- Band of the Better Half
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
				ok(tag == "0" or Data.TAGS[tonumber(tag)], spec.key .. ": a rank, or none")
				ok(not seen[item], spec.key .. ": item " .. item .. " once")
				seen[item] = true
				Check(tonumber(item), spec.key)
			end
			ok(next(seen), spec.key .. ": slot " .. slot)
		end
	end
	eq(sets, 84)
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
	eq(First(18495), "Gordok Tribute, Dire Maul North")
	eq(First(11923), "Chest of The Seven, Blackrock Depths")
	eq(First(18709), "Arena Treasure Chest, Stranglethorn Vale")
	eq(First(10783), "Several bosses, Sunken Temple")
	eq(First(266153), "Legendary questline, Hyjal Summit")
	eq(First(275982), "The Watchers, Exalted")
	eq(First(272603), ns.L.BIS_PVP)
	eq(First(20069), "The League of Arathor, Exalted")
	eq(First(647), ns.L.BIS_WORLD_DROP)
	eq(First(19426), "Gelvas Grimegate, Darkmoon Faire")
	eq(First(278477), "The Wild King, Hyjal Summit")
	eq(First(278457), "Council of Thorns, Hyjal Summit")
	eq(First(11603), "The Behemoth, Blackrock Mountain")
	eq(First(278975), "Del'lynar Songwood, The Barrow Deeps")
	eq(First(278946), "Umbrinoth, The Barrow Deeps")
	eq(First(280453), "Sonya Darkhallow, The Barrow Deeps", "the leggings' token")
	eq(First(17754), "Lord Vyletongue, Maraudon")
	eq(First(19321), "Stormpike Guard, Exalted")
	eq(First(9372), "Jang'thraze and Sang'thraze (Zul'Farrak)")
	eq(First(272403), "Pix Xizzix, Stranglethorn Vale", "a boss never seen dropping it isn't given")
end)

test("bis: the data: a guide's raid items name their boss, not just the raid", function()
	local _, ns = load()
	local Data, Sources = ns.BisData, ns.BisSources
	local function Check(item, where)
		for _, source in ipairs(Sources.Of(tonumber(item))) do
			ok(source.kind ~= "instance", where .. ": item " .. item .. " says only " .. Sources.Text(source))
		end
	end
	for _, spec in ipairs(Data.SPECS) do
		for _, set in ipairs(spec.sets) do
			for item in set.items:gmatch("=(%d+)") do
				Check(item, spec.key .. ":" .. set.key)
			end
		end
		for _, packed in pairs(spec.options) do
			for item in packed:gmatch("(%d+):") do
				Check(item, spec.key)
			end
		end
	end
end)
