-- /grey version: which Grey Tools everyone in your group has, in a window in the popover look. Opening it asks
-- the group (Core/Version.lua), and the rows fill in as the answers come: those with an older version first
-- (the oldest at the top), then those up to date, test builds, and who didn't answer. Ask again asks once more.
-- Drag it by any empty part; its X or Escape closes it.
local _, ns = ...
local L = ns.L
local Popover = ns.Popover
local Version = ns.Version

local VersionWindow = {}
ns.VersionWindow = VersionWindow

local WIDTH = 300
local ROW = 20
local MAX_VIEW = 18 * ROW -- the list scrolls past this
local FOOTER = 36 -- under the list: Ask again
local VERSION = 96 -- the version's column, at the right
local HEADS = {
	older = "VERSION_OLDER_HEAD",
	newest = "VERSION_NEWEST_HEAD",
	test = "VERSION_TEST_HEAD",
	silent = "VERSION_SILENT_HEAD",
}
local COLORS = { older = { 1, 0.55, 0.25 }, newest = { 0.4, 0.86, 0.4 }, test = { 0.67, 0.67, 0.67 } }

local popover, fonts, again
local rows = {}

local function Row(index)
	local row = rows[index]
	if not row then
		row = CreateFrame("Frame", nil, popover.list)
		row:SetSize(WIDTH, ROW)
		row.name = Popover.Text(row, fonts.body)
		row.name:SetPoint("LEFT", row, "LEFT", 2, 0)
		row.name:SetPoint("RIGHT", row, "RIGHT", -VERSION, 0)
		row.version = Popover.Text(row, fonts.body, "RIGHT")
		row.version:SetPoint("LEFT", row, "RIGHT", -VERSION, 0)
		row.version:SetPoint("RIGHT", row, "RIGHT", -2, 0)
		rows[index] = row
	end
	return row
end

local function Subtitle(results)
	if results.state == "asking" then
		return L.VERSION_ASKING
	elseif results.state == "solo" then
		return L.VERSION_SOLO
	elseif results.state == "blocked" then
		return L.VERSION_NOT_NOW
	end
	return L.VERSION_ANSWERED:format(results.answered, results.total)
end

local function Build()
	local results = Version.Results()
	popover.subtitle:SetText(Subtitle(results))
	local y, section, kind = 0, 0, nil
	for index, entry in ipairs(results.rows) do
		if entry.kind ~= kind then
			kind = entry.kind
			section = section + 1
			y = popover:Section(section, L[HEADS[kind]], y)
		end
		local row = Row(index)
		row.section = section
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", popover.list, "TOPLEFT", 0, -y)
		row.name:SetText(ns.ClassColored(entry.name or "?", entry.class))
		local color = COLORS[kind]
		if color then
			row.version:SetText(entry.version)
			row.version:SetTextColor(color[1], color[2], color[3], 1)
		else
			-- No answer: none yet while asking, else none at all.
			row.version:SetText(results.state == "asking" and L.VERSION_WAITING or "")
			row.version:SetTextColor(1, 1, 1, Popover.MUTED)
		end
		row:Show()
		y = y + ROW
	end
	for index = #results.rows + 1, #rows do
		rows[index]:Hide()
	end
	popover:HideSections(section + 1)
	popover:Size(WIDTH, math.max(y, ROW), MAX_VIEW)
	popover.frame:SetHeight(popover.frame:GetHeight() + FOOTER)
	again:SetUsable(results.state ~= "asking")
end

local function Create()
	fonts = Popover.NewFonts("TimmyUIVersions")
	popover = Popover.New({
		name = "TimmyUIVersions",
		title = L.VERSION_TITLE,
		fonts = fonts,
		wheelStep = function()
			return ROW
		end,
	})
	again = Popover.Button(popover.frame, L.VERSION_ASK_AGAIN, 90, 24, fonts.body)
	again:SetPoint("BOTTOMRIGHT", popover.frame, "BOTTOMRIGHT", -Popover.PAD, 12)
	again:SetScript("OnClick", Version.Ask)
	popover:Window()
	popover.frame:SetPoint("TOP", UIParent, "TOP", 0, -160)
end

--- Opens the window and asks the group.
function VersionWindow.Show()
	if not popover then
		Create()
	end
	popover.offset = 0
	popover.frame:Show()
	popover.frame:Raise()
	Version.Ask()
	Build()
end

function VersionWindow.IsShown()
	return popover ~= nil and popover.frame:IsShown()
end

function VersionWindow.Toggle()
	if VersionWindow.IsShown() then
		popover.frame:Hide()
	else
		VersionWindow.Show()
	end
end

function VersionWindow.Init()
	ns.On("VERSIONS_CHANGED", function()
		if VersionWindow.IsShown() then
			Build()
		end
	end)
	ns.RegisterEvent("GROUP_ROSTER_UPDATE", function()
		if VersionWindow.IsShown() then
			Build()
		end
	end)
	ns.On("SETTING_CHANGED", function(key)
		if key == "font" and fonts then
			Popover.ApplyFonts(fonts)
		end
	end)
end

--- For tests, the window as it shows: { shown, subtitle, again, frame, sections = { { title, rows = { { name,
--- version, color } } } } }.
function VersionWindow.Shown()
	local out = { shown = VersionWindow.IsShown(), sections = {} }
	if not popover then
		return out
	end
	out.subtitle, out.again, out.frame = popover.subtitle:GetText(), again, popover.frame
	for number, title in ipairs(popover.sections) do
		if title:IsShown() then
			out.sections[number] = { title = title:GetText(), rows = {} }
		end
	end
	for _, row in ipairs(rows) do
		local section = row:IsShown() and out.sections[row.section]
		if section then
			section.rows[#section.rows + 1] =
				{ name = row.name:GetText(), version = row.version:GetText(), color = { row.version:GetTextColor() } }
		end
	end
	return out
end
