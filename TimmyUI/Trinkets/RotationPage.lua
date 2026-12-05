-- The settings window's Trinkets > Rotation tab: this character's rotation lists. A switch for the
-- character's rotation; for each slot, a switch and its list, best first, each trinket with ▲/▼,
-- Priority, Keep until used, its own delay and ✕; "Add a trinket" lists your trinkets that aren't in
-- it. Saved queues (shared by all characters): save either list under a name, load one into either
-- slot, delete one.
local _, ns = ...
local L = ns.L
local Theme = ns.Theme
local Widgets = ns.Widgets
local Items = ns.TrinketItems
local Rotation = ns.TrinketRotation

local RotationPage = {}
ns.TrinketRotationPage = RotationPage

local PAD = 45
local WIDTH = 850
local ROW = 34
local QUEUE_ROW = 36
local SECTION = 40 -- a section's title and the space under it
local WHITE = Theme.WHITE
local COLORS = Theme.COLORS

local page, scroll, content
local master, sections, queueTitle, queueName, saveTop, saveBottom, queueNote
local rows = { [13] = {}, [14] = {} }
local queueRows = {}

local function SlotTitle(slot)
	return slot == 13 and L.TRINKET_TOP or L.TRINKET_BOTTOM
end

-- Your trinkets (bags and worn) that aren't in the list of `slot`, as menu entries.
local function Candidates(slot)
	local entries, seen = {}, {}
	local items = Items.InBags()
	for _, worn in ipairs(Items.SLOTS) do
		local entry = Items.WornEntry(worn)
		if entry then
			items[#items + 1] = entry
		end
	end
	table.sort(items, Items.ByName)
	for _, item in ipairs(items) do
		if not seen[item.id] and not Rotation.Rank(slot, item.id) then
			seen[item.id] = true
			entries[#entries + 1] = { item.id, item.name or Items.Name(item.id) }
		end
	end
	return entries
end

local function Label(parent, text, size, alpha)
	local label = Theme.Text(parent, size or 13, alpha or WHITE.label)
	label:SetText(text)
	return label
end

-- A row of a slot's list: its place, the trinket, ▲/▼, Priority, Keep until used, delay, ✕.
local function NewRow(slot, index)
	local row = CreateFrame("Frame", nil, content)
	row:SetSize(WIDTH, ROW)
	row.band = Theme.Fill(row, index % 2 == 1 and COLORS.bandOdd or COLORS.bandEven)
	row.rank = Label(row, "", 13, 1)
	row.rank:SetPoint("LEFT", 10, 0)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(24, 24)
	row.icon:SetPoint("LEFT", 34, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.name = Label(row, "")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
	row.name:SetWidth(250)
	row.up = Widgets.IconButton(row, "up")
	row.up:SetPoint("LEFT", 330, 0)
	row.down = Widgets.IconButton(row, "down")
	row.down:SetPoint("LEFT", row.up, "RIGHT", 2, 0)
	row.up:SetScript("OnClick", function()
		Rotation.Move(slot, row.index, -1)
	end)
	row.down:SetScript("OnClick", function()
		Rotation.Move(slot, row.index, 1)
	end)
	row.priority = Widgets.Checkbox(row, function()
		return Rotation.ItemStats(row.id).priority == true
	end, function(value)
		Rotation.SetItemStat(row.id, "priority", value)
	end)
	row.priority:SetPoint("LEFT", 392, 0)
	row.priorityLabel = Label(row, L.TRINKET_PRIORITY)
	row.priorityLabel:SetPoint("LEFT", row.priority, "RIGHT", 8, 0)
	Widgets.Tooltip(row.priority, L.TRINKET_PRIORITY, L.TRINKET_PRIORITY_TIP)
	row.keep = Widgets.Checkbox(row, function()
		return Rotation.ItemStats(row.id).keep == true
	end, function(value)
		Rotation.SetItemStat(row.id, "keep", value)
	end)
	row.keep:SetPoint("LEFT", 500, 0)
	row.keepLabel = Label(row, L.TRINKET_KEEP)
	row.keepLabel:SetPoint("LEFT", row.keep, "RIGHT", 8, 0)
	Widgets.Tooltip(row.keep, L.TRINKET_KEEP, L.TRINKET_KEEP_TIP)
	row.delay = Widgets.EditBox(row, 56, 26, "0")
	row.delay:SetPoint("LEFT", 660, 0)
	row.delay:SetNumeric(true)
	row.delay:SetMaxLetters(3)
	function row.delay.OnCommit(box)
		if box.cancelled then
			box.cancelled = nil
		else
			Rotation.SetItemStat(row.id, "delay", tonumber(box:GetText()) or 0)
		end
		RotationPage.Refresh()
	end
	row.delayLabel = Label(row, L.TRINKET_DELAY_UNIT, 13, WHITE.dim)
	row.delayLabel:SetPoint("LEFT", row.delay, "RIGHT", 6, 0)
	Widgets.Tooltip(row.delay, L.TRINKET_ITEM_DELAY, L.TRINKET_ITEM_DELAY_TIP)
	row.remove = Widgets.IconButton(row, "close")
	row.remove:SetPoint("RIGHT", -8, 0)
	row.remove:SetScript("OnClick", function()
		Rotation.Remove(slot, row.id)
	end)
	Widgets.Tooltip(row.remove, L.TRINKET_REMOVE)
	rows[slot][index] = row
	return row
end

local function FillRow(row, slot, index, id, count)
	row.index, row.id = index, id
	local item = Items.Info(id)
	row.rank:SetText(tostring(index))
	row.rank:SetTextColor(Theme.Accent())
	row.icon:SetTexture(item.icon)
	row.name:SetText(item.name or Items.Name(id))
	row.up:SetEnabled(index > 1)
	row.down:SetEnabled(index < count)
	row.priority:Refresh()
	row.keep:Refresh()
	if not row.delay:HasFocus() then
		local delay = Rotation.ItemStats(id).delay
		row.delay:SetText(delay and tostring(delay) or "")
	end
	row.slot = slot
	row:Show()
end

local function QueueRow(index)
	local row = queueRows[index]
	if row then
		return row
	end
	row = CreateFrame("Frame", nil, content)
	row:SetSize(WIDTH, QUEUE_ROW)
	Theme.Fill(row, index % 2 == 1 and COLORS.bandOdd or COLORS.bandEven)
	row.name = Label(row, "")
	row.name:SetPoint("LEFT", 12, 0)
	row.name:SetWidth(330)
	row.delete = Widgets.Button(row, L.TRINKET_QUEUE_DELETE, 90, 26)
	row.delete:SetPoint("RIGHT", -8, 0)
	row.bottom = Widgets.Button(row, L.TRINKET_LOAD_BOTTOM, 150, 26)
	row.bottom:SetPoint("RIGHT", row.delete, "LEFT", -8, 0)
	row.top = Widgets.Button(row, L.TRINKET_LOAD_TOP, 150, 26)
	row.top:SetPoint("RIGHT", row.bottom, "LEFT", -8, 0)
	row.top:SetScript("OnClick", function()
		if Rotation.LoadQueue(row.queue, 13) then
			ns.Print(L.TRINKET_QUEUE_LOADED:format(row.queue, Rotation.SlotName(13)))
		end
	end)
	row.bottom:SetScript("OnClick", function()
		if Rotation.LoadQueue(row.queue, 14) then
			ns.Print(L.TRINKET_QUEUE_LOADED:format(row.queue, Rotation.SlotName(14)))
		end
	end)
	row.delete:SetScript("OnClick", function()
		local name = row.queue
		Widgets.Confirm(ns.Window.Frame(), {
			title = L.TRINKET_QUEUE_DELETE_TITLE,
			text = L.TRINKET_QUEUE_DELETE_TEXT:format(name),
			confirm = L.TRINKET_QUEUE_DELETE,
			onConfirm = function()
				Rotation.DeleteQueue(name)
			end,
		})
	end)
	queueRows[index] = row
	return row
end

local function Save(slot)
	local name, why = Rotation.SaveQueue(queueName:GetText(), slot)
	if name then
		queueName:SetText("")
		queueName:ClearFocus()
		ns.Print(L.TRINKET_QUEUE_SAVED:format(name, #Rotation.List(slot)))
	elseif why == "FULL" then
		ns.Print(L.TRINKET_QUEUE_FULL:format(Rotation.MAX_QUEUES))
	else
		ns.Print(L.TRINKET_QUEUE_NAME)
	end
end

--- Lays the tab out again from the lists.
function RotationPage.Refresh()
	if not page then
		return
	end
	master:Refresh()
	local y = 0
	for _, slot in ipairs(Items.SLOTS) do
		local section = sections[slot]
		section.title:SetPoint("TOPLEFT", 0, -y)
		section.toggle:Refresh()
		y = y + SECTION
		local list = Rotation.List(slot)
		for index, id in ipairs(list) do
			local row = rows[slot][index] or NewRow(slot, index)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 0, -y)
			FillRow(row, slot, index, id, #list)
			y = y + ROW
		end
		for index = #list + 1, #rows[slot] do
			rows[slot][index]:Hide()
		end
		section.empty:SetShown(#list == 0)
		if #list == 0 then
			section.empty:SetPoint("TOPLEFT", 12, -y - 4)
			y = y + 26
		end
		section.add:ClearAllPoints()
		section.add:SetPoint("TOPLEFT", 0, -y - 8)
		y = y + 8 + 30 + 28
	end
	queueTitle:SetPoint("TOPLEFT", 0, -y)
	y = y + SECTION
	queueName:SetPoint("TOPLEFT", 0, -y)
	y = y + 26 + 12
	local queues = Rotation.Queues()
	for index, queue in ipairs(queues) do
		local row = QueueRow(index)
		row.queue = queue.name
		row.name:SetText(L.TRINKET_QUEUE_ROW:format(queue.name, #queue.ids))
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -y)
		row:Show()
		y = y + QUEUE_ROW
	end
	for index = #queues + 1, #queueRows do
		queueRows[index]:Hide()
	end
	queueNote:SetShown(#queues == 0)
	if #queues == 0 then
		queueNote:SetPoint("TOPLEFT", 12, -y - 4)
		y = y + 26
	end
	scroll:SetContentHeight(y + 16)
end

--- The same, while the tab shows.
function RotationPage.RefreshShown()
	if page and page:IsVisible() then
		RotationPage.Refresh()
	end
end

local function Section(slot)
	local section = {}
	section.title = Widgets.Section(content, SlotTitle(slot), WIDTH)
	section.toggle = Widgets.Toggle(content, function()
		return Rotation.SlotOn(slot)
	end, function(value)
		Rotation.SetSlotOn(slot, value)
	end)
	section.toggle:SetPoint("TOPRIGHT", section.title, "TOPLEFT", WIDTH, 4)
	section.toggleLabel = Label(content, L.TRINKET_SLOT_ROTATES, 13, WHITE.dim)
	section.toggleLabel:SetPoint("RIGHT", section.toggle, "LEFT", -10, 0)
	section.empty = Label(content, L.TRINKET_LIST_EMPTY, 13, WHITE.dim)
	section.add = Widgets.Button(content, L.TRINKET_ADD, 170, 30)
	section.add:SetScript("OnClick", function(self)
		if Widgets.MenuOwner() == self then
			Widgets.CloseMenu()
			return
		end
		local entries = Candidates(slot)
		if #entries == 0 then
			entries = { { title = L.TRINKET_ADD_NONE } }
		end
		Widgets.OpenMenu(self, entries, nil, function(id)
			Rotation.Add(slot, id)
		end, 260)
	end)
	return section
end

function RotationPage.Attach(host)
	page = CreateFrame("Frame", nil, host)
	page:SetAllPoints()
	local help = Theme.Paragraph(page, 13, WHITE.dim, WIDTH - 330)
	help:SetPoint("TOPLEFT", PAD, -24)
	help:SetText(L.TRINKET_ROTATION_HELP)
	master = Widgets.Toggle(page, Rotation.IsOn, Rotation.SetOn)
	master:SetPoint("TOPRIGHT", page, "TOPRIGHT", -PAD, -24)
	local masterLabel = Label(page, L.TRINKET_ROTATION_MINE)
	masterLabel:SetPoint("RIGHT", master, "LEFT", -12, 0)
	Widgets.Tooltip(master, L.TRINKET_ROTATION_MINE, L.TRINKET_ROTATION_MINE_TIP)

	scroll = Widgets.ScrollArea(page)
	scroll:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, -84)
	scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -PAD, 16)
	content = scroll.child
	content:SetWidth(WIDTH)
	sections = { [13] = Section(13), [14] = Section(14) }
	queueTitle = Widgets.Section(content, L.TRINKET_QUEUES, WIDTH)
	queueName = Widgets.EditBox(content, 300, 26, L.TRINKET_QUEUE_PLACEHOLDER)
	queueName:SetMaxLetters(40)
	saveTop = Widgets.Button(content, L.TRINKET_SAVE_TOP, 170, 28)
	saveTop:SetPoint("LEFT", queueName, "RIGHT", 12, 0)
	saveTop:SetScript("OnClick", function()
		Save(13)
	end)
	saveBottom = Widgets.Button(content, L.TRINKET_SAVE_BOTTOM, 170, 28)
	saveBottom:SetPoint("LEFT", saveTop, "RIGHT", 8, 0)
	saveBottom:SetScript("OnClick", function()
		Save(14)
	end)
	queueNote = Label(content, L.TRINKET_QUEUES_NONE, 13, WHITE.dim)

	page:SetScript("OnShow", RotationPage.Refresh)
	ns.On("TRINKET_ROTATION_CHANGED", RotationPage.RefreshShown)
	RotationPage.Refresh()
end

--- For tests: the rows of `slot`'s list, the saved queues' rows, and the controls.
function RotationPage.Rows(slot)
	return rows[slot]
end

function RotationPage.QueueRows()
	return queueRows
end

function RotationPage.Controls()
	return {
		master = master,
		sections = sections,
		queueName = queueName,
		saveTop = saveTop,
		saveBottom = saveBottom,
	}
end
