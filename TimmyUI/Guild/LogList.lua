-- The guild changelog (Guild/Log.lua) as a list: everyone who joined or left, the latest first. What
-- happened while you were away comes on top until you have seen it, then each goes under its day. A row:
-- a green + or a red -, the name in class colour with level and rank, then how (left, removed by whom,
-- invited by whom) and when; pointing at it tells the rest, such as the note they had. The guild window's
-- tab (Guild/LogTab.lua) and the changelog's own window (Guild/LogWindow.lua) each have one.
--
-- The log can be long: only the rows in view exist, filled again as it scrolls.
local _, ns = ...
local L = ns.L
local Popover = ns.Popover
local Log = ns.GuildLog

local LogList = {}
ns.GuildLogList = LogList

local ROW = 20
local TITLE = 22 -- a section's title line
local GAP = 8 -- over a section (but the first)
local SIGN, NAME = 4, 18 -- where the sign and the name start
local GREEN, RED = { 0.4, 0.86, 0.4 }, { 1, 0.35, 0.35 }
local DETAIL = "ff8c8c8c" -- level and rank, after the name
local DAY = 24 * 3600

--- What a mouse wheel notch scrolls.
LogList.STEP = 3 * ROW

------------------------------------------------------------------------------
-- Dates

local function SameDay(a, b)
	return date("%Y%j", a) == date("%Y%j", b)
end

--- "December 7", with the year when it isn't this one.
function LogList.Day(when)
	local text = date("%B ", when) .. tonumber(date("%d", when))
	if date("%Y", when) ~= date("%Y", time()) then
		text = text .. date(", %Y", when)
	end
	return text
end
local Day = LogList.Day

-- A day's title: Today, Yesterday, or the day.
local function DayTitle(when)
	local now = time()
	if SameDay(when, now) then
		return L.GUILD_LOG_TODAY
	elseif SameDay(when, now - DAY) then
		return L.GUILD_LOG_YESTERDAY
	end
	return Day(when)
end

-- "December 7, 11:10 PM".
local function Moment(when)
	return Day(when) .. ", " .. ns.Clock(when)
end

-- The whole hour nearest to `when`, on the local clock.
local function NearestHour(when)
	local minutes = tonumber(date("%M", when))
	return when + ((minutes < 30 and 0 or 60) - minutes) * 60
end

