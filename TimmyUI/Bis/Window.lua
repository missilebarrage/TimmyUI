-- BiS Tracker, the window (/timmy bis): your list, a row per slot with its item, where that comes from and a
-- tick once you have it; a slot's alternatives are under it. In a dungeon or a raid, what you can still get
-- there is lit in the accent colour, and the line over the list says how many. The button over the list picks
-- another of your class's lists.
--
-- A click on a slot opens its items beside the window: the list's own, yours and the guide's ranking, each
-- with a BiS and an Alt button; the box on top takes any item ID, or the item you Shift-click while the box
-- has the cursor.
local _, ns = ...
local L = ns.L
local Popover = ns.Popover
local Widgets = ns.Widgets
local Sources = ns.BisSources
local List = ns.BisList
local NAMES = ns.BisData.NAMES

local Window = {}
ns.BisWindow = Window

local WIDTH = 640
local TOP = 30 -- the list's button, over the rows
local ROW, ICON = 26, 20
local ALT_ROW, ALT_ICON = 21, 15
local COLUMNS = { slot = 10, icon = 86, source = 356, tick = 616 }
local MAX_VIEW = 20 * ROW
local CHOICE = 26 -- a row of the first pick of a list
local CONFIRM = 3 -- seconds Reset waits for its second click

local EDIT_WIDTH = 400
local EDIT_TOP = 54 -- the box, and the line under it
local EDIT_ROW, EDIT_ICON = 38, 26
local EDIT_VIEW = 10 * EDIT_ROW
local EDIT_GAP = 6 -- between the two windows

local QUALITY = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000" }
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local COLORS = Popover.COLORS
local DIM = Popover.DIM

local fonts
local popover, chooser, here, reset -- the list's window
local rows, choices = {}, {}
local editor, box, note, resetSlot -- the slot's window
local itemRows = {}
local slot -- the slot it shows
local typed -- the item ID in its box
local extras = {} -- items that are neither the list's nor the guide's, shown since it opened on this slot
local due = false

local function Has(list, value)
	for _, each in ipairs(list) do
		if each == value then
			return true
		end
	end
	return false
end

local function Menu(owner, generator)
	if MenuUtil and MenuUtil.CreateContextMenu then
		MenuUtil.CreateContextMenu(owner, generator)
	end
end

