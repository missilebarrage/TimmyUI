-- The settings window's Performance page (/timmy > Interface > Performance): how much memory
-- each installed addon uses, highest first, with the total. Addons that aren't loaded use
-- none: they come last, saying why (the game's own words, as in its addon list).
--
-- Counting (UpdateAddOnMemoryUsage) makes the game walk all addon memory, which takes it a
-- moment: Blizzard's addon list does it at most every 15 seconds. So does this page, and only
-- while it is open, plus whenever you click Refresh.
local _, ns = ...
local L = ns.L

local Theme = ns.Theme
local Widgets = ns.Widgets

local Performance = {}
ns.Performance = Performance

local REFRESH = 15 -- seconds between counts while the page is open
local PAD = 45
local ROW_HEIGHT = 26
local LIST_WIDTH = 850
local NAME_WIDTH = 600

local page, scroll, content, summary
local rows = {}
local lastCount -- GetTime() of the last count
local generation = 0 -- a new one stops the update timer of the previous one

-- Titles can carry colours, textures and atlases: plain text for the list.
local function PlainTitle(title, name)
	if type(title) ~= "string" then
		return name
	end
	title = title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
	title = title:gsub("^%s+", ""):gsub("%s+$", "")
	return title ~= "" and title or name
end

-- 1234.5 KB as "1.2 MB", 456.7 KB as "457 KB".
function Performance.FormatMemory(kb)
	if kb >= 1024 then
		return L.MEMORY_MB:format(kb / 1024)
	end
	return L.MEMORY_KB:format(kb)
end

-- Why an addon isn't loaded, in the game's words ("Disabled", "Out of date"...).
local function ReasonText(reason)
	local text = type(reason) == "string" and reason ~= "" and _G["ADDON_" .. reason]
	return type(text) == "string" and text or L.NOT_LOADED
end

-- Every installed addon as { name, title, notes, loaded, kb, reason }: loaded ones by memory,
-- highest first, then the others by title. `count`: have the game count memory first.
function Performance.Entries(count)
	if count and UpdateAddOnMemoryUsage then
		UpdateAddOnMemoryUsage()
		lastCount = GetTime()
	end
	local entries = {}
	for i = 1, C_AddOns.GetNumAddOns() do
		local name, title, notes, _, reason = C_AddOns.GetAddOnInfo(i)
		local loadedOrLoading, loaded = C_AddOns.IsAddOnLoaded(name)
		if loaded == nil then
			loaded = loadedOrLoading
		end
		local entry = { name = name, title = PlainTitle(title, name), notes = notes, loaded = loaded == true }
		if entry.loaded then
			entry.kb = GetAddOnMemoryUsage(i) or 0
		else
			entry.kb, entry.reason = 0, ReasonText(reason)
		end
		entries[#entries + 1] = entry
	end
	table.sort(entries, function(a, b)
		if a.loaded ~= b.loaded then
			return a.loaded
		elseif a.kb ~= b.kb then
			return a.kb > b.kb
		end
		local titleA, titleB = a.title:lower(), b.title:lower()
		if titleA ~= titleB then
			return titleA < titleB
		end
		return a.name < b.name
	end)
	return entries
end

local function ShowTooltip(row)
	local entry = row.entry
	if not entry then
		return
	end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetText(entry.title)
	if entry.title ~= entry.name then
		GameTooltip:AddLine(entry.name, 0.6, 0.6, 0.6) -- its folder
	end
	if type(entry.notes) == "string" and entry.notes ~= "" then
		GameTooltip:AddLine(entry.notes, 1, 1, 1, true)
	end
	GameTooltip:Show()
end

local function NewRow(index)
	local row = CreateFrame("Frame", nil, content)
	row:SetHeight(ROW_HEIGHT)
	row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
	row:SetPoint("RIGHT", content, "RIGHT")
	Theme.Fill(row, index % 2 == 1 and Theme.COLORS.bandOdd or Theme.COLORS.bandEven)
	-- A bar behind the text: the addon's memory next to the biggest one's.
	row.bar = row:CreateTexture(nil, "BORDER")
	row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
	row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
	row.name = Theme.Text(row, 13, 1)
	row.name:SetPoint("LEFT", row, "LEFT", 12, 0)
	row.name:SetWidth(NAME_WIDTH)
	row.memory = Theme.Text(row, 13, 1, "RIGHT")
	row.memory:SetPoint("RIGHT", row, "RIGHT", -12, 0)
	row:EnableMouse(true)
	row:SetScript("OnEnter", ShowTooltip)
	row:SetScript("OnLeave", GameTooltip_Hide)
	rows[index] = row
	return row
end

local function Fill(row, entry, biggest)
	row.entry = entry
	row:Show()
	row.name:SetText(entry.title)
	if entry.loaded then
		row.name:SetTextColor(1, 1, 1)
		row.memory:SetTextColor(1, 1, 1)
		row.memory:SetText(Performance.FormatMemory(entry.kb))
	else
		row.name:SetTextColor(0.5, 0.5, 0.5)
		row.memory:SetTextColor(0.5, 0.5, 0.5)
		row.memory:SetText(entry.reason)
	end
	local share = biggest > 0 and entry.kb / biggest or 0
	local r, g, b = Theme.Accent()
	row.bar:SetColorTexture(r, g, b, 0.18)
	row.bar:SetWidth(math.max(1, share * LIST_WIDTH))
	row.bar:SetShown(share > 0)
end

-- Rebuilds the list (counting first if `count`).
local function Update(count)
	local entries = Performance.Entries(count)
	local loaded, total, biggest = 0, 0, 0
	for _, entry in ipairs(entries) do
		if entry.loaded then
			loaded, total = loaded + 1, total + entry.kb
			biggest = math.max(biggest, entry.kb)
		end
	end
	for i, entry in ipairs(entries) do
		Fill(rows[i] or NewRow(i), entry, biggest)
	end
	for i = #entries + 1, #rows do
		rows[i].entry = nil
		rows[i]:Hide()
	end
	scroll:SetContentHeight(#entries * ROW_HEIGHT)
	local memory = Performance.FormatMemory(total)
	summary:SetText(loaded == 1 and L.PERF_SUMMARY_ONE:format(memory) or L.PERF_SUMMARY:format(loaded, memory))
end

local function Tick(current)
	if current ~= generation or not page:IsVisible() then
		return
	end
	Update(true)
	C_Timer.After(REFRESH, function()
		Tick(current)
	end)
end

-- Shows the list and keeps it current while the page is open. A count less than REFRESH
-- seconds old is reused unless `force`.
local function Start(force)
	generation = generation + 1
	local current = generation
	local age = lastCount and GetTime() - lastCount
	if force or not age or age >= REFRESH then
		Update(true)
		age = 0
	else
		Update(false)
	end
	C_Timer.After(REFRESH - age, function()
		Tick(current)
	end)
end

-- Builds the page in `host` (the window's content).
function Performance.Attach(host)
	page = CreateFrame("Frame", nil, host)
	page:SetAllPoints()

	local help = Theme.Paragraph(page, 13, Theme.WHITE.dim, LIST_WIDTH)
	help:SetPoint("TOPLEFT", PAD, -24)
	help:SetText(L.PERF_HELP)

	summary = Theme.Text(page, 16, 1)
	summary:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -18)
	local refresh = Widgets.Button(page, L.BUTTON_REFRESH, 120, 30)
	refresh:SetPoint("TOPRIGHT", help, "BOTTOMRIGHT", 0, -10)
	refresh:SetScript("OnClick", function()
		Start(true)
	end)
	page.refresh = refresh

	local addonHeader = Widgets.Section(page, L.PERF_ADDON, LIST_WIDTH)
	addonHeader:SetPoint("TOPLEFT", summary, "BOTTOMLEFT", 0, -22)
	local memoryHeader = Theme.Text(page, 12, Theme.WHITE.muted, "RIGHT")
	memoryHeader:SetPoint("BOTTOMRIGHT", addonHeader, "BOTTOMLEFT", LIST_WIDTH - 12, 0)
	memoryHeader:SetText(L.PERF_MEMORY:upper())

	scroll = Widgets.ScrollArea(page)
	scroll:SetPoint("TOPLEFT", addonHeader, "BOTTOMLEFT", 0, -12)
	scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -PAD, 16)
	content = scroll.child
	content:SetWidth(LIST_WIDTH)

	page:SetScript("OnShow", function()
		Start(false)
	end)
	page:SetScript("OnHide", function()
		generation = generation + 1
	end)
end

-- For tests.
function Performance.Rows()
	return rows
end

function Performance.Page()
	return page
end

function Performance.Summary()
	return summary and summary:GetText()
end
