-- Loot council, the council's window. Left, the session's items in the order they dropped: the boss, how
-- many Need (and OS), the winner and, for whoever holds an item, what is left of its trade time. Right, the
-- picked item and its raiders: Need first by roll, then OS (off-spec) by roll, then Pass, then those who
-- haven't answered; each with what they
-- wear where it goes (its item level, and the drop's against it) and their note, in full on hover. A click
-- on a raider awards them the item (or clears that): a council member's as well as the master looter's
-- (Session.lua tells the raid). The master looter takes an item out (or puts it back) with a right-click on
-- it. Over the items, a filter by where they dropped (an instance, or out in the world a zone). In the
-- header: Log (who won what in every session, LogWindow.lua), Council (the master looter or the raid leader
-- picks it), Add from bags and End session (the master looter), Sync (a council member).
local _, ns = ...
local L = ns.L
local Popover = ns.Popover
local Comm = ns.LootComm
local Session = ns.LootSession
local Loot = ns.LootCouncilLoot
local Answer = ns.LootAnswer

local Board = {}
ns.LootBoard = Board

local LEFT, RIGHT, GAP = 320, 600, 18 -- the panes' widths, and the gap between them
local ITEM_ROW, ITEM_ICON = 44, 30
local VIEW = 9 * ITEM_ROW -- both panes' height
local FILTER = 30 -- the filter over the items
local HEAD = 66 -- the picked item and the column titles, over its raiders
local RAIDER_ROW, GEAR = 24, 18
local CONFIRM = 3 -- seconds End session waits for its second click
local SOON = 30 * 60 -- a trade time under this shows in red
local TICK = 30 -- seconds between updates of the trade times while the window is open
local COLUMNS = { name = 6, answer = 146, roll = 204, gear = 250, note = 414 }
local ORDER = { bis = 1, upgrade = 2, need = 3, os = 4, pass = 5 } -- no answer: last
local LOOKS = { -- an answer's word and colour
	bis = { L.LC_BIS, 0.78, 0.47, 1, 1 },
	upgrade = { L.LC_UPGRADE, 0.4, 0.86, 0.4, 1 },
	need = { L.LC_NEED, 0.4, 0.86, 0.4, 1 }, -- from versions 0.1.20 and older
	os = { L.LC_OS, 1, 0.78, 0.3, 1 },
	pass = { L.LC_PASS, 1, 1, 1, Popover.DIM },
}
Board.LOOKS = LOOKS
local COLORS = Popover.COLORS

local popover, raiders, fonts, head, empty, filterButton
local itemRows, raiderRows = {}, {}
local buttons = {}
local picked -- the picked item's index
local OTHER = "" -- the filter's value for items without a place (added from bags)
local filter -- the place whose items show (OTHER: those without one); nil: every item
local due, ticking = false, false
local confirming -- End session's question, while it waits for the second click

local function Duration(seconds)
	if seconds >= 3600 then
		return L.LC_HOURS:format(math.floor(seconds / 3600), math.floor(seconds % 3600 / 60))
	end
	return L.LC_MINUTES:format(math.max(1, math.floor(seconds / 60)))
end

-- How many want `item`, by answer: "2 BiS  ·  1 Upgrade  ·  1 OS" (those with none left out).
local COUNTS = {
	{ "bis", "LC_BIS_COUNT" },
	{ "upgrade", "LC_UPGRADE_COUNT" },
	{ "need", "LC_NEED_COUNT" },
	{ "os", "LC_OS_COUNT" },
}
local function Wants(item, parts)
	local counts = {}
	for _, answer in pairs(item.answers) do
		counts[answer.answer] = (counts[answer.answer] or 0) + 1
	end
	for _, count in ipairs(COUNTS) do
		parts[#parts + 1] = counts[count[1]] and L[count[2]]:format(counts[count[1]]) or nil
	end
end

local function Winner(item)
	local name = ns.ClassColored(item.awardName or "?", item.awardClass)
	return item.traded and name .. " " .. L.LC_TRADED or name
end

-- The raiders of `item`: those who answered, then the group's members who haven't (the test session's
-- made-up raiders); Need first by roll, then Pass, then no answer.
local function Raiders(session, item)
	local list = {}
	for guid, answer in pairs(item.answers) do
		list[#list + 1] = { guid = guid, name = answer.name, class = answer.class, answer = answer }
	end
	for _, member in ipairs(session.test and session.roster or Comm.Members()) do
		if not item.answers[member.guid] then
			list[#list + 1] = { guid = member.guid, name = member.name, class = member.class }
		end
	end
	table.sort(list, function(a, b)
		local first, second = ORDER[a.answer and a.answer.answer] or 6, ORDER[b.answer and b.answer.answer] or 6
		if first ~= second then
			return first < second
		end
		first, second = a.answer and a.answer.roll or -1, b.answer and b.answer.roll or -1
		if first ~= second then
			return first > second
		end
		return (a.name or "") < (b.name or "")
	end)
	return list
end

local function Refresh()
	if not due and Board.IsShown() then
		due = true
		C_Timer.After(0.1, function()
			due = false
			if Board.IsShown() then
				Board.Build()
			end
		end)
	end
end

------------------------------------------------------------------------------
-- Menus

local function Menu(owner, generator)
	if MenuUtil and MenuUtil.CreateContextMenu then
		MenuUtil.CreateContextMenu(owner, generator)
	end
end

-- An item's right-click (the master looter): out of the session, or back in.
local function ItemMenu(row)
	local session, index = Session.Current(), row.index
	local item = session and index and session.items[index]
	if not (item and Session.IsMine()) then
		return
	end
	Menu(row, function(_, root)
		root:CreateTitle(Answer.ItemText(item.link, item.quality))
		if item.removed then
			root:CreateButton(L.LC_PUT_BACK, function()
				Session.Remove(index, false)
			end)
		else
			root:CreateButton(L.LC_REMOVE, function()
				Session.Remove(index, true)
			end)
		end
	end)
end

-- The picked item while `row`'s raider can be given it, or have it taken back: not once it's traded.
local function Awardable(row)
	local session = Session.Current()
	local item = session and picked and session.items[picked]
	if item and row.guid and Session.IsCouncil() and not (item.removed or item.traded) then
		return item
	end
	return nil
end

-- A click on a raider (the council, the master looter): the item to them, or no longer.
local function RaiderMenu(row)
	local item, index, guid = Awardable(row), picked, row.guid
	if not item then
		return
	end
	local label = row.label
	Menu(row, function(_, root)
		root:CreateTitle(label)
		if item.award == guid then
			root:CreateButton(L.LC_CLEAR_AWARD, function()
				Session.Award(index, nil)
			end)
		else
			root:CreateButton(L.LC_AWARD, function()
				Session.Award(index, guid)
			end)
		end
	end)
end

--- The council: the group's members, ticked on it, in a menu at `owner` (the master looter or the raid
--- leader; anyone else is told so).
function Board.CouncilMenu(owner)
	if not Session.CanManage() then
		ns.Print(L.LC_COUNCIL_NOT_LEADER)
		return
	end
	Menu(owner, function(_, root)
		root:CreateTitle(L.LC_COUNCIL_TITLE)
		local members = Comm.Members()
		table.sort(members, function(a, b)
			return a.name < b.name
		end)
		for _, member in ipairs(members) do
			root:CreateCheckbox(ns.ClassColored(member.name, member.class), function()
				return Session.Council()[member.guid] ~= nil
			end, function()
				Session.SetCouncil(member, Session.Council()[member.guid] == nil)
			end, member.guid)
		end
		if root.SetScrollMode then
			root:SetScrollMode(400) -- a raid of 40 scrolls
		end
	end)
end

------------------------------------------------------------------------------
-- The filter: where items dropped

-- The places of the session's items in the order they first dropped, how many items each has (`counts`,
-- OTHER for those without a place) and how many in all. `mine`: the removed ones count too.
local function Places(session, mine)
	local places, counts, all = {}, {}, 0
	for _, item in ipairs(session and session.items or {}) do
		if mine or not item.removed then
			local place = item.place or OTHER
			if not counts[place] then
				counts[place] = 0
				if place ~= OTHER then
					places[#places + 1] = place
				end
			end
			counts[place] = counts[place] + 1
			all = all + 1
		end
	end
	return places, counts, all
end

local function PlaceText(place)
	if place == nil then
		return L.LC_ALL_PLACES
	end
	return place == OTHER and L.LC_OTHER_PLACE or place
end

local function FilterMenu(owner)
	local places, counts, all = Places(Session.Current(), Session.IsMine())
	if counts[OTHER] then
		places[#places + 1] = OTHER
	end
	local function IsSelected(value)
		return (value or nil) == filter
	end
	local function Select(value)
		filter = value or nil
		picked = nil
		popover.offset = 0
		Board.Build()
	end
	Menu(owner, function(_, root)
		root:CreateRadio(L.LC_COUNT_OF:format(L.LC_ALL_PLACES, all), IsSelected, Select, false)
		for _, place in ipairs(places) do
			root:CreateRadio(L.LC_COUNT_OF:format(PlaceText(place), counts[place]), IsSelected, Select, place)
		end
	end)
end

------------------------------------------------------------------------------
-- The items

local function Pick(index)
	picked = index
	raiders.offset = 0
	Board.Build()
end

local function NewItemRow()
	local row = CreateFrame("Button", nil, popover.list)
	row:SetSize(LEFT, ITEM_ROW - 2)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.band = Popover.Fill(row, COLORS.rowEven)
	row.picked = Popover.Fill(row, { 1, 1, 1, 0.1 }, "BORDER")
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ITEM_ICON, ITEM_ICON)
	row.icon:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.name = Popover.Text(row, fonts.body)
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", ITEM_ICON + 14, -7)
	row.name:SetPoint("RIGHT", row, "RIGHT", -56, 0)
	row.detail = Popover.Text(row, fonts.small)
	row.detail:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
	row.detail:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.detail:SetTextColor(1, 1, 1, Popover.DIM)
	row.time = Popover.Text(row, fonts.small, "RIGHT")
	row.time:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -8)
	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetHyperlink(self.link)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self, mouse)
		if mouse == "RightButton" then
			ItemMenu(self)
		else
			Pick(self.index)
		end
	end)
	itemRows[#itemRows + 1] = row
	return row
end

local function FillItemRow(row, index, item, times, y)
	row.index, row.link = index, item.link
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", popover.list, "TOPLEFT", 0, -y)
	row.icon:SetTexture(Answer.ItemIcon(item.link))
	row.name:SetText(Answer.ItemText(item.link, item.quality))
	local parts = {}
	if item.removed then
		parts[1] = L.LC_REMOVED
	else
		parts[#parts + 1] = item.from
		-- Once awarded, the winner in the room the counts took.
		if item.award then
			parts[#parts + 1] = Winner(item)
		else
			Wants(item, parts)
		end
	end
	row.detail:SetText(table.concat(parts, "  ·  "))
	local left = not (item.removed or item.traded) and times[Session.ItemID(item.link) or 0] or nil
	row.time:SetText(left and Duration(left) or "")
	if left and left < SOON then
		row.time:SetTextColor(1, 0.35, 0.35)
	else
		row.time:SetTextColor(1, 1, 1, Popover.DIM)
	end
	local r, g, b = Popover.Accent()
	row.picked:SetColorTexture(r, g, b, 0.18)
	row.picked:SetShown(index == picked)
	row:SetAlpha((item.removed or item.traded) and 0.5 or 1)
	row:Show()
end

------------------------------------------------------------------------------
-- The picked item's raiders

local function NewRaiderRow()
	local row = CreateFrame("Button", nil, raiders.list)
	row:SetSize(RIGHT, RAIDER_ROW - 2)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.band = Popover.Fill(row, COLORS.rowEven)
	row.awarded = Popover.Fill(row, { 1, 1, 1, 0.1 }, "BORDER")
	local function Column(key, width, justify)
		local text = Popover.Text(row, fonts.body, justify)
		text:SetPoint("LEFT", row, "LEFT", COLUMNS[key], 0)
		text:SetWidth(width)
		return text
	end
	row.name = Column("name", COLUMNS.answer - COLUMNS.name - 6)
	row.answer = Column("answer", COLUMNS.roll - COLUMNS.answer - 4)
	row.roll = Column("roll", 30, "RIGHT")
	row.note = Column("note", RIGHT - COLUMNS.note - 6)
	row.note:SetTextColor(1, 1, 1, 0.85)
	row.gear = {}
	for number = 1, 2 do
		local gear = Answer.GearIcon(row, fonts.small, GEAR)
		gear:SetPoint("LEFT", row, "LEFT", COLUMNS.gear + (number - 1) * 82, 0)
		if gear.SetPropagateMouseClicks then
			gear:SetPropagateMouseClicks(true) -- a click on it is the row's
		end
		row.gear[number] = gear
	end
	-- The note in full, and what a click does.
	row:SetScript("OnEnter", function(self)
		local item = Awardable(self)
		if not (item or self.fullNote) then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.label)
		if self.fullNote then
			GameTooltip:AddLine(self.fullNote, 1, 1, 1, true)
		end
		if item then
			local hint = item.award == self.guid and L.LC_CLICK_CLEAR or L.LC_CLICK_AWARD
			GameTooltip:AddLine(hint, LOOKS.upgrade[2], LOOKS.upgrade[3], LOOKS.upgrade[4])
		end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", RaiderMenu)
	raiderRows[#raiderRows + 1] = row
	return row
end

local function FillRaiderRow(row, entry, item, level, number)
	local answer = entry.answer
	row.guid = entry.guid
	row.label = ns.ClassColored(entry.name or "?", entry.class)
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", raiders.list, "TOPLEFT", 0, -(number - 1) * RAIDER_ROW)
	row.band:SetColorTexture(unpack(number % 2 == 0 and COLORS.rowEven or COLORS.rowOdd))
	row.name:SetText(row.label)
	local look = answer and LOOKS[answer.answer] or { L.LC_NO_ANSWER, 1, 1, 1, Popover.MUTED }
	row.answer:SetText(look[1])
	row.answer:SetTextColor(look[2], look[3], look[4], look[5])
	local rolled = answer and Session.ROLLED[answer.answer] and answer.roll
	row.roll:SetText(rolled and tostring(rolled) or "")
	local gear = answer and answer.gear or {}
	for slot, icon in ipairs(row.gear) do
		local worn = gear[slot]
		icon.link = worn
		icon:SetShown(worn ~= nil)
		icon.text:SetShown(worn ~= nil)
		if worn then
			icon.icon:SetTexture(Answer.ItemIcon(worn))
			local wornLevel = Session.ItemLevel(worn)
			icon.text:SetText((wornLevel and tostring(wornLevel) or "") .. " " .. Answer.Difference(level, wornLevel))
		end
	end
	row.fullNote = answer and answer.note or nil
	row.note:SetText(row.fullNote or "")
	local r, g, b = Popover.Accent()
	row.awarded:SetColorTexture(r, g, b, 0.2)
	row.awarded:SetShown(item.award ~= nil and item.award == entry.guid)
	row:Show()
end

local function FillHead(item)
	head:SetShown(item ~= nil)
	if not item then
		return
	end
	head.item.link = item.link
	head.item.icon:SetTexture(Answer.ItemIcon(item.link))
	head.name:SetText(Answer.ItemText(item.link, item.quality))
	head.detail:SetText(Answer.Detail(item, true))
	if item.asked then
		head.award:SetText(L.LC_ASKING:format(Session.Current().mlName or "?"))
	elseif item.award then
		head.award:SetText(L.LC_AWARDED:format(Winner(item)))
	else
		head.award:SetText(item.removed and L.LC_REMOVED or "")
	end
end

------------------------------------------------------------------------------
-- The window

-- The header's buttons for your part, right to left before the X.
local function Buttons(session)
	local test = session ~= nil and session.test
	buttons.council:SetShown(Session.CanManage())
	buttons.add:SetShown(not test and (Session.IsMasterLooter() or (session ~= nil and Session.IsMine())))
	buttons.finish:SetShown(session ~= nil and Session.IsMine())
	buttons.sync:SetShown(session ~= nil and not test and Session.IsCouncil() and not Session.IsMine())
	local anchor = popover.close
	for _, key in ipairs({ "sync", "finish", "add", "council", "log" }) do
		local button = buttons[key]
		if button:IsShown() then
			button:ClearAllPoints()
			button:SetPoint("RIGHT", anchor, "LEFT", -6, 0)
			anchor = button
		end
	end
end

function Board.Build()
	local session = Session.Current()
	local mine = Session.IsMine()
	-- The filter: a place no item has any more (another session) shows every item again.
	local _, counts, all = Places(session, mine)
	if filter ~= nil and not counts[filter] then
		filter = nil
	end
	filterButton:SetShown(session ~= nil)
	filterButton.text:SetText(L.LC_COUNT_OF:format(PlaceText(filter), filter == nil and all or counts[filter]))
	local list = {}
	for index, item in ipairs(session and session.items or {}) do
		if (mine or not item.removed) and (filter == nil or (item.place or OTHER) == filter) then
			list[#list + 1] = index
		end
	end
	-- The picked item stays while it's listed; else the first without a winner.
	local listed = false
	for _, index in ipairs(list) do
		listed = listed or index == picked
	end
	if not listed then
		picked = nil
		for _, index in ipairs(list) do
			if not (session.items[index].award or session.items[index].removed) then
				picked = index
				break
			end
		end
		picked = picked or list[1]
	end
	local times = #list > 0 and Loot.TradeTimes() or {}
	for number, index in ipairs(list) do
		FillItemRow(itemRows[number] or NewItemRow(), index, session.items[index], times, (number - 1) * ITEM_ROW)
	end
	for number = #list + 1, #itemRows do
		itemRows[number]:Hide()
		itemRows[number].index = nil
	end
	empty:SetText(session == nil and L.LC_NO_SESSION or #list == 0 and L.LC_NO_ITEMS or "")
	popover:Fit(LEFT, math.max(#list, 1) * ITEM_ROW, VIEW - FILTER)

	local item = session and picked and session.items[picked]
	FillHead(item)
	local entries = item and Raiders(session, item) or {}
	local level = item and Session.ItemLevel(item.link)
	for number, entry in ipairs(entries) do
		FillRaiderRow(raiderRows[number] or NewRaiderRow(), entry, item, level, number)
	end
	for number = #entries + 1, #raiderRows do
		raiderRows[number]:Hide()
		raiderRows[number].guid = nil
	end
	raiders:Fit(RIGHT, math.max(#entries, 1) * RAIDER_ROW, VIEW - HEAD)

	popover.subtitle:SetText(session and (session.test and L.LC_TEST or session.mlName) or "")
	popover.title:SetTextColor(Popover.Accent())
	Buttons(session)
end

-- End session asks "Sure?" first; a second click within a few seconds ends it.
local function EndClick(button)
	if confirming then
		confirming = nil
		button.text:SetText(L.LC_END)
		Session.End()
		return
	end
	local asked = {}
	confirming = asked
	button.text:SetText(L.LC_END_SURE)
	C_Timer.After(CONFIRM, function()
		if confirming == asked then
			confirming = nil
			button.text:SetText(L.LC_END)
		end
	end)
end

local function NewButton(text, width, tooltip, onClick)
	local button = Popover.Button(popover.header, text, width, 20, fonts.small)
	button.tooltip = tooltip
	button:SetScript("OnClick", onClick)
	return button
end

local function Create()
	fonts = Popover.NewFonts("TimmyUILootBoard")
	popover = Popover.New({
		name = "TimmyUILootBoard",
		title = L.LC_BOARD_TITLE,
		fonts = fonts,
		wheelStep = function()
			return ITEM_ROW
		end,
	})
	local frame = popover.frame
	local pane = Popover.BAR + 6 -- a pane's scroll bar and its gap
	frame:SetSize(2 * Popover.PAD + LEFT + GAP + RIGHT + 2 * pane, Popover.HEADER + 8 + VIEW + Popover.PAD)
	local x, top = Popover.PAD + LEFT + pane + GAP, Popover.HEADER + 8
	local divider = frame:CreateTexture(nil, "BORDER")
	divider:SetColorTexture(unpack(COLORS.border))
	divider:SetWidth(1)
	divider:SetPoint("TOPLEFT", frame, "TOPLEFT", x - GAP / 2, -top)
	divider:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", x - GAP / 2, Popover.PAD)

	empty = Popover.Text(popover.list, fonts.body)
	empty:SetPoint("TOPLEFT", popover.list, "TOPLEFT", 4, -ITEM_ROW / 3)
	empty:SetTextColor(1, 1, 1, Popover.DIM)

	-- The filter over the items, a dropdown of the places they dropped at.
	filterButton = Popover.Button(frame, "", LEFT, 22, fonts.small)
	filterButton:SetPoint("TOPLEFT", frame, "TOPLEFT", Popover.PAD, -top)
	filterButton.text:ClearAllPoints()
	filterButton.text:SetPoint("LEFT", filterButton, "LEFT", 8, 0)
	filterButton.text:SetPoint("RIGHT", filterButton, "RIGHT", -24, 0)
	filterButton.text:SetJustifyH("LEFT")
	filterButton.arrow = ns.Widgets.Chevron(filterButton, "down", 0.7)
	filterButton.arrow:SetPoint("RIGHT", filterButton, "RIGHT", -9, 0)
	filterButton.tooltip = L.LC_FILTER_TIP
	filterButton:SetScript("OnClick", FilterMenu)
	popover.scroll:ClearAllPoints()
	popover.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", Popover.PAD, -(top + FILTER))

	-- The picked item, and the column titles under it.
	head = CreateFrame("Frame", nil, frame)
	head:SetSize(RIGHT, HEAD)
	head:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -top)
	head.item = Answer.GearIcon(head, fonts.small, 36)
	head.item:SetPoint("TOPLEFT", head, "TOPLEFT", 0, 0)
	head.name = Popover.Text(head, fonts.title)
	head.name:SetPoint("TOPLEFT", head, "TOPLEFT", 46, -2)
	head.name:SetPoint("RIGHT", head, "RIGHT", -190, 0)
	head.detail = Popover.Text(head, fonts.small)
	head.detail:SetPoint("TOPLEFT", head.name, "BOTTOMLEFT", 0, -5)
	head.detail:SetPoint("RIGHT", head, "RIGHT", -190, 0)
	head.detail:SetTextColor(1, 1, 1, Popover.DIM)
	head.award = Popover.Text(head, fonts.body, "RIGHT")
	head.award:SetPoint("TOPRIGHT", head, "TOPRIGHT", -4, -4)
	head.award:SetWidth(184)
	for key, text in pairs({
		name = L.LC_COL_NAME,
		answer = L.LC_COL_ANSWER,
		roll = L.LC_COL_ROLL,
		gear = L.LC_COL_GEAR,
		note = L.LC_COL_NOTE,
	}) do
		local title = Popover.Text(head, fonts.small, key == "roll" and "RIGHT" or "LEFT")
		title:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", COLUMNS[key], 6)
		if key == "roll" then
			title:SetWidth(30)
		end
		title:SetTextColor(1, 1, 1, Popover.MUTED)
		title:SetText(text)
	end

	raiders = Popover.Scroll(frame, fonts, function()
		return 2 * RAIDER_ROW
	end)
	raiders.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -(top + HEAD))

	buttons.council = NewButton(L.LC_COUNCIL, 72, L.LC_COUNCIL_TIP, Board.CouncilMenu)
	buttons.add = NewButton(L.LC_ADD_BAGS, 104, L.LC_ADD_BAGS_TIP, function()
		local added = Loot.AddFromBags()
		ns.Print(added == 1 and L.LC_ADDED_ONE or added > 1 and L.LC_ADDED:format(added) or L.LC_ADDED_NONE)
	end)
	buttons.finish = NewButton(L.LC_END, 88, L.LC_END_TIP, EndClick)
	buttons.sync = NewButton(L.LC_SYNC, 56, L.LC_SYNC_TIP, function()
		if Session.Sync() then
			ns.Print(L.LC_SYNCING)
		end
	end)

	buttons.log = NewButton(L.LC_LOG, 44, L.LC_LOG_TIP, function()
		if ns.LootLogWindow then
			ns.LootLogWindow.Toggle()
		else
			ns.Print(L.RESTART_NEEDED) -- an update installed while the game ran
		end
	end)

	popover:Window()
	frame:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
end

-- While open, the trade times count down.
local function Tick()
	ticking = false
	if Board.IsShown() then
		Board.Build()
		ticking = true
		C_Timer.After(TICK, Tick)
	end
end

function Board.Show()
	if not popover then
		Create()
	end
	Board.Build()
	popover.frame:Show()
	popover.frame:Raise()
	if not ticking then
		ticking = true
		C_Timer.After(TICK, Tick)
	end
end

function Board.IsShown()
	return popover ~= nil and popover.frame:IsShown()
end

function Board.Hide()
	if popover then
		popover.frame:Hide()
	end
end

--- /grey council: the council's window (shut if open); a raider off the council gets their own list.
function Board.Open()
	if Board.IsShown() then
		Board.Hide()
	elseif Session.Current() and not Session.IsCouncil() then
		ns.Print(L.LC_NOT_COUNCIL)
		Answer.Show()
	else
		Board.Show()
	end
end

--- /grey council test: a session of made-up raiders, only on your screen.
function Board.Test()
	if Session.Test() then
		ns.Print(L.LC_TEST_STARTED)
		Board.Show()
	else
		ns.Print(L.LC_TEST_BUSY)
	end
end

function Board.Init()
	ns.On("LOOT_COUNCIL_CHANGED", Refresh)
	ns.RegisterEvent("GROUP_ROSTER_UPDATE", Refresh)
	ns.RegisterEvent("PARTY_LOOT_METHOD_CHANGED", Refresh)
	ns.RegisterEvent("BAG_UPDATE_DELAYED", Refresh)
	ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", Refresh)
	ns.On("SETTING_CHANGED", function(key)
		if key == "font" and fonts then
			Popover.ApplyFonts(fonts)
		end
	end)
end

--- For tests: { shown, title, subtitle, empty, picked, filter = { text, button } (nil: hidden), items = { {
--- index, name, detail, time, picked, faded, frame } }, head = { name, detail, award } (nil: hidden), raiders =
--- { { guid, name, answer, roll, gear = { { text, link } }, note, awarded, frame } }, buttons = { council, add,
--- finish, sync, log = the button while shown } }.
function Board.Shown()
	local out = { shown = Board.IsShown(), items = {}, raiders = {}, buttons = {} }
	if not popover then
		return out
	end
	out.subtitle, out.empty, out.picked, out.frame = popover.subtitle:GetText(), empty:GetText(), picked, popover.frame
	out.filter = filterButton:IsShown() and { text = filterButton.text:GetText(), button = filterButton } or nil
	out.title = popover.title:GetText()
	for _, row in ipairs(itemRows) do
		if row:IsShown() then
			out.items[#out.items + 1] = {
				index = row.index,
				name = row.name:GetText(),
				detail = row.detail:GetText(),
				time = row.time:GetText(),
				picked = row.picked:IsShown(),
				faded = row:GetAlpha() < 1,
				frame = row,
			}
		end
	end
	if head:IsShown() then
		out.head = { name = head.name:GetText(), detail = head.detail:GetText(), award = head.award:GetText() }
	end
	for _, row in ipairs(raiderRows) do
		if row:IsShown() then
			local gear = {}
			for _, each in ipairs(row.gear) do
				if each:IsShown() then
					gear[#gear + 1] = { text = each.text:GetText(), link = each.link }
				end
			end
			out.raiders[#out.raiders + 1] = {
				guid = row.guid,
				name = row.name:GetText(),
				answer = row.answer:GetText(),
				roll = row.roll:GetText(),
				gear = gear,
				note = row.note:GetText(),
				awarded = row.awarded:IsShown(),
				frame = row,
			}
		end
	end
	for key, button in pairs(buttons) do
		out.buttons[key] = button:IsShown() and button or nil
	end
	return out
end
