-- Loot council, a raider's window: items, the newest first, each with Need, OS (off-spec) and Pass, a note
-- and what you
-- wear where it goes (its item level against the drop's). Your picks and notes go to the raid when you
-- click Submit, which closes the window; its X or Escape closes it without sending them. It opens by itself
-- with what dropped since you last closed it (after the fight during one), with "Loot council popups" on.
-- /tui loot opens it with every item: one you skipped, or an answer to change until the item is awarded
-- (then its winner shows instead). In the popover look; drag it by any empty part.
local _, ns = ...
local L = ns.L
local Popover = ns.Popover
local Widgets = ns.Widgets
local Session = ns.LootSession

local Answer = {}
ns.LootAnswer = Answer

local WIDTH = 600
local ROW = 54
local FOOTER = 38 -- under the list: Submit
local ANSWER_TEXT = { need = "LC_NEED", os = "LC_OS", pass = "LC_PASS" }
local ICON = 36
local GEAR = 20
local MAX_VIEW = 7 * ROW
local QUALITY = { [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }
local GREEN, RED = { 0.4, 0.86, 0.4 }, { 1, 0.35, 0.35 }
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

local popover, fonts, empty, submit
local rows = {}
local pending = false -- to open once the fight is over
local everything = false -- every item (/tui loot), not only those new since the window last closed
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

-- Submit, once a row shown has a pick.
local function UpdateSubmit()
	local any = false
	for _, row in ipairs(rows) do
		if row.index and row:IsShown() and row.need:IsShown() and Shows(row.index) then
			any = true
		end
	end
	submit:SetUsable(any)
end

local function Pick(row, answer)
	if row.index then
		Draft(row.index).answer = answer
		row.need:SetActive(answer == "need")
		row.os:SetActive(answer == "os")
		row.pass:SetActive(answer == "pass")
		UpdateSubmit()
	end
end

-- Sends every pick shown that differs from what you sent (with its note), and closes the window.
local function SubmitAll()
	local session = Session.Current()
	KeepTyped()
	for _, row in ipairs(rows) do
		local index = row:IsShown() and row.index
		local item = index and session and session.items[index]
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
	popover.frame:Hide()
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
	-- Need, OS and Pass side by side over the note, as wide as it.
	for number, answer in ipairs({ "pass", "os", "need" }) do
		local button = Popover.Button(row, L[ANSWER_TEXT[answer]], 50, 22, fonts.small)
		button:SetPoint("TOPRIGHT", row, "TOPRIGHT", -4 - (number - 1) * 54, -3)
		button:SetScript("OnClick", function()
			Pick(row, answer)
		end)
		row[answer] = button
	end
	row.os.tooltip = L.LC_OS_TIP
	row.note = Widgets.EditBox(row, 158, 20, L.LC_NOTE)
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
	row.need:SetShown(open)
	row.os:SetShown(open)
	row.pass:SetShown(open)
	row.note:SetShown(open)
	row.winner:SetShown(not open)
	local answer, note = Shows(index)
	row.need:SetActive(answer == "need")
	row.os:SetActive(answer == "os")
	row.pass:SetActive(answer == "pass")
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

local function Build()
	local session = Session.Current()
	KeepTyped()
	if (session and session.id) ~= drafted then
		drafts, drafted = {}, session and session.id
	end
	local y, used = 0, 0
	if session then
		popover.subtitle:SetText(session.test and L.LC_TEST or session.mlName or "")
		-- Every item, or those that dropped since the window last closed.
		local from = everything and 1 or (session.seen or 0) + 1
		for index = #session.items, from, -1 do
			local item = session.items[index]
			if not item.removed then
				used = used + 1
				FillRow(rows[used] or NewRow(), index, item, y)
				y = y + ROW
			end
		end
	else
		popover.subtitle:SetText("")
	end
	for index = used + 1, #rows do
		if rows[index].note:HasFocus() then
			rows[index].note:ClearFocus()
		end
		rows[index]:Hide()
		rows[index].index = nil
	end
	empty:SetText(used > 0 and "" or session and not everything and L.LC_NO_NEW or L.LC_NO_ITEMS)
	popover:Size(WIDTH, math.max(y, ROW), MAX_VIEW)
	popover.frame:SetHeight(popover.frame:GetHeight() + FOOTER)
	UpdateSubmit()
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
	submit = Popover.Button(popover.frame, L.LC_SUBMIT, 110, 26, fonts.body)
	submit:SetPoint("BOTTOMRIGHT", popover.frame, "BOTTOMRIGHT", -Popover.PAD, 12)
	submit:SetScript("OnClick", function(self)
		if self:IsEnabled() then
			SubmitAll()
		end
	end)
	-- Closed (Submit, X or Escape): what it showed isn't new any more; picks not sent are let go.
	popover.frame:HookScript("OnHide", function()
		Session.MarkSeen()
		drafts = {}
	end)
	popover:Window()
	popover.frame:SetPoint("TOP", UIParent, "TOP", 0, -140)
end

--- Opens the window: with `all`, every item (/tui loot); else what dropped since it last closed. Open
--- already, it shows every item if asked to, and otherwise stays as it is.
function Answer.Show(all)
	if not popover then
		Create()
	end
	if not popover.frame:IsShown() then
		everything = all == true
		popover.offset = 0
	elseif all then
		everything = true
	end
	Build()
	popover.frame:Show()
	popover.frame:Raise()
end

function Answer.IsShown()
	return popover ~= nil and popover.frame:IsShown()
end

--- /tui loot: every item, or the window shut if open.
function Answer.Toggle()
	if Answer.IsShown() then
		popover.frame:Hide()
	else
		Answer.Show(true)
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

--- For tests: { shown, everything, subtitle, empty, submit (the button), rows = { { index, name, detail, gear =
--- { text, link }, need, os, pass (picked), open, note (the box), winner (shown: its text), frame } } }.
function Answer.Shown()
	local out = { shown = Answer.IsShown(), rows = {}, everything = everything }
	if not popover then
		return out
	end
	out.subtitle, out.empty, out.frame, out.submit = popover.subtitle:GetText(), empty:GetText(), popover.frame, submit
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
				need = row.need:IsShown() and row.need.active == true,
				os = row.os:IsShown() and row.os.active == true,
				pass = row.pass:IsShown() and row.pass.active == true,
				open = row.need:IsShown(),
				note = row.note,
				winner = row.winner:IsShown() and row.winner:GetText() or nil,
				frame = row,
			}
		end
	end
	return out
end
