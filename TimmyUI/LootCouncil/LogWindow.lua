-- Loot council, the log's window: who won what in every session (LootCouncil/Log.lua), the latest session
-- first, each under its day and instances, its items in the order they dropped: the item, its boss, the
-- winner and what they had answered. The box on top searches: an item shows when its name, its winner's, its
-- boss's or its instance's has each word typed. Point at a row for the item, the winner's roll and who
-- awarded it; Shift-click links it in chat. The council's window opens it (Log), as does /timmy lc log.
--
-- The log can be long: only the rows in view exist, filled again as it scrolls.
local _, ns = ...
local L = ns.L
local Popover = ns.Popover
local Log = ns.LootLog
local Answer = ns.LootAnswer

local LogWindow = {}
ns.LootLogWindow = LogWindow

local WIDTH = 640
local ROW, ICON = 24, 18
local TITLE = 22 -- a session's title line
local GAP = 10 -- over a session (but the first)
local VIEW = 16 * ROW
local SEARCH = 36 -- the box over the list
local COLUMNS = { name = 28, from = 280, winner = 420, answer = 580 } -- where each starts

local popover, fonts, empty, box
local lines, rows = {}, {}
local query = ""
local due = false

-- "Tuesday, December 16", with the year when it isn't this one.
local function Day(when)
	local text = date("%A, %B ", when) .. tonumber(date("%d", when))
	if date("%Y", when) ~= date("%Y", time()) then
		text = text .. date(", %Y", when)
	end
	return text
end