-- When `entry` happened, for its row: the time (the game's log knows the hour), or the day among
-- those from other days; nothing when it's only known to be between two looks.
local function When(entry)
	if entry.since and not entry.about then
		return ""
	elseif entry.new and not SameDay(entry.at, time()) then
		return Day(entry.at)
	elseif entry.about then
		return L.GUILD_LOG_ABOUT:format(ns.Clock(NearestHour(entry.at)))
	end
	return ns.Clock(entry.at)
end

local function How(entry)
	if entry.joined then
		return entry.by and L.GUILD_LOG_INVITED:format(entry.by) or L.GUILD_LOG_JOINED
	end
	return entry.by and L.GUILD_LOG_REMOVED:format(entry.by) or L.GUILD_LOG_LEFT
end

------------------------------------------------------------------------------
-- The lines

-- The log as lines, top to bottom: { y, height, title } or { y, height, entry }; and how high they are.
local function Lines(log)
	local out, y = {}, 0
	local function Title(text)
		y = #out > 0 and y + GAP or y
		out[#out + 1] = { y = y, height = TITLE, title = text }
		y = y + TITLE
	end
	local function Entry(entry)
		out[#out + 1] = { y = y, height = ROW, entry = entry }
		y = y + ROW
	end
	local since
	for _, entry in ipairs(log) do
		if entry.new and entry.since then
			since = math.min(since or entry.since, entry.since)
		end
	end
	for index = #log, 1, -1 do
		if log[index].new then
			if #out == 0 then
				Title(since and L.GUILD_LOG_AWAY:format(Moment(since)) or L.GUILD_LOG_NEW)
			end
			Entry(log[index])
		end
	end
	local day
	for index = #log, 1, -1 do
		local entry = log[index]
		if not entry.new then
			if not (day and SameDay(day, entry.at)) then
				day = entry.at
				Title(DayTitle(day))
			end
			Entry(entry)
		end
	end
	return out, y
end

-- The text of a list without entries.
local function EmptyText(guild)
	if not (IsInGuild and IsInGuild()) then
		return L.GUILD_LOG_NO_GUILD
	elseif not ns.db.guildLog then
		return L.GUILD_LOG_OFF
	elseif not guild then
		return L.GUILD_LOG_WAITING
	end
	return L.GUILD_LOG_EMPTY:format(Day(guild.started))
end

------------------------------------------------------------------------------
-- The rows

local function ShowTooltip(row)
	local entry = row.entry
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetText(ns.ClassColored(entry.name, entry.class), 1, 1, 1)
	local class = entry.class and (LOCALIZED_CLASS_NAMES_MALE or {})[entry.class]
	if entry.level and class then
		GameTooltip:AddLine(L.GUILD_LOG_LEVEL:format(entry.level, class), 1, 1, 1)
	end
	if entry.rank then
		GameTooltip:AddLine(entry.rank, 1, 1, 1)
	end
	if entry.note then
		GameTooltip:AddLine(L.GUILD_LOG_NOTE:format(entry.note), nil, nil, nil, true)
	end
	local color = entry.joined and GREEN or RED
	GameTooltip:AddLine(How(entry), color[1], color[2], color[3])
	if entry.about then
		GameTooltip:AddLine(Day(entry.at) .. ", " .. When({ at = entry.at, about = true }), 0.7, 0.7, 0.7)
	elseif entry.since then
		GameTooltip:AddLine(L.GUILD_LOG_BETWEEN:format(Moment(entry.since), Moment(entry.at)), 0.7, 0.7, 0.7, true)
	else
		GameTooltip:AddLine(Moment(entry.at), 0.7, 0.7, 0.7)
	end
	GameTooltip:Show()
end

local Methods = {}

function Methods:NewRow()
	local area, look = self.area, self.look
	local row = CreateFrame("Frame", nil, area.list)
	row:SetSize(look.width, ROW)
	row:EnableMouse(true)
	row:SetScript("OnEnter", ShowTooltip)
	row:SetScript("OnLeave", GameTooltip_Hide)
	if look.dress then
		look.dress(row)
	end
	local function Column(font, x, stop)
		local text = Popover.Text(row, font)
		text:SetPoint("LEFT", row, "LEFT", x, 0)
		text:SetPoint("RIGHT", row, "LEFT", stop, 0)
		return text
	end
	row.sign = Column(area.fonts.body, SIGN, NAME)
	row.name = Column(area.fonts.body, NAME, look.how - 8)
	row.how = Column(area.fonts.small, look.how, look.when - 8)
	row.how:SetTextColor(1, 1, 1, Popover.DIM)
	row.when = Column(area.fonts.small, look.when, look.width)
	row.when:SetTextColor(1, 1, 1, Popover.MUTED)
	self.rows[#self.rows + 1] = row
	return row
end

function Methods:FillRow(row, line)
	local entry = line.entry
	row.entry = entry
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", self.area.list, "TOPLEFT", 0, -line.y)
	local color = entry.joined and GREEN or RED
	row.sign:SetText(entry.joined and "+" or "–")
	row.sign:SetTextColor(color[1], color[2], color[3])
	local detail = (entry.level and entry.level .. " " or "") .. (entry.rank or "")
	row.name:SetText(ns.ClassColored(entry.name, entry.class) .. "  |c" .. DETAIL .. detail .. "|r")
	row.how:SetText(How(entry))
	row.when:SetText(When(entry))
	row:Show()
end

-- Fills the rows in view.
function Methods:Render()
	local area = self.area
	local top, bottom = area.offset, area.offset + area.viewHeight
	local rows, titles = 0, 0
	for _, line in ipairs(self.lines) do
		if line.y + line.height > top and line.y < bottom then
			if line.entry then
				rows = rows + 1
				self:FillRow(self.rows[rows] or self:NewRow(), line)
			else
				titles = titles + 1
				area:Section(titles, line.title, line.y)
			end
		end
	end
	for index = rows + 1, #self.rows do
		self.rows[index]:Hide()
	end
	area:HideSections(titles + 1)
end

--- Reads the log again. Returns how high the list is: for the area's Fit or Size, which show it.
function Methods:Read()
	local guild = Log.Guild()
	local height
	self.lines, height = Lines(guild and guild.log or {})
	self.empty:SetText(#self.lines == 0 and EmptyText(guild) or "")
	return math.max(height, 2 * ROW)
end

--- The changelog in `area` (Popover.Scroll, or a popover). look = { width, how and when (where those columns
--- start), dress = function(row) for what is behind a row's texts }.
function LogList.New(area, look)
	local log = setmetatable({ area = area, look = look, lines = {}, rows = {} }, { __index = Methods })
	log.empty = Popover.Text(area.list, area.fonts.body)
	log.empty:SetPoint("TOPLEFT", area.list, "TOPLEFT", SIGN, -ROW / 2)
	log.empty:SetTextColor(1, 1, 1, Popover.DIM)
	-- Every scroll (and Fit ends in one) fills the rows in view.
	local ScrollTo = area.ScrollTo
	function area.ScrollTo(self, value)
		ScrollTo(self, value)
		log:Render()
	end
	return log
end

--- For tests: { empty, titles, rows = { { sign, name, how, when, frame } }, offset, range, scroll }, what shows.
function Methods:Shown()
	local area = self.area
	local out = { titles = {}, rows = {}, empty = self.empty:GetText() }
	out.offset, out.range, out.scroll = area.offset, area.range, area.scroll
	for _, title in ipairs(area.sections) do
		if title:IsShown() then
			out.titles[#out.titles + 1] = title:GetText()
		end
	end
	for _, row in ipairs(self.rows) do
		if row:IsShown() then
			out.rows[#out.rows + 1] = {
				sign = row.sign:GetText(),
				name = row.name:GetText(),
				how = row.how:GetText(),
				when = row.when:GetText(),
				frame = row,
			}
		end
	end
	return out
end
