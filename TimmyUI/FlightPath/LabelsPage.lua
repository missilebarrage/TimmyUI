-- The settings window's Flight Path > Labels tab: your own label for any flight point. Your
-- faction's flight points are listed by continent and zone, each with its default label in
-- gray; type a label to use yours instead, clear the box to go back to the default. An open
-- flight map changes at once.
local _, ns = ...
local L = ns.L
local Theme = ns.Theme
local Widgets = ns.Widgets

local LabelsPage = {}
ns.LabelsPage = LabelsPage

local PAD = 45
local WIDTH = 850
local ROW_HEIGHT = 32
local HEADER_HEIGHT = 44
local BOX_WIDTH = 90
local MAX_LETTERS = 6
local CONTINENTS = { [0] = "CONTINENT_EASTERN_KINGDOMS", [1] = "CONTINENT_KALIMDOR" }

local page, scroll, content
local rows = {}

-- "Place, Zone" as place and zone.
local function Split(name)
	local place, zone = name:match("^(.-),%s*(.+)$")
	return place or name, zone or name
end

-- What the page lists: a heading per continent (Eastern Kingdoms, Kalimdor, then any other),
-- then the flight points there that your faction can use, by zone and place, each name once.
function LabelsPage.Entries()
	local faction = ({ Alliance = "A", Horde = "H" })[UnitFactionGroup("player")]
	local byContinent, seen = {}, {}
	for _, point in pairs(ns.FLIGHT_POINTS) do
		local name, continent, sides = point[1], point[2], point[3]
		if (not faction or sides:find(faction, 1, true)) and not seen[name] then
			seen[name] = true
			byContinent[continent] = byContinent[continent] or {}
			table.insert(byContinent[continent], name)
		end
	end
	local continents = {}
	for continent in pairs(byContinent) do
		continents[#continents + 1] = continent
	end
	table.sort(continents)
	local entries = {}
	for _, continent in ipairs(continents) do
		local names = byContinent[continent]
		table.sort(names, function(a, b)
			local placeA, zoneA = Split(a)
			local placeB, zoneB = Split(b)
			if zoneA ~= zoneB then
				return zoneA < zoneB
			end
			return placeA < placeB
		end)
		entries[#entries + 1] = { header = L[CONTINENTS[continent] or "CONTINENT_OTHER"] }
		for _, name in ipairs(names) do
			entries[#entries + 1] = { name = name }
		end
	end
	return entries
end

-- Puts a flight point's labels into its row. A box being typed in is left alone.
local function Fill(row)
	local box = row.box
	if not box:HasFocus() then
		box:SetText(ns.db.flightLabelNames[row.name] or "")
	end
	box.Instructions:SetText(ns.FlightLabels.Default(row.name))
	box.Instructions:SetShown(box:GetText() == "")
end

local function Commit(box)
	local row = box:GetParent()
	if box.cancelled then
		box.cancelled = nil
	else
		ns.SetFlightLabel(row.name, box:GetText())
		box:SetText(ns.db.flightLabelNames[row.name] or "")
	end
	Fill(row)
end

local function NewRow(y, entry, band)
	local row = CreateFrame("Frame", nil, content)
	row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
	row:SetPoint("RIGHT", content, "RIGHT")
	if entry.header then
		row:SetHeight(HEADER_HEIGHT)
		row.header = entry.header
		row.title = Widgets.Section(row, entry.header, WIDTH)
		row.title:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 14)
		return row
	end
	row:SetHeight(ROW_HEIGHT)
	Theme.Fill(row, band % 2 == 1 and Theme.COLORS.bandOdd or Theme.COLORS.bandEven)
	row.name = entry.name
	local place, zone = Split(entry.name)
	row.label = Theme.Text(row, 14, Theme.WHITE.label)
	row.label:SetPoint("LEFT", row, "LEFT", 14, 0)
	row.label:SetText(place == zone and place or (place .. "  |cff8c8c8c" .. zone .. "|r"))

	local box = Widgets.EditBox(row, BOX_WIDTH, 24)
	box:SetPoint("LEFT", row, "LEFT", 420, 0)
	box:SetMaxLetters(MAX_LETTERS)
	box.OnCommit = Commit
	row.box = box
	Fill(row)
	return row
end

function LabelsPage.Refresh()
	if not page then
		return
	end
	if #rows == 0 then
		local y, band = 0, 0
		for i, entry in ipairs(LabelsPage.Entries()) do
			band = entry.header and 0 or band + 1
			rows[i] = NewRow(y, entry, band)
			y = y + (entry.header and HEADER_HEIGHT or ROW_HEIGHT)
		end
		scroll:SetContentHeight(y + 8)
	end
	for _, row in ipairs(rows) do
		if row.box then
			Fill(row)
		end
	end
end

-- Builds the tab in `host` (the window's content).
function LabelsPage.Attach(host)
	page = CreateFrame("Frame", nil, host)
	page:SetAllPoints()

	local help = Theme.Paragraph(page, 13, Theme.WHITE.dim, WIDTH - 200)
	help:SetPoint("TOPLEFT", PAD, -24)
	help:SetText(L.FLIGHT_LABELS_HELP)

	local reset = Widgets.Button(page, L.BUTTON_RESET_LABELS, 170, 30)
	reset:SetPoint("TOPRIGHT", page, "TOPRIGHT", -PAD, -20)
	reset:SetScript("OnClick", function()
		for _, row in ipairs(rows) do
			if row.box and row.box:HasFocus() then
				row.box.cancelled = true
				row.box:ClearFocus()
			end
		end
		ns.ResetFlightLabels()
	end)
	page.reset = reset

	scroll = Widgets.ScrollArea(page)
	scroll:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, -70)
	scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -PAD, 16)
	content = scroll.child
	content:SetWidth(WIDTH)

	page:SetScript("OnShow", LabelsPage.Refresh)
	ns.On("SETTING_CHANGED", function(key)
		if key == "flightLabelNames" and page:IsVisible() then
			LabelsPage.Refresh()
		end
	end)
end

-- Opens the tab in the settings window.
function LabelsPage.Open()
	ns.Window.Open("flightPath", "labels")
end

-- For tests.
function LabelsPage.Rows()
	return rows
end

function LabelsPage.Page()
	return page
end