-- The item ID in `text`: a number, or the game's link of an item.
local function ItemIn(text)
	text = text or ""
	return tonumber(text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$"))
end

-- The item's name in its quality's colour, with the random suffix to look for.
local function ItemText(item)
	local name = ns.ItemName(item)
	if not name then
		return NAMES[item] or L.UNKNOWN_ITEM:format(item)
	end
	local suffix = List.Note(item)
	local ok, quality = pcall(C_Item.GetItemQualityByID, item)
	local color = ok and QUALITY[quality] or QUALITY[1]
	return ("|cff%s%s%s|r"):format(color, name, suffix and " " .. suffix or "")
end

-- Where the item comes from, in words: from where you are now, if it is (`at`), else its best source.
local function SourceText(item, at)
	local source = at or Sources.Of(item)[1]
	return source and Sources.Text(source) or L.BIS_UNKNOWN
end

local function ShowItem(frame)
	if not frame.item then
		return
	end
	GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
	if ns.ItemExists(frame.item) then
		GameTooltip:SetItemByID(frame.item)
	else
		GameTooltip:SetText(ItemText(frame.item), 1, 1, 1)
	end
	local r, g, b = Popover.Accent()
	local sources = Sources.Of(frame.item)
	for index = 1, math.min(#sources, 4) do
		GameTooltip:AddLine(Sources.Text(sources[index]), r, g, b)
	end
	local token = sources[1] and sources[1].token
	if token then
		GameTooltip:AddLine(L.BIS_TOKEN:format(ns.ItemName(token) or L.UNKNOWN_ITEM:format(token)), 1, 1, 1)
	end
	local have = List.Have(frame.item)
	if have then
		GameTooltip:AddLine(have == "worn" and L.BIS_WORN or L.BIS_IN_BAGS, 0.4, 0.86, 0.4)
	end
	GameTooltip:Show()
end

-- A Shift-click links the item in chat, a Ctrl-click tries it on: whether the click was one of those.
local function LinkClick(item)
	local link = item and IsModifiedClick() and select(2, C_Item.GetItemInfo(item))
	return link and HandleModifiedItemClick(link) or false
end

-- Lights `row` while its item can drop here (`at`): its band and the bar on its left, in the accent colour.
local function Light(row, at)
	local r, g, b = Popover.Accent()
	row.here:SetColorTexture(r, g, b, 0.16)
	row.bar:SetColorTexture(r, g, b, 0.9)
	row.here:SetShown(at ~= nil)
	row.bar:SetShown(at ~= nil)
end

local function Bar(row)
	local bar = row:CreateTexture(nil, "ARTWORK")
	bar:SetPoint("TOPLEFT")
	bar:SetPoint("BOTTOMLEFT")
	bar:SetWidth(2)
	return bar
end

local function NewIcon(row)
	local icon = row:CreateTexture(nil, "ARTWORK")
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	return icon
end

local function Refresh()
	if not due and Window.IsShown() then
		due = true
		C_Timer.After(0.1, function()
			due = false
			if Window.IsShown() then
				Window.Build()
			end
		end)
	end
end

------------------------------------------------------------------------------
-- Picking a list

local function ChooserMenu(owner)
	local function IsSelected(key)
		return key == List.Current()
	end
	Menu(owner, function(_, root)
		for index, spec in ipairs(List.Choices()) do
			if index > 1 then
				root:CreateDivider()
			end
			root:CreateTitle(spec.name)
			for _, set in ipairs(spec.sets) do
				root:CreateRadio(set.name, IsSelected, List.Use, set.key)
			end
		end
	end)
end

-- Without a list yet: your class's, by spec, to pick one from.
local function BuildChoices()
	local number, y = 0, 0
	for index, spec in ipairs(List.Choices()) do
		y = popover:Section(index, spec.name, y + (index > 1 and 10 or 0))
		for _, set in ipairs(spec.sets) do
			number = number + 1
			local button = choices[number]
			if not button then
				button = Popover.Button(popover.list, "", WIDTH, CHOICE - 4, fonts.body)
				button.text:SetJustifyH("LEFT")
				button.text:SetPoint("LEFT", button, "LEFT", 10, 0)
				button:SetScript("OnClick", function(self)
					List.Use(self.key)
				end)
				choices[number] = button
			end
			button.key = set.key
			button.text:SetText(set.name)
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", popover.list, "TOPLEFT", 0, -y)
			button:Show()
			y = y + CHOICE
		end
	end
	return y
end

------------------------------------------------------------------------------
-- The list

local function NewRow()
	local row = CreateFrame("Button", nil, popover.list)
	row.band = Popover.Fill(row, COLORS.rowEven)
	row.here = Popover.Fill(row, { 1, 1, 1, 0.1 }, "BORDER")
	row.picked = Popover.Fill(row, { 1, 1, 1, 0.08 }, "BORDER")
	row.hover = Popover.Fill(row, { 1, 1, 1, 0.05 }, "HIGHLIGHT")
	row.bar = Bar(row)
	row.slotName = Popover.Text(row, fonts.small)
	row.slotName:SetPoint("LEFT", row, "LEFT", COLUMNS.slot, 0)
	row.slotName:SetTextColor(1, 1, 1, DIM)
	row.icon = NewIcon(row)
	row.name = Popover.Text(row, fonts.body)
	row.source = Popover.Text(row, fonts.small)
	row.source:SetPoint("LEFT", row, "LEFT", COLUMNS.source, 0)
	row.source:SetPoint("RIGHT", row, "LEFT", COLUMNS.tick - 8, 0)
	row.tick = Popover.Tick(row)
	row.tick:SetPoint("CENTER", row, "LEFT", COLUMNS.tick + 8, 0)
	row:SetScript("OnEnter", ShowItem)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self)
		if not LinkClick(self.item) then
			Window.Edit(self.slot)
		end
	end)
	rows[#rows + 1] = row
	return row
end

-- The row for `item` (nil: none) of slot `id`; `alt`: one of its alternatives, smaller and under it.
local function FillRow(row, id, item, alt, number, y)
	row.slot, row.item, row.alt = id, item, alt
	local height, size = alt and ALT_ROW or ROW, alt and ALT_ICON or ICON
	row:SetSize(WIDTH, height - 2)
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", popover.list, "TOPLEFT", 0, -y)
	row.band:SetColorTexture(unpack(number % 2 == 0 and COLORS.rowEven or COLORS.rowOdd))
	row.slotName:SetText(alt and "" or List.SlotName(id))
	local indent = alt and 14 or 0
	row.icon:SetSize(size, size)
	row.icon:SetPoint("LEFT", row, "LEFT", COLUMNS.icon + indent, 0)
	row.icon:SetTexture(item and (ns.ItemIcon(item) or QUESTION) or nil)
	row.icon:SetShown(item ~= nil)
	row.name:SetPoint("LEFT", row, "LEFT", COLUMNS.icon + indent + size + 8, 0)
	row.name:SetPoint("RIGHT", row, "LEFT", COLUMNS.source - 10, 0)
	row.name:SetText(item and ItemText(item) or L.BIS_EMPTY)
	row.name:SetTextColor(1, 1, 1, item and 1 or Popover.MUTED)
	row.name:SetAlpha(alt and 0.8 or 1)
	local at = item and List.Here(item) or nil
	Light(row, at)
	row.source:SetText(item and SourceText(item, at) or "")
	if at then
		row.source:SetTextColor(Popover.Accent())
	else
		row.source:SetTextColor(1, 1, 1, DIM)
	end
	-- Worn: the green tick; in your bags or bank: a grey one.
	local have = item and List.Have(item) or nil
	row.tick:SetShown(have ~= nil)
	row.tick:SetDesaturated(have == "bags")
	row.tick:SetAlpha(have == "bags" and 0.6 or 1)
	row.picked:SetShown(not alt and id == slot)
	row:Show()
end

local function BuildList()
	local number, y = 0, 0
	for _, id in ipairs(List.SLOTS) do
		local item, alts = List.Slot(id)
		number = number + 1
		FillRow(rows[number] or NewRow(), id, item, false, number, y)
		y = y + ROW
		for _, alt in ipairs(alts) do
			number = number + 1
			FillRow(rows[number] or NewRow(), id, alt, true, number, y)
			y = y + ALT_ROW
		end
	end
	return number, y
end

-- Reset asks "Sure?" first; a second click within a few seconds does it.
local confirming
local function ResetClick(button)
	if confirming then
		confirming = nil
		button.text:SetText(L.BIS_RESET)
		List.Reset()
		return
	end
	local asked = {}
	confirming = asked
	button.text:SetText(L.BIS_SURE)
	C_Timer.After(CONFIRM, function()
		if confirming == asked then
			confirming = nil
			button.text:SetText(L.BIS_RESET)
		end
	end)
end

--- Fills the window (and the slot's, while it is open) from the list.
function Window.Build()
	local picked = List.Current() ~= nil
	local shown, shownChoices = 0, 0
	local height
	if picked then
		shown, height = BuildList()
		popover:HideSections(1)
		local have, all = List.Progress()
		popover.subtitle:SetText(L.BIS_PROGRESS:format(have, all))
		chooser.text:SetText(List.Name())
		local count = List.CountHere()
		local text = count == 1 and L.BIS_HERE_ONE or L.BIS_HERE
		here:SetText(count > 0 and text:format(count, (GetInstanceInfo())) or "")
		here:SetTextColor(Popover.Accent())
	else
		height = BuildChoices()
		shownChoices = #choices
		popover.subtitle:SetText(L.BIS_PICK)
	end
	for index = shown + 1, #rows do
		rows[index]:Hide()
	end
	for index = shownChoices + 1, #choices do
		choices[index]:Hide()
	end
	chooser:SetShown(picked)
	reset:SetShown(picked and List.HasChanges())
	local top = picked and TOP or 0
	local view = math.min(MAX_VIEW, height)
	popover.scroll:SetPoint("TOPLEFT", Popover.PAD, -(Popover.HEADER + 8 + top))
	popover.frame:SetSize(WIDTH + 2 * Popover.PAD + Popover.BAR + 6, Popover.HEADER + 8 + top + view + Popover.PAD)
	popover:Fit(WIDTH, height, view)
	popover.title:SetTextColor(Popover.Accent())
	if Window.IsEditing() then
		Window.BuildSlot()
	end
end

local function Create()
	fonts = Popover.NewFonts("TimmyUIBis")
	popover = Popover.New({
		name = "TimmyUIBis",
		title = L.BIS_TITLE,
		fonts = fonts,
		wheelStep = function()
			return 2 * ROW
		end,
	})
	local frame = popover.frame
	-- The list in use; a click picks another.
	chooser = Popover.Button(frame, "", 300, 22, fonts.small)
	chooser:SetPoint("TOPLEFT", frame, "TOPLEFT", Popover.PAD, -(Popover.HEADER + 8))
	chooser.text:ClearAllPoints()
	chooser.text:SetPoint("LEFT", chooser, "LEFT", 8, 0)
	chooser.text:SetPoint("RIGHT", chooser, "RIGHT", -24, 0)
	chooser.text:SetJustifyH("LEFT")
	chooser.arrow = Widgets.Chevron(chooser, "down", 0.7)
	chooser.arrow:SetPoint("RIGHT", chooser, "RIGHT", -9, 0)
	chooser.tooltip = L.BIS_CHOOSER_TIP
	chooser:SetScript("OnClick", ChooserMenu)
	-- How many of its items are from where you are.
	here = Popover.Text(frame, fonts.body, "RIGHT")
	here:SetPoint("TOPLEFT", chooser, "TOPRIGHT", 10, -5)
	here:SetPoint("TOPRIGHT", frame, "TOPLEFT", Popover.PAD + WIDTH, -(Popover.HEADER + 8 + 5))
	reset = Popover.Button(popover.header, L.BIS_RESET, 56, 20, fonts.small)
	reset:SetPoint("RIGHT", popover.close, "LEFT", -6, 0)
	reset.tooltip = L.BIS_RESET_TIP
	reset:SetScript("OnClick", ResetClick)
	popover:Window()
	-- Left of the middle: a slot's items open on its right.
	frame:SetPoint("CENTER", UIParent, "CENTER", -EDIT_WIDTH / 2, 40)
	frame:HookScript("OnHide", function()
		Window.CloseSlot()
	end)
end

------------------------------------------------------------------------------
-- A slot's items

-- The items to choose from: the one in the box, yours that no guide has, the list's own, the guide's ranking.
-- They keep their places while you pick: { { item, tag } }.
local function Candidates()
	local out, seen, tags = {}, {}, {}
	local function Add(item, tag)
		if item and not seen[item] then
			seen[item] = true
			out[#out + 1] = { item = item, tag = tag }
		end
	end
	local options, own = List.Options(slot), List.Own(slot)
	for _, option in ipairs(options) do
		tags[option.item] = tags[option.item] or option.tag
	end
	if own then
		tags[own] = tags[own] or List.Kind()
	end
	local known, fits = false, false
	if typed then
		known, fits = List.Fits(slot, typed)
	end
	if known and fits then
		Add(typed, tags[typed])
	end
	local item, alts = List.Slot(slot)
	for _, mine in ipairs({ item or 0, unpack(alts) }) do
		if mine ~= 0 and not tags[mine] and not Has(extras, mine) then
			extras[#extras + 1] = mine
		end
	end
	for _, extra in ipairs(extras) do
		Add(extra)
	end
	Add(own, tags[own])
	for _, option in ipairs(options) do
		Add(option.item, option.tag)
	end
	return out, known, fits
end

local function NewItemRow()
	local row = CreateFrame("Button", nil, editor.list)
	row:SetSize(EDIT_WIDTH, EDIT_ROW - 2)
	row.band = Popover.Fill(row, COLORS.rowEven)
	row.here = Popover.Fill(row, { 1, 1, 1, 0.1 }, "BORDER")
	row.bar = Bar(row)
	row.icon = NewIcon(row)
	row.icon:SetSize(EDIT_ICON, EDIT_ICON)
	row.icon:SetPoint("LEFT", row, "LEFT", 6, 0)
	row.altButton = Popover.Button(row, L.BIS_ALT, 34, 20, fonts.small)
	row.altButton:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.altButton.tooltip = L.BIS_ALT_TIP
	row.altButton:SetScript("OnClick", function()
		List.ToggleAlt(slot, row.item)
	end)
	row.bisButton = Popover.Button(row, L.BIS_BIS, 34, 20, fonts.small)
	row.bisButton:SetPoint("RIGHT", row.altButton, "LEFT", -4, 0)
	row.bisButton.tooltip = L.BIS_BIS_TIP
	row.bisButton:SetScript("OnClick", function()
		-- The slot's own item again: none.
		List.Set(slot, List.Slot(slot) ~= row.item and row.item or nil)
	end)
	row.name = Popover.Text(row, fonts.body)
	row.name:SetPoint("TOPLEFT", row, "TOPLEFT", EDIT_ICON + 14, -5)
	row.name:SetPoint("RIGHT", row.bisButton, "LEFT", -8, 0)
	row.detail = Popover.Text(row, fonts.small)
	row.detail:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
	row.detail:SetPoint("RIGHT", row.bisButton, "LEFT", -8, 0)
	row.detail:SetTextColor(1, 1, 1, DIM)
	row:SetScript("OnEnter", ShowItem)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self)
		LinkClick(self.item)
	end)
	itemRows[#itemRows + 1] = row
	return row
end

-- What is wrong with the box's item, or "".
local function BoxNote(known, fits)
	if box:GetText() == "" then
		return ""
	elseif not typed or not known then
		return L.BIS_NO_ITEM
	elseif not fits then
		local equip = select(4, C_Item.GetItemInfoInstant(typed))
		local place = equip and equip ~= "" and _G[equip]
		return place and L.BIS_WRONG_SLOT:format(place) or L.BIS_NOT_WORN
	end
	return ""
end

--- Fills the slot's window.
function Window.BuildSlot()
	if not (List.Current() and slot) then
		Window.CloseSlot()
		return
	end
	local entries, known, fits = Candidates()
	local item, alts, changed = List.Slot(slot)
	editor.title:SetText(List.SlotName(slot))
	resetSlot:SetShown(changed)
	note:SetText(BoxNote(known, fits))
	for index, entry in ipairs(entries) do
		local row = itemRows[index] or NewItemRow()
		row.item = entry.item
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", editor.list, "TOPLEFT", 0, -(index - 1) * EDIT_ROW)
		row.icon:SetTexture(ns.ItemIcon(entry.item) or QUESTION)
		row.name:SetText(ItemText(entry.item))
		local at = List.Here(entry.item)
		Light(row, at)
		local source = SourceText(entry.item, at)
		row.detail:SetText(entry.tag and L.BIS_TAGGED:format(entry.tag, source) or source)
		row.bisButton:SetActive(entry.item == item)
		row.altButton:SetActive(Has(alts, entry.item))
		row.altButton:SetUsable(entry.item ~= item)
		row:Show()
	end
	for index = #entries + 1, #itemRows do
		itemRows[index]:Hide()
	end
	local height = math.max(1, #entries) * EDIT_ROW
	local view = math.min(EDIT_VIEW, height)
	editor.frame:SetSize(
		EDIT_WIDTH + 2 * Popover.PAD + Popover.BAR + 6,
		Popover.HEADER + 8 + EDIT_TOP + view + Popover.PAD
	)
	editor:Fit(EDIT_WIDTH, height, view)
	editor.title:SetTextColor(Popover.Accent())
end

local function CreateSlot()
	editor = Popover.New({
		name = "TimmyUIBisSlot",
		title = "",
		fonts = fonts,
		wheelStep = function()
			return 2 * EDIT_ROW
		end,
	})
	local frame = editor.frame
	resetSlot = Popover.Button(editor.header, L.BIS_RESET, 56, 20, fonts.small)
	resetSlot:SetPoint("RIGHT", editor.close, "LEFT", -6, 0)
	resetSlot.tooltip = L.BIS_RESET_SLOT_TIP
	resetSlot:SetScript("OnClick", function()
		wipe(extras)
		List.Reset(slot)
	end)
	box = Widgets.EditBox(frame, EDIT_WIDTH, 26, L.BIS_ITEM_ID)
	box:SetPoint("TOPLEFT", frame, "TOPLEFT", Popover.PAD, -(Popover.HEADER + 8))
	box:SetMaxLetters(255)
	box.OnChange = function()
		typed = ItemIn(box:GetText())
		editor.offset = 0
		Window.BuildSlot()
	end
	-- Enter: the box's item is the slot's.
	box:SetScript("OnEnterPressed", function(self)
		local item, fits = typed, false
		if item then
			fits = select(2, List.Fits(slot, item))
		end
		if fits then
			self:SetText("")
			List.Set(slot, item)
		end
		self:ClearFocus()
	end)
	note = Popover.Text(frame, fonts.small)
	note:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 2, -6)
	note:SetTextColor(1, 0.45, 0.45)
	editor.scroll:SetPoint("TOPLEFT", Popover.PAD, -(Popover.HEADER + 8 + EDIT_TOP))
	frame:HookScript("OnHide", function()
		Window.CloseSlot()
	end)
end

-- Beside the list: on its right, or on its left where the screen ends.
local function PlaceSlot()
	local frame, list = editor.frame, popover.frame
	local room = UIParent:GetWidth() - (list:GetRight() or 0)
	frame:ClearAllPoints()
	if room >= frame:GetWidth() + EDIT_GAP then
		frame:SetPoint("TOPLEFT", list, "TOPRIGHT", EDIT_GAP, 0)
	else
		frame:SetPoint("TOPRIGHT", list, "TOPLEFT", -EDIT_GAP, 0)
	end
end

--- Opens slot `id`'s items beside the list; again: shuts them.
function Window.Edit(id)
	if Window.IsEditing() and slot == id then
		Window.CloseSlot()
		return
	end
	if not editor then
		CreateSlot()
	end
	slot = id
	wipe(extras)
	editor.offset = 0
	box:ClearFocus()
	box:SetText("")
	typed = nil
	editor.frame:Show()
	Window.Build()
	PlaceSlot()
	editor.frame:Raise()
end

function Window.IsEditing()
	return editor ~= nil and editor.frame:IsShown()
end

--- Shuts the slot's window.
function Window.CloseSlot()
	if not slot then
		return
	end
	slot = nil
	wipe(extras)
	editor.frame:Hide()
	if Window.IsShown() then
		Window.Build()
	end
end

------------------------------------------------------------------------------

function Window.Show()
	if not popover then
		Create()
	end
	Window.Build()
	popover.frame:Show()
	popover.frame:Raise()
end

function Window.IsShown()
	return popover ~= nil and popover.frame:IsShown()
end

--- /timmy bis: opens the window, or shuts it.
function Window.Toggle()
	if Window.IsShown() then
		popover.frame:Hide()
	else
		Window.Show()
	end
end

function Window.Init()
	ns.On("BIS_CHANGED", function()
		if Window.IsShown() then
			Window.Build()
		end
	end)
	for _, event in ipairs({
		"PLAYER_ENTERING_WORLD",
		"PLAYER_EQUIPMENT_CHANGED",
		"BAG_UPDATE_DELAYED",
		"ITEM_DATA_LOAD_RESULT",
		"QUEST_DATA_LOAD_RESULT",
	}) do
		ns.RegisterEvent(event, Refresh)
	end
	ns.On("SETTING_CHANGED", function(key)
		if key == "font" and fonts then
			Popover.ApplyFonts(fonts)
		end
	end)
	-- While the box has the cursor, a Shift-click on an item anywhere puts it there.
	if HandleModifiedItemClick then
		hooksecurefunc("HandleModifiedItemClick", function(link)
			local item = box and box:HasFocus() and type(link) == "string" and ItemIn(link)
			if item then
				box:SetText(tostring(item))
			end
		end)
	end
end

--- For tests: { shown, frame, subtitle, here, chooser and reset (the buttons, while shown), sections (the specs'
--- titles over the choices), rows = { { slot, label, item, alt, name, source, here, tick ("worn", "bags"), picked,
--- y, frame } }, choices = { { text, key, frame } }, slot = nil or { title, note, box, close, offset, frame, reset
--- (the button, while shown), rows = { { item, name, detail, bis, alt, here, frame } } } }.
function Window.Shown()
	local out = { shown = Window.IsShown(), rows = {}, choices = {}, sections = {} }
	if not popover then
		return out
	end
	for _, section in ipairs(popover.sections) do
		out.sections[#out.sections + 1] = section:IsShown() and section:GetText() or nil
	end
	out.frame = popover.frame
	out.subtitle, out.here = popover.subtitle:GetText(), here:GetText()
	out.chooser = chooser:IsShown() and chooser or nil
	out.reset = reset:IsShown() and reset or nil
	for _, row in ipairs(rows) do
		if row:IsShown() then
			out.rows[#out.rows + 1] = {
				slot = row.slot,
				label = row.slotName:GetText(),
				item = row.item,
				alt = row.alt,
				name = row.name:GetText(),
				source = row.source:GetText(),
				here = row.here:IsShown() and row.bar:IsShown(),
				tick = row.tick:IsShown() and (row.tick:GetAlpha() < 1 and "bags" or "worn") or nil,
				picked = row.picked:IsShown(),
				y = select(5, row:GetPoint(1)),
				frame = row,
			}
		end
	end
	for _, button in ipairs(choices) do
		if button:IsShown() then
			out.choices[#out.choices + 1] = { text = button.text:GetText(), key = button.key, frame = button }
		end
	end
	if Window.IsEditing() then
		local edit = { title = editor.title:GetText(), note = note:GetText(), box = box, rows = {} }
		edit.frame, edit.close, edit.offset = editor.frame, editor.close, editor.offset
		edit.reset = resetSlot:IsShown() and resetSlot or nil
		for _, row in ipairs(itemRows) do
			if row:IsShown() then
				edit.rows[#edit.rows + 1] = {
					item = row.item,
					name = row.name:GetText(),
					detail = row.detail:GetText(),
					bis = row.bisButton.active == true,
					alt = row.altButton.active == true,
					here = row.here:IsShown(),
					frame = row,
				}
			end
		end
		out.slot = edit
	end
	return out
end
