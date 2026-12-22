-- Loot council, a raider's window: one drop a page (the items one corpse dropped), each item with BiS,
-- Upgrade, OS (off-spec) and Pass, a note and what you wear where it goes (its item level against the drop's). Back and
-- Next go through the session's drops: your answers to earlier ones, to change until an item is awarded (then
-- its winner shows instead). Submit sends your picks and notes, every page's, then shows the next drop you
-- haven't seen, or closes the window; its X or Escape closes it without sending them. It opens by itself at
-- the first drop you haven't seen (after the fight during one), with "Loot council popups" on; /grey loot
-- opens it too. In the popover look; drag it by any empty part.
local _, ns = ...
local L = ns.L
local Popover = ns.Popover
local Widgets = ns.Widgets
local Session = ns.LootSession

local Answer = {}
ns.LootAnswer = Answer

local WIDTH = 640
local ROW = 54
local FOOTER = 38 -- under the list: the arrows, where you are, Submit
-- The answers' buttons, left to right, and their widths.
local CHOICES = { { "bis", 40 }, { "upgrade", 56 }, { "os", 40 }, { "pass", 40 } }
local CHOICE_GAP = 4
local ANSWER_TEXT = { bis = "LC_BIS", upgrade = "LC_UPGRADE", os = "LC_OS", pass = "LC_PASS" }
local ANSWER_TIP = { bis = "LC_BIS_TIP", upgrade = "LC_UPGRADE_TIP", os = "LC_OS_TIP" }
local ICON = 36
local GEAR = 20
local MAX_VIEW = 7 * ROW
local QUALITY = { [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }
local GREEN, RED = { 0.4, 0.86, 0.4 }, { 1, 0.35, 0.35 }
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

local popover, fonts, empty, submit, back, forward, where
local rows = {}
local pending = false -- to open once the fight is over
local page -- the drop shown: one of its items' index (nil: the window picks one as it opens)
local shownUpTo = 0 -- the last item the window has shown since it opened
-- Picks and notes not sent yet: [item index] = { answer, note }, for the session `drafted` (its id).
local drafts, drafted = {}, nil

--- An item's text: its link, or (without a name in it) its name in its quality's colour.
function Answer.ItemText(link, quality)
	if type(link) == "string" and link:find("|h%[") then
		return link
	end
	local id = Session.ItemID(link)
	local name = id and ns.ItemName(id) or (id and "Item " .. id) or "?"
	return "|cff" .. (QUALITY[quality] or "ffffff") .. "[" .. name .. "]|r"
end

--- An item's icon (a question mark while the game doesn't know it).
function Answer.ItemIcon(link)
	local id = Session.ItemID(link)
	return id and ns.ItemIcon(id) or QUESTION
end
local ItemIcon = Answer.ItemIcon