-- The log as lines, top to bottom: { y, height, title } or { y, height, entry }; and how high they are.
local function Lines(sessions)
	local out, y = {}, 0
	for number, session in ipairs(sessions) do
		y = number > 1 and y + GAP or y
		local title = session.test and L.LC_TEST or Day(session.started)
		if #session.places > 0 then
			title = title .. "  ·  " .. table.concat(session.places, ", ")
		end
		out[#out + 1] = { y = y, height = TITLE, title = title }
		y = y + TITLE
		for _, entry in ipairs(session.items) do
			out[#out + 1] = { y = y, height = ROW, entry = entry }
			y = y + ROW
		end
	end
	return out, y
end

------------------------------------------------------------------------------
-- The rows

local function Winner(entry)
	return ns.ClassColored(entry.name, entry.class)
end

local function ShowTooltip(row)
	local entry = row.entry
	GameTooltip:SetOwner(row, "ANCHOR_LEFT")
	GameTooltip:SetHyperlink(entry.link)
	GameTooltip:AddLine(" ")
	local look = ns.LootBoard.LOOKS[entry.answer]
	local said = look and (type(entry.roll) == "number" and L.LC_LOG_ROLLED:format(look[1], entry.roll) or look[1])
	GameTooltip:AddDoubleLine(Winner(entry), said or "", 1, 1, 1, 1, 1, 1)
	local at = type(entry.at) == "number" and Day(entry.at) .. ", " .. ns.Clock(entry.at) or ""
	GameTooltip:AddDoubleLine(
		type(entry.by) == "string" and L.LC_LOG_BY:format(entry.by) or "",
		at,
		0.7,
		0.7,
		0.7,
		0.7,
		0.7,
		0.7
	)
	GameTooltip:Show()
end

local function NewRow()
	local row = CreateFrame("Button", nil, popover.list)
	row:SetSize(WIDTH, ROW)
	row:RegisterForClicks("LeftButtonUp")
	local glow = row:CreateTexture(nil, "HIGHLIGHT")
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 0.06)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON, ICON)
	row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local function Column(key, stop, font)
		local text = Popover.Text(row, font)
		text:SetPoint("LEFT", row, "LEFT", COLUMNS[key], 0)
		text:SetPoint("RIGHT", row, "LEFT", stop, 0)
		return text
	end
	row.name = Column("name", COLUMNS.from - 10, fonts.body)
	row.from = Column("from", COLUMNS.winner - 10, fonts.small)
	row.from:SetTextColor(1, 1, 1, Popover.DIM)
	row.winner = Column("winner", COLUMNS.answer - 10, fonts.body)
	row.answer = Column("answer", WIDTH, fonts.small)
	row:SetScript("OnEnter", ShowTooltip)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnClick", function(self)
		if HandleModifiedItemClick then
			HandleModifiedItemClick(self.entry.link)
		end
	end)
	rows[#rows + 1] = row
	return row
end

local function FillRow(row, line)
	local entry = line.entry
	row.entry = entry
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", popover.list, "TOPLEFT", 0, -line.y)
	row.icon:SetTexture(Answer.ItemIcon(entry.link))
	row.name:SetText(Answer.ItemText(entry.link, entry.quality))
	row.from:SetText(entry.from or entry.place or "")
	row.winner:SetText(Winner(entry))
	local look = ns.LootBoard.LOOKS[entry.answer]
	row.answer:SetText(look and look[1] or "")
	if look then
		row.answer:SetTextColor(look[2], look[3], look[4], look[5])
	end
	row:Show()
end

-- Fills the rows in view.
local function Render()
	local top, bottom = popover.offset, popover.offset + popover.viewHeight
	local used, titles = 0, 0
	for _, line in ipairs(lines) do
		if line.y + line.height > top and line.y < bottom then
			if line.entry then
				used = used + 1
				FillRow(rows[used] or NewRow(), line)
			else
				titles = titles + 1
				popover:Section(titles, line.title, line.y)
			end
		end
	end
	for index = used + 1, #rows do
		rows[index]:Hide()
	end
	popover:HideSections(titles + 1)
end

------------------------------------------------------------------------------
-- The window

local function Build()
	local sessions, found, all = Log.Sessions(query)
	local height
	lines, height = Lines(sessions)
	empty:SetText(all == 0 and L.LC_LOG_EMPTY or found == 0 and L.LC_LOG_NOTHING or "")
	local count = all == 1 and L.LC_LOG_ONE or L.LC_LOG_COUNT:format(all)
	if query:find("%S") then
		count = L.LC_LOG_FOUND:format(found, all)
	end
	popover.subtitle:SetText(all > 0 and count or "")
	popover.title:SetTextColor(Popover.Accent())
	popover:Fit(WIDTH, math.max(height, ROW), VIEW)
end

local function Create()
	fonts = Popover.NewFonts("TimmyUILootLog")
	popover = Popover.New({
		name = "TimmyUILootLog",
		title = L.LC_LOG_TITLE,
		fonts = fonts,
		wheelStep = function()
			return 3 * ROW
		end,
	})
	-- Every scroll (and Fit ends in one) fills the rows in view.
	local ScrollTo = popover.ScrollTo
	function popover.ScrollTo(self, value)
		ScrollTo(self, value)
		Render()
	end
	local frame, top = popover.frame, Popover.HEADER + 8
	frame:SetSize(WIDTH + 2 * Popover.PAD + Popover.BAR + 6, top + SEARCH + VIEW + Popover.PAD)
	box = ns.Widgets.EditBox(frame, WIDTH, 26, L.LC_LOG_SEARCH)
	box:SetPoint("TOPLEFT", frame, "TOPLEFT", Popover.PAD, -top)
	box.OnChange = function(self)
		query = self:GetText()
		popover.offset = 0
		Build()
	end
	popover.scroll:ClearAllPoints()
	popover.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", Popover.PAD, -(top + SEARCH))
	empty = Popover.Text(popover.list, fonts.body)
	empty:SetPoint("TOPLEFT", popover.list, "TOPLEFT", 4, -6)
	empty:SetTextColor(1, 1, 1, Popover.DIM)
	popover:Window()
	frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end

-- A burst of changes (items the game sends one by one) is one look.
local function Refresh()
	if not due and LogWindow.IsShown() then
		due = true
		C_Timer.After(0.1, function()
			due = false
			if LogWindow.IsShown() then
				Build()
			end
		end)
	end
end

function LogWindow.Show()
	if not popover then
		Create()
	end
	box:SetText("") -- another search each time
	query, popover.offset = "", 0
	Build()
	popover.frame:Show()
	popover.frame:Raise()
end

function LogWindow.IsShown()
	return popover ~= nil and popover.frame:IsShown()
end

--- /timmy lc log, and the council window's Log: opens the window, or shuts it.
function LogWindow.Toggle()
	if LogWindow.IsShown() then
		popover.frame:Hide()
	else
		LogWindow.Show()
	end
end

function LogWindow.Init()
	ns.On("LOOT_COUNCIL_CHANGED", Refresh)
	ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", Refresh)
	ns.On("SETTING_CHANGED", function(key)
		if key == "font" and fonts then
			Popover.ApplyFonts(fonts)
		end
	end)
end

--- For tests: { shown, title, subtitle, empty, box, frame, close, offset, range, titles, rows = { { item, from,
--- winner, answer, y, frame } } }, what is in view.
function LogWindow.Shown()
	local out = { shown = LogWindow.IsShown(), titles = {}, rows = {} }
	if not popover then
		return out
	end
	out.title, out.subtitle, out.empty = popover.title:GetText(), popover.subtitle:GetText(), empty:GetText()
	out.box, out.frame, out.close, out.offset, out.range =
		box, popover.frame, popover.close, popover.offset, popover.range
	for _, section in ipairs(popover.sections) do
		out.titles[#out.titles + 1] = section:IsShown() and section:GetText() or nil
	end
	for _, row in ipairs(rows) do
		if row:IsShown() then
			out.rows[#out.rows + 1] = {
				item = row.name:GetText(),
				from = row.from:GetText(),
				winner = row.winner:GetText(),
				answer = row.answer:GetText(),
				y = select(5, row:GetPoint(1)),
				frame = row,
			}
		end
	end
	return out
end
