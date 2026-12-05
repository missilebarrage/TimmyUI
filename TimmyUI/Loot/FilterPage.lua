-- The settings window's Loot > Excluded Items tab: the loot filter's list (Loot/LootFilter.lua).
-- An item goes on it dropped on the slot, Shift-clicked while the box is active, or typed as an ID;
-- typed words cover every item whose name has them. Each entry has ✕ to take it off.
local _, ns = ...
local L = ns.L
local Theme = ns.Theme
local Widgets = ns.Widgets
local Filter = ns.LootFilter

local FilterPage = {}
ns.LootFilterPage = FilterPage

local PAD = 45
local WIDTH = 850
local ROW = 34
local SLOT = 30
local WHITE = Theme.WHITE
local COLORS = Theme.COLORS

local page, scroll, content, box, add, drop, title, empty
local rows = {}

local function Label(parent, text, size, alpha)
	local label = Theme.Text(parent, size or 13, alpha or WHITE.label)
	label:SetText(text)
	return label
end

-- An item's quality colour, when the game knows it.
local function QualityColor(id)
	if not (C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityColor) then
		return nil
	end
	local ok, quality = pcall(C_Item.GetItemQualityByID, id)
	if not ok or type(quality) ~= "number" then
		return nil
	end
	local okColor, r, g, b = pcall(C_Item.GetItemQualityColor, quality)
	if okColor and type(r) == "number" then
		return r, g, b
	end
	return nil
end

local function Submit()
	if Filter.AddAndSay(box:GetText()) then
		box:SetText("")
	end
end

-- The item on the cursor (dragged from the bags) goes on the list.
local function Dropped()
	local kind, id, link = GetCursorInfo()
	if kind ~= "item" then
		return
	end
	ClearCursor()
	Filter.AddAndSay(link or id)
end