--- An item's line under its name: where it is worn, its item level, the boss it's from (`place`: and where
--- it dropped).
function Answer.Detail(item, place)
	local id = Session.ItemID(item.link)
	local equip = id and C_Item.GetItemInfoInstant and select(4, C_Item.GetItemInfoInstant(id))
	local level = Session.ItemLevel(item.link)
	local parts = {}
	parts[#parts + 1] = equip and equip ~= "" and _G[equip] or nil
	parts[#parts + 1] = level and tostring(level) or nil
	parts[#parts + 1] = item.from
	parts[#parts + 1] = place and item.place or nil
	return table.concat(parts, "  ·  ")
end

--- "+7" in green, "-3" in red, "" without both levels.
function Answer.Difference(drop, worn)
	if not (drop and worn) then
		return ""
	end
	local difference = drop - worn
	local color = difference > 0 and GREEN or difference < 0 and RED or { 1, 1, 1 }
	return ("|cff%02x%02x%02x%s%d|r"):format(
		color[1] * 255,
		color[2] * 255,
		color[3] * 255,
		difference > 0 and "+" or "",
		difference
	)
end

local function ShowLink(frame)
	if frame.link then
		GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink(frame.link)
		GameTooltip:Show()
	end
end

-- A small icon that shows its item's tooltip: { frame, icon, text }.
function Answer.GearIcon(parent, font, size)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(size, size)
	frame:EnableMouse(true)
	frame:SetScript("OnEnter", ShowLink)
	frame:SetScript("OnLeave", GameTooltip_Hide)
	frame.icon = frame:CreateTexture(nil, "ARTWORK")
	frame.icon:SetAllPoints()
	frame.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	frame.text = Popover.Text(parent, font)
	frame.text:SetPoint("LEFT", frame, "RIGHT", 4, 0)
	return frame
end

------------------------------------------------------------------------------
-- Drops: the pages

-- The session's drops, oldest first: { items = { item index, ... } }. A drop is the items one corpse dropped
-- (from a master looter's TimmyUI that doesn't say, the items in a row from one boss and place); removed
-- items are left out.
local function Drops(session)
	local drops, last = {}, nil
	for index, item in ipairs(session and session.items or {}) do
		if not item.removed then
			local key = item.drop and ("#" .. item.drop) or ((item.from or "") .. "|" .. (item.place or ""))
			if key ~= last then
				drops[#drops + 1] = { items = {} }
				last = key
			end
			local items = drops[#drops].items
			items[#items + 1] = index
		end
	end
	return drops
end

-- The number of the drop holding item `index`; else (taken out) the first one after it, else the last one.
local function DropAt(drops, index)
	for number, drop in ipairs(drops) do
		for _, each in ipairs(drop.items) do
			if each >= index then
				return number
			end
		end
	end
	return #drops
end

-- The number of the first drop with items you haven't seen (not shown since the window opened, nor when it
-- last closed); nil: none.
local function FirstNew(session, drops)
	local seen = math.max(session.seen or 0, shownUpTo)
	for number, drop in ipairs(drops) do
		if drop.items[#drop.items] > seen then
			return number
		end
	end
	return nil
end

------------------------------------------------------------------------------
-- Drafts: your picks and notes until Submit

local function Draft(index)
	drafts[index] = drafts[index] or {}
	return drafts[index]
end

-- What row `row` shows: the pick and the note (a draft's, else what you sent).
local function Shows(index)
	local session = Session.Current()
	local mine = session and session.mine[index]
	local draft = drafts[index] or {}
	local note = draft.note
	if note == nil then
		note = mine and mine.note or ""
	end
	return draft.answer or (mine and mine.answer), note
end

-- Notes typed into the rows go to their items' drafts (before the rows are filled again, or sent); not once
-- the window is closed (its drafts are let go).
local function KeepTyped()
	if not popover.frame:IsShown() then
		return
	end
	for _, row in ipairs(rows) do
		if row.index and row:IsShown() and row.note:IsShown() and row.note:GetText() ~= row.shownNote then
			Draft(row.index).note = row.note:GetText()
			row.shownNote = row.note:GetText()
		end
	end
end

-- Submit, once there is a pick: on this page (one you sent too), or on another one not sent yet.
local function UpdateSubmit()
	local any = false
	for _, draft in pairs(drafts) do
		any = any or draft.answer ~= nil
	end
	for _, row in ipairs(rows) do
		if row.index and row:IsShown() and row.pass:IsShown() and Shows(row.index) then
			any = true
		end
	end
	submit:SetUsable(any)
end

local function Pick(row, answer)
	if row.index then
		Draft(row.index).answer = answer
		for _, choice in ipairs(CHOICES) do
			row[choice[1]]:SetActive(answer == choice[1])
		end
		UpdateSubmit()
	end
end

local Build

-- Shows drop number `number` of `drops`.
local function Turn(drops, number)
	if drops[number] then
		page = drops[number].items[1]
		popover.offset = 0
		Build()
	end
end

-- Sends every pick that differs from what you sent (with its note), on any page; then shows the next drop you
-- haven't seen, or closes the window.
local function SubmitAll()
	local session = Session.Current()
	KeepTyped()
	local indexes = {}
	for index in pairs(drafts) do
		indexes[#indexes + 1] = index
	end
	table.sort(indexes)
	for _, index in ipairs(indexes) do
		local item = session and session.items[index]
		if item and not (item.award or item.removed) then
			local answer, note = Shows(index)
			local mine = session.mine[index]
			if answer and not (mine and mine.answer == answer and (mine.note or "") == note) then
				Session.Answer(index, answer, note)
			end
			if answer then
				drafts[index] = nil
			end
		end
	end
	local drops = Drops(session)
	local new = session and FirstNew(session, drops)
	if new then
		Turn(drops, new)
	else
		popover.frame:Hide()
	end
end

------------------------------------------------------------------------------
-- The rows

local function NewRow()
	local row = CreateFrame("Frame", nil, popover.list)
	row:SetSize(WIDTH, ROW - 4)
	row.band = Popover.Fill(row, Popover.COLORS.rowEven)
	row.item = Answer.GearIcon(row, fonts.small, ICON)
	row.item:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.name = Popover.Text(row, fonts.body)
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", ICON + 14, -8)
	row.name:SetPoint("RIGHT", row, "LEFT", 290, 0)
	row.detail = Popover.Text(row, fonts.small)
	row.detail:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
	row.detail:SetPoint("RIGHT", row, "LEFT", 290, 0)
	row.detail:SetTextColor(1, 1, 1, Popover.DIM)
	row.gear = {}
	for index = 1, 2 do
		local gear = Answer.GearIcon(row, fonts.small, GEAR)
		gear:SetPoint("LEFT", row, "LEFT", 296 + (index - 1) * 62, 0)
		row.gear[index] = gear
	end
	-- BiS, Upgrade, OS and Pass side by side over the note, as wide as it.
	local right = -4
	for number = #CHOICES, 1, -1 do
		local answer, width = CHOICES[number][1], CHOICES[number][2]
		local button = Popover.Button(row, L[ANSWER_TEXT[answer]], width, 22, fonts.small)
		button:SetPoint("TOPRIGHT", row, "TOPRIGHT", right, -3)
		button:SetScript("OnClick", function()
			Pick(row, answer)
		end)
		button.tooltip = ANSWER_TIP[answer] and L[ANSWER_TIP[answer]]
		row[answer] = button
		right = right - width - CHOICE_GAP
	end
	row.note = Widgets.EditBox(row, -right - 4 - CHOICE_GAP, 20, L.LC_NOTE)
	row.note:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -4, 3)
	row.note:SetMaxLetters(Session.MAX_NOTE)
	-- Escape puts back the note shown before.
	row.note.OnCommit = function(box)
		if box.cancelled then
			box:SetText(row.shownNote or "")
		end
		box.cancelled = nil
		KeepTyped()
	end
	row.winner = Popover.Text(row, fonts.body, "RIGHT")
	row.winner:SetPoint("RIGHT", row, "RIGHT", -8, 0)
	rows[#rows + 1] = row
	return row
end

local function FillRow(row, index, item, y)
	-- A note being typed stays with its item (KeepTyped kept it): the row moving to another item lets go.
	local typing = row.index == index and row.note:HasFocus()
	if row.index ~= index and row.note:HasFocus() then
		row.note:ClearFocus()
	end
	row.index = index
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", popover.list, "TOPLEFT", 0, -y)
	row.item.link = item.link
	row.item.icon:SetTexture(ItemIcon(item.link))
	row.name:SetText(Answer.ItemText(item.link, item.quality))
	local level = Session.ItemLevel(item.link)
	row.detail:SetText(Answer.Detail(item))
	-- What you wear there now.
	local slots = Session.Slots(item.link)
	for number, gear in ipairs(row.gear) do
		local worn = slots[number] and GetInventoryItemLink("player", slots[number])
		gear.link = worn
		gear:SetShown(worn ~= nil)
		gear.text:SetShown(worn ~= nil)
		if worn then
			gear.icon:SetTexture(ItemIcon(worn))
			local wornLevel = Session.ItemLevel(worn)
			gear.text:SetText((wornLevel or "") .. " " .. Answer.Difference(level, wornLevel))
		end
	end
	local open = not item.award
	local answer, note = Shows(index)
	for _, choice in ipairs(CHOICES) do
		row[choice[1]]:SetShown(open)
		row[choice[1]]:SetActive(answer == choice[1])
	end
	row.note:SetShown(open)
	row.winner:SetShown(not open)
	if not typing then
		row.note:SetText(note)
		row.shownNote = note
	end
	if not open then
		local you = item.award == ns.LootComm.Me()
		row.winner:SetText(
			L.LC_AWARDED:format(you and L.LC_YOU or ns.ClassColored(item.awardName or "?", item.awardClass))
		)
	end
	row:Show()
end

-- An arrow in its state: dim when there's no page that way; Next in the accent colour while a later drop
-- has items you haven't seen.
local function PaintArrow(button, usable, new)
	button:SetUsable(usable)
	button:SetActive(new)
	local r, g, b = 1, 1, 1
	if new then
		r, g, b = Popover.Accent()
	end
	for _, stroke in ipairs(button.arrow.strokes) do
		stroke:SetColorTexture(r, g, b, usable and 0.9 or 0.25)
	end
end

function Build()
	local session = Session.Current()
	KeepTyped()
	if (session and session.id) ~= drafted then
		drafts, drafted, page = {}, session and session.id, nil
	end
	local drops = Drops(session)
	-- The drop shown: the one asked for (it stays while open), else the first you haven't seen, else the last.
	local number = page and DropAt(drops, page) or (session and FirstNew(session, drops)) or #drops
	local drop = drops[number]
	page = drop and drop.items[1] or nil
	popover.subtitle:SetText(session and (session.test and L.LC_TEST or session.mlName) or "")
	local y, used = 0, 0
	for _, index in ipairs(drop and drop.items or {}) do
		used = used + 1
		FillRow(rows[used] or NewRow(), index, session.items[index], y)
		y = y + ROW
		shownUpTo = math.max(shownUpTo, index)
	end
	for index = used + 1, #rows do
		if rows[index].note:HasFocus() then
			rows[index].note:ClearFocus()
		end
		rows[index]:Hide()
		rows[index].index = nil
	end
	empty:SetText(used > 0 and "" or L.LC_NO_ITEMS)
	-- Where you are: the drop's number, and its boss (or place).
	if drop then
		local first = session.items[drop.items[1]]
		local name = first.from or first.place or L.LC_OTHER_PLACE
		where:SetText(L.LC_PAGE:format(number, #drops) .. "  ·  " .. name)
	else
		where:SetText("")
	end
	local new = session and FirstNew(session, drops)
	PaintArrow(back, number > 1, false)
	PaintArrow(forward, number < #drops, new ~= nil and new > number)
	popover:Size(WIDTH, math.max(y, ROW), MAX_VIEW)
	popover.frame:SetHeight(popover.frame:GetHeight() + FOOTER)
	UpdateSubmit()
end

local function Arrow(direction, tooltip, step)
	local button = Popover.Button(popover.frame, "", 26, 24, fonts.body)
	button.arrow = Widgets.Chevron(button, direction, 0.9)
	button.arrow:SetPoint("CENTER")
	button.tooltip = tooltip
	button:SetScript("OnClick", function(self)
		if self:IsEnabled() then
			local drops = Drops(Session.Current())
			Turn(drops, DropAt(drops, page or 0) + step)
		end
	end)
	return button
end

local function Create()
	fonts = Popover.NewFonts("TimmyUILootCouncil")
	popover = Popover.New({
		name = "TimmyUILootCouncil",
		title = L.LC_TITLE,
		fonts = fonts,
		wheelStep = function()
			return ROW
		end,
	})
	empty = Popover.Text(popover.list, fonts.body)
	empty:SetPoint("TOPLEFT", popover.list, "TOPLEFT", 4, -ROW / 3)
	empty:SetTextColor(1, 1, 1, Popover.DIM)
	-- The footer: Back and Next, where you are, Submit.
	submit = Popover.Button(popover.frame, L.LC_SUBMIT, 110, 26, fonts.body)
	submit:SetPoint("BOTTOMRIGHT", popover.frame, "BOTTOMRIGHT", -Popover.PAD, 12)
	submit:SetScript("OnClick", function(self)
		if self:IsEnabled() then
			SubmitAll()
		end
	end)
	back = Arrow("left", L.LC_BACK_TIP, -1)
	back:SetPoint("BOTTOMLEFT", popover.frame, "BOTTOMLEFT", Popover.PAD, 13)
	forward = Arrow("right", L.LC_NEXT_TIP, 1)
	forward:SetPoint("LEFT", back, "RIGHT", 4, 0)
	where = Popover.Text(popover.frame, fonts.body)
	where:SetPoint("LEFT", forward, "RIGHT", 10, 0)
	where:SetPoint("RIGHT", submit, "LEFT", -10, 0)
	where:SetTextColor(1, 1, 1, Popover.DIM)
	-- Closed (Submit, X or Escape): what it showed isn't new any more; picks not sent are let go.
	popover.frame:HookScript("OnHide", function()
		Session.MarkSeen(shownUpTo)
		drafts, shownUpTo, page = {}, 0, nil
	end)
	popover:Window()
	popover.frame:SetPoint("TOP", UIParent, "TOP", 0, -140)
end

local function Open()
	if not popover then
		Create()
	end
	if not popover.frame:IsShown() then
		popover.offset = 0
	end
	Build()
	popover.frame:Show()
	popover.frame:Raise()
end

--- Opens the window at the first drop you haven't seen, else the newest one; open already, it stays where it
--- is.
function Answer.Show()
	if popover and not popover.frame:IsShown() then
		page = nil
	end
	Open()
end

--- Opens the window at the drop of item `index`.
function Answer.ShowItem(index)
	if popover and popover.frame:IsShown() and page then
		KeepTyped()
	end
	page = index
	if popover then
		popover.offset = 0
	end
	Open()
end

function Answer.IsShown()
	return popover ~= nil and popover.frame:IsShown()
end

--- /grey loot: the window, or shut if open.
function Answer.Toggle()
	if Answer.IsShown() then
		popover.frame:Hide()
	else
		Answer.Show()
	end
end

function Answer.Init()
	ns.On("LOOT_COUNCIL_CHANGED", function()
		if Answer.IsShown() then
			Build()
		end
	end)
	-- New items: the window, once out of a fight.
	ns.On("LOOT_COUNCIL_NEW", function()
		if not ns.db.lootCouncil then
			return
		end
		if InCombatLockdown() then
			pending = true
		else
			Answer.Show()
		end
	end)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
		if pending then
			pending = false
			Answer.Show()
		end
	end)
	ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", function()
		if Answer.IsShown() then
			Build()
		end
	end)
	ns.On("SETTING_CHANGED", function(key)
		if key == "font" and fonts then
			Popover.ApplyFonts(fonts)
		end
	end)
end

--- For tests: { shown, subtitle, empty, where (the drop's number and boss), back, forward, submit (the buttons),
--- rows = { { index, name, detail, gear = { text, link }, need, os, pass (picked), open, note (the box), winner
--- (shown: its text), frame } } }.
function Answer.Shown()
	local out = { shown = Answer.IsShown(), rows = {} }
	if not popover then
		return out
	end
	out.subtitle, out.empty, out.frame = popover.subtitle:GetText(), empty:GetText(), popover.frame
	out.where, out.back, out.forward, out.submit = where:GetText(), back, forward, submit
	for _, row in ipairs(rows) do
		if row:IsShown() then
			local gear = {}
			for _, each in ipairs(row.gear) do
				if each:IsShown() then
					gear[#gear + 1] = { text = each.text:GetText(), link = each.link }
				end
			end
			out.rows[#out.rows + 1] = {
				index = row.index,
				name = row.name:GetText(),
				detail = row.detail:GetText(),
				gear = gear,
				bis = row.bis:IsShown() and row.bis.active == true,
				upgrade = row.upgrade:IsShown() and row.upgrade.active == true,
				os = row.os:IsShown() and row.os.active == true,
				pass = row.pass:IsShown() and row.pass.active == true,
				open = row.pass:IsShown(),
				note = row.note,
				winner = row.winner:IsShown() and row.winner:GetText() or nil,
				frame = row,
			}
		end
	end
	return out
end