local function NewRow(index)
	local row = CreateFrame("Frame", nil, content)
	row:SetSize(WIDTH, ROW)
	row:EnableMouse(true)
	Theme.Fill(row, index % 2 == 1 and COLORS.bandOdd or COLORS.bandEven)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(24, 24)
	row.icon:SetPoint("LEFT", 10, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	-- Words have a badge where an item has its icon.
	row.badge = Label(row, L.LOOT_FILTER_WORDS_BADGE, 12, 1)
	row.badge:SetPoint("CENTER", row.icon, "CENTER")
	row.name = Label(row, "")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
	row.name:SetWidth(380)
	row.kind = Label(row, "", 12, WHITE.dim)
	row.kind:SetPoint("LEFT", 460, 0)
	row.kind:SetWidth(320)
	row.remove = Widgets.IconButton(row, "close")
	row.remove:SetPoint("RIGHT", -8, 0)
	row.remove:SetScript("OnClick", function()
		local entry = row.entry
		if entry.kind == "item" then
			Filter.RemoveItem(entry.id)
		else
			Filter.RemoveWords(entry.text)
		end
	end)
	Widgets.Tooltip(row.remove, L.LOOT_FILTER_REMOVE)
	-- An item's own tooltip while its row is pointed at.
	row:SetScript("OnEnter", function(self)
		if self.entry and self.entry.kind == "item" and GameTooltip.SetItemByID then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			pcall(GameTooltip.SetItemByID, GameTooltip, self.entry.id)
			GameTooltip:Show()
		end
	end)
	row:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	rows[index] = row
	return row
end

local function FillRow(row, entry)
	row.entry = entry
	if entry.kind == "item" then
		row.icon:SetTexture(C_Item.GetItemIconByID(entry.id))
		row.icon:Show()
		row.badge:Hide()
		row.name:SetText(entry.name)
		row.name:SetTextColor(1, 1, 1, WHITE.label)
		local r, g, b = QualityColor(entry.id)
		if r then
			row.name:SetTextColor(r, g, b, 1)
		end
		row.kind:SetText(L.LOOT_FILTER_KIND_ITEM)
	else
		row.icon:Hide()
		row.badge:Show()
		row.badge:SetTextColor(Theme.Accent())
		row.name:SetText(entry.text)
		row.name:SetTextColor(1, 1, 1, WHITE.label)
		row.kind:SetText(L.LOOT_FILTER_KIND_WORDS)
	end
	row:Show()
end

--- Lays the list out again.
function FilterPage.Refresh()
	if not page then
		return
	end
	local entries = Filter.Entries()
	local y = 40
	for index, entry in ipairs(entries) do
		local row = rows[index] or NewRow(index)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -y)
		FillRow(row, entry)
		y = y + ROW
	end
	for index = #entries + 1, #rows do
		rows[index]:Hide()
	end
	empty:SetShown(#entries == 0)
	if #entries == 0 then
		y = y + 26
	end
	scroll:SetContentHeight(y + 16)
end

--- The same, while the tab shows.
function FilterPage.RefreshShown()
	if page and page:IsVisible() then
		FilterPage.Refresh()
	end
end

-- Shift-clicking an item (in the bags, a link in chat...) while the box is active puts it on the list.
local function HookLinks()
	if not (ChatFrameUtil and type(ChatFrameUtil.InsertLink) == "function") then
		return
	end
	hooksecurefunc(ChatFrameUtil, "InsertLink", function(text)
		if box and box:HasFocus() and type(text) == "string" and text:find("|Hitem:", 1, true) then
			Filter.AddAndSay(text)
		end
	end)
end

function FilterPage.Attach(host)
	page = CreateFrame("Frame", nil, host)
	page:SetAllPoints()
	local help = Theme.Paragraph(page, 13, WHITE.dim, WIDTH)
	help:SetPoint("TOPLEFT", PAD, -24)
	help:SetText(L.LOOT_FILTER_HELP)

	drop = CreateFrame("Button", nil, page)
	drop:SetSize(SLOT, SLOT)
	drop:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, -96)
	Theme.Fill(drop, COLORS.input)
	drop.edges = Theme.Border(drop, COLORS.edge)
	drop.plus = Label(drop, "+", 18, WHITE.dim)
	drop.plus:SetPoint("CENTER", 0, 1)
	drop:SetScript("OnReceiveDrag", Dropped)
	drop:SetScript("OnClick", Dropped)
	Widgets.Tooltip(drop, L.LOOT_FILTER_DROP, L.LOOT_FILTER_DROP_TIP)

	box = Widgets.EditBox(page, 420, SLOT, L.LOOT_FILTER_PLACEHOLDER)
	box:SetPoint("LEFT", drop, "RIGHT", 10, 0)
	box:SetMaxLetters(255)
	box:SetScript("OnEnterPressed", function(self)
		Submit()
		self:ClearFocus()
	end)
	add = Widgets.Button(page, L.LOOT_FILTER_ADD, 110, SLOT, true)
	add:SetPoint("LEFT", box, "RIGHT", 10, 0)
	add:SetScript("OnClick", Submit)

	scroll = Widgets.ScrollArea(page)
	scroll:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, -146)
	scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -PAD, 16)
	content = scroll.child
	content:SetWidth(WIDTH)
	title = Widgets.Section(content, L.LOOT_FILTER_LIST, WIDTH)
	title:SetPoint("TOPLEFT", 0, 0)
	empty = Label(content, L.LOOT_FILTER_EMPTY, 13, WHITE.dim)
	empty:SetPoint("TOPLEFT", 12, -44)

	page:SetScript("OnShow", FilterPage.Refresh)
	ns.On("LOOT_FILTER_CHANGED", FilterPage.RefreshShown)
	HookLinks()
	FilterPage.Refresh()
end

--- For tests: the list's rows and the controls.
function FilterPage.Rows()
	return rows
end

function FilterPage.Controls()
	return { box = box, add = add, drop = drop, empty = empty }
end
