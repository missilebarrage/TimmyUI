-- XP bar: your experience on a bar, with what goes with it, below the level cap:
--
--   This level: 57m                                                  Session: 4h 8m
--   [ Level 19            16,633 / 21,300 (4,667)             78.1% (90.4%) ]
--   Level-up in: 11m (23.6K XP/h)                Quests done: 12.3% · Rested: 0.0%
--
-- The bar fills purple with your XP, then orange with the XP of the quests in your log that are
-- done (ready to hand in), then blue with your rested XP. "(4,667)" is what the level still
-- needs; "(90.4%)" is where handing the done quests in would take you.
--
-- The session is since you logged in, kept over a /reload. XP/h is the XP gained in it over its
-- length (once it's a minute long), and "Level-up in" what the level still needs at that rate.
-- The time at this level comes from /played, asked once a login with its two chat lines kept
-- out of the chat windows, then counted on; a level-up starts it at 0.
--
-- Pointing at the orange part lists the done quests with their zones (the quest log's headings
-- above them) and their XP, most first, and all of it together. Clicks go through the bar to the
-- world, there too.
--
-- Hidden at the level cap and with XP gains switched off. While it's on, the game's own XP bar is
-- out of sight (its reputation bar isn't touched). Off until
-- switched on (/timmy > XP Bar); move it with /tui move or in Edit Mode.
local _, ns = ...
local L = ns.L
local Feed = ns.Feed
local Popover = ns.Popover

local XPBar = {}
ns.XPBar = XPBar

local BAR_HEIGHT = 20
local TEXT_SIZE = 11
local LINE = 13 -- a text line's height
local GAP = 3 -- between the bar and the text lines
local INSET = 6 -- the bar's texts from its ends
local HEIGHT = BAR_HEIGHT + 2 * (LINE + GAP)
local TICK = 1 -- seconds between updates of the times
local MIN_SESSION = 60 -- seconds of session before there's a rate
local MUTE_FOR = 10 -- seconds at most the chat windows go without /played's answer

-- Text colours (RRGGBB) and the bar's (r, g, b, a).
local LABEL, VALUE, QUEST_TEXT, RESTED_TEXT = "c8c8ae", "ffffff", "f0a040", "70a0e8"
local ZONE_TEXT = "999999" -- a done quest's zone, after its title in the tooltip
local QUEST_RGB = { 0.94, 0.63, 0.25 } -- QUEST_TEXT, for the tooltip
local LABEL_RGB = { 0.78, 0.78, 0.68 } -- LABEL
local XP_FILL = { 0.62, 0.40, 1, 1 }
local QUEST_FILL = { 0.88, 0.55, 0.09, 1 }
local RESTED_FILL = { 0.2, 0.4, 0.85, 0.75 }
local BACKGROUND = { 0, 0, 0, 0.45 }
local EDGE = { 0, 0, 0, 1 }
local DOT = " \194\183 " -- " · ": between the done quests and the rested XP, a quest and its zone

local anchor -- placed by xpBarX/xpBarY; the mover's box hangs on it, so it never hides
local panel -- the bar and its texts, shown below the cap
local font
local fills = {} -- xp, quest, rested: textures along the bar
local texts = {} -- topLeft, topRight, level, values, percent, bottomLeft, bottomRight
local questXP = 0 -- the done quests' XP, from the last look at the log
local doneQuests = {} -- and the quests: { title, zone, xp } each, most XP first
local questHover -- over the orange part: its tooltip
local scanQueued = false
local ticking, generation = false, 0
local asked = false -- /played asked this load
local muted -- the chat windows kept from /played's answer, until it comes
local ConcealAll -- the game's XP bar out of sight (its section, further down)

-- The bar's width (XP Bar > Width). The texts hang on it: above and below it at its corners, on it
-- at its ends and in its middle, so they keep there whatever its width.
local function Width()
	return ns.db.xpBarWidth
end

local function Plain(value, kind)
	if issecretvalue and issecretvalue(value) or type(value) ~= kind then
		return nil
	end
	return value
end

-- Your level, XP and the XP the level takes, or nil while the game won't say.
local function Experience()
	local level = Plain(UnitLevel("player"), "number")
	local xp = Plain(UnitXP("player"), "number")
	local max = Plain(UnitXPMax("player"), "number")
	if level and xp and max then
		return level, xp, max
	end
	return nil
end

-- Nothing to fill: the level cap, XP gains switched off.
local function NoXP(level, max)
	if IsXPUserDisabled and IsXPUserDisabled() == true then
		return true
	end
	local cap = GetMaxPlayerLevel and Plain(GetMaxPlayerLevel(), "number")
	return (cap ~= nil and level >= cap) or max <= 0
end

------------------------------------------------------------------------------
-- The session, the XP gained in it, and the time at this level

-- This login's session, in the saved variables so a /reload keeps it: { guid, start, gained,
-- level, xp, max (as last seen), played, playedAt, playedLevel (the time at that level, as of
-- playedAt) }. Times are GetTime()'s.
local function Session()
	return ns.db.xpSession
end

local function NewSession()
	local level, xp, max = Experience()
	ns.db.xpSession = {
		guid = Plain(UnitGUID("player"), "string"),
		start = GetTime(),
		gained = 0,
		level = level,
		xp = xp,
		max = max,
	}
end

-- Whether the saved session is this character's, from this run of the game (a /reload).
local function Continues(session)
	return type(session) == "table"
		and session.guid ~= nil
		and session.guid == Plain(UnitGUID("player"), "string")
		and session.start <= GetTime()
end

-- Counts the XP gained since the last look: on a level-up, what the old level still needed and
-- the new level's XP. A level read before it caught up with the XP (mid level-up) waits for the
-- next look.
local function Sample()
	local session = Session()
	local level, xp, max = Experience()
	if not (session and level) then
		return
	end
	if session.level and session.xp and session.max then
		if level > session.level then
			session.gained = session.gained + math.max(0, session.max - session.xp) + xp
		elseif level == session.level and xp >= session.xp then
			session.gained = session.gained + xp - session.xp
		else
			return
		end
	end
	session.level, session.xp, session.max = level, xp, max
end

--- XP an hour this session: 0 until it's a minute long with XP gained.
function XPBar.Rate()
	local session = Session()
	local elapsed = session and GetTime() - session.start or 0
	if elapsed < MIN_SESSION or session.gained <= 0 then
		return 0
	end
	return session.gained / elapsed * 3600
end

-- Seconds played at `level`, or nil until /played has said.
local function LevelTime(level)
	local session = Session()
	if session and session.played and session.playedLevel == level then
		return session.played + GetTime() - session.playedAt
	end
	return nil
end

local function Unmute()
	for _, frame in ipairs(muted or {}) do
		frame:RegisterEvent("TIME_PLAYED_MSG")
	end
	muted = nil
end

-- Asks /played (once a load), its answer kept from the chat windows, which print two lines.
-- Only while the bar shows: at the level cap it never asks.
local function AskPlayed()
	if asked or not RequestTimePlayed then
		return
	end
	asked = true
	muted = {}
	for index = 1, NUM_CHAT_WINDOWS or 10 do
		local frame = _G["ChatFrame" .. index]
		if type(frame) == "table" and frame.IsEventRegistered and frame:IsEventRegistered("TIME_PLAYED_MSG") then
			frame:UnregisterEvent("TIME_PLAYED_MSG")
			muted[#muted + 1] = frame
		end
	end
	RequestTimePlayed()
	C_Timer.After(MUTE_FOR, Unmute) -- no answer: the windows get the event back anyway
end

------------------------------------------------------------------------------
-- The done quests

-- The quests in your log that are done (ready to hand in): { title, zone, xp } each, most XP
-- first, and their XP together. A quest's zone is the quest log's heading above it (nil without
-- one). On WoW Forever the log lists the quests under a heading collapsed in the quest log too
-- (its map's quest log hides them itself), so they count.
local function DoneQuests()
	local log = C_QuestLog
	local list, total = {}, 0
	if not (log and log.GetNumQuestLogEntries and log.GetInfo and log.IsComplete and GetQuestLogRewardXP) then
		return list, total
	end
	local zone
	for index = 1, Plain(log.GetNumQuestLogEntries(), "number") or 0 do
		local info = log.GetInfo(index)
		if type(info) == "table" and info.isHeader then
			zone = Plain(info.title, "string")
			if zone == "" then
				zone = nil
			end
		else
			local id = type(info) == "table" and Plain(info.questID, "number")
			if id and id > 0 and log.IsComplete(id) == true then
				local xp = Plain(GetQuestLogRewardXP(id), "number") or 0
				total = total + xp
				local title = Plain(info.title, "string") or L.XP_QUEST_UNKNOWN:format(id)
				list[#list + 1] = { title = title, zone = zone, xp = xp }
			end
		end
	end
	table.sort(list, function(a, b)
		if a.xp ~= b.xp then
			return a.xp > b.xp
		end
		return a.title < b.title
	end)
	return list, total
end

------------------------------------------------------------------------------
-- Words and numbers

local function Color(hex, text)
	return "|cff" .. hex .. text .. "|r"
end

-- 16,633
local function Thousands(value)
	local digits = tostring(math.floor(value + 0.5))
	return (digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-- 23.6K (999.6 is 1.0K, not 1000)
local function Short(value)
	local rounded = math.floor(value + 0.5)
	if rounded >= 1e6 then
		return L.XP_MILLIONS:format(value / 1e6)
	elseif rounded >= 1e3 then
		return L.XP_THOUSANDS:format(value / 1e3)
	end
	return tostring(rounded)
end

-- 57m, 4h 8m, 2d 3h (whole minutes, down).
local function Duration(seconds)
	local minutes = math.floor(math.max(0, seconds) / 60)
	local hours = math.floor(minutes / 60)
	if hours >= 24 then
		return L.XP_DAYS:format(math.floor(hours / 24), hours % 24)
	elseif hours > 0 then
		return L.XP_HOURS:format(hours, minutes % 60)
	end
	return L.XP_MINUTES:format(minutes)
end

local function Percent(value)
	return L.XP_PERCENT:format(value)
end

-- "Label: value", the label in its colour.
local function Pair(label, value)
	return Color(LABEL, label) .. " " .. value
end

------------------------------------------------------------------------------
-- The frames

local function SetText(region, text)
	if region:GetText() ~= text then
		region:SetText(text)
	end
end

-- Fills the bar from `from` to `to` (shares of the level, kept to the bar) with `texture`.
local function Segment(texture, from, to)
	local pixel = Popover.Pixel(panel)
	local inside = Width() - 2 * pixel -- within the border
	from, to = math.max(0, math.min(1, from)), math.max(0, math.min(1, to))
	if texture.from == from and texture.to == to and texture.pixel == pixel and texture.inside == inside then
		return
	end
	texture.from, texture.to, texture.pixel, texture.inside = from, to, pixel, inside
	local width = inside * (to - from)
	if width < pixel then
		texture:Hide()
		return
	end
	local left = pixel + inside * from
	texture:ClearAllPoints()
	texture:SetPoint("TOPLEFT", texture:GetParent(), "TOPLEFT", left, -pixel)
	texture:SetPoint("BOTTOMLEFT", texture:GetParent(), "BOTTOMLEFT", left, pixel)
	texture:SetWidth(width)
	texture:Show()
end

-- The done quests with their zones and XP, most first, and all of it together (also as a share
-- of the level), for the orange part of the bar.
local function ShowQuests(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_TOP")
	GameTooltip:SetText(L.XP_QUESTS_READY)
	local r, g, b = QUEST_RGB[1], QUEST_RGB[2], QUEST_RGB[3]
	for _, quest in ipairs(doneQuests) do
		local left = quest.zone and quest.title .. Color(ZONE_TEXT, DOT .. quest.zone) or quest.title
		GameTooltip:AddDoubleLine(left, L.XP_QUEST_XP:format(Thousands(quest.xp)), 1, 1, 1, r, g, b)
	end
	local total = L.XP_QUEST_XP:format(Thousands(questXP))
	local _, _, max = Experience()
	if max and max > 0 then
		total = L.XP_QUESTS_SHARE:format(total, Percent(questXP / max * 100))
	end
	GameTooltip:AddDoubleLine(L.XP_QUESTS_TOTAL, total, LABEL_RGB[1], LABEL_RGB[2], LABEL_RGB[3], r, g, b)
	GameTooltip:Show()
end

local function StopTicking()
	ticking = false
	generation = generation + 1
end

local function StartTicking()
	if ticking then
		return
	end
	ticking = true
	generation = generation + 1
	local mine = generation
	local function Tick()
		if mine == generation then
			XPBar.Refresh()
			if mine == generation then
				C_Timer.After(TICK, Tick)
			end
		end
	end
	C_Timer.After(TICK, Tick)
end

--- Shows what the bar shows now (or hides it).
function XPBar.Refresh()
	if not panel then
		return
	end
	local level, xp, max = Experience()
	if not (ns.db.xpBar and level) or NoXP(level, max) then
		panel:Hide()
		StopTicking()
		return
	end
	panel:Show()
	StartTicking()
	ConcealAll() -- the game's XP bar stays out of sight, whatever brought it back
	local rested = Plain(GetXPExhaustion and GetXPExhaustion(), "number") or 0
	local done = xp + questXP
	Segment(fills.xp, 0, xp / max)
	Segment(fills.quest, xp / max, done / max)
	Segment(fills.rested, done / max, (done + rested) / max)
	questHover:SetShown(fills.quest:IsShown())

	SetText(texts.level, L.XP_LEVEL:format(level))
	SetText(texts.values, L.XP_VALUES:format(Thousands(xp), Thousands(max), Thousands(max - xp)))
	local percent = Percent(xp / max * 100)
	if questXP > 0 then
		percent = L.XP_PROJECTED:format(percent, Percent(done / max * 100))
	end
	SetText(texts.percent, percent)

	local session = Session()
	local levelTime = LevelTime(level)
	if not levelTime then
		AskPlayed() -- once a load, and only while the bar shows
	end
	SetText(texts.topLeft, Pair(L.XP_THIS_LEVEL, Color(VALUE, levelTime and Duration(levelTime) or L.XP_UNKNOWN)))
	local length = session and Duration(GetTime() - session.start) or L.XP_UNKNOWN
	SetText(texts.topRight, Pair(L.XP_SESSION, Color(VALUE, length)))
	local rate = XPBar.Rate()
	local eta = rate > 0 and Duration((max - xp) / rate * 3600) or L.XP_UNKNOWN
	SetText(texts.bottomLeft, Pair(L.XP_LEVEL_UP_IN, Color(VALUE, eta .. " " .. L.XP_RATE:format(Short(rate)))))
	SetText(
		texts.bottomRight,
		Pair(L.XP_QUESTS_DONE, Color(QUEST_TEXT, Percent(questXP / max * 100)))
			.. Color(LABEL, DOT)
			.. Pair(L.XP_RESTED, Color(RESTED_TEXT, Percent(rested / max * 100)))
	)
end

-- Looks at the quest log again on the next frame (its updates come in bursts).
local function QueueScan()
	if scanQueued then
		return
	end
	scanQueued = true
	C_Timer.After(0, function()
		scanQueued = false
		doneQuests, questXP = DoneQuests()
		XPBar.Refresh()
		-- A tooltip showing follows the log.
		if questHover:IsShown() and GameTooltip:IsShown() and GameTooltip:GetOwner() == questHover then
			ShowQuests(questHover)
		end
	end)
end

local function ApplyFont()
	if font then
		ns.Fonts.Set(font, TEXT_SIZE, "OUTLINE")
	end
end

local function NewText(parent, point, relativeTo, relativePoint, x, y, justify)
	local text = parent:CreateFontString(nil, "OVERLAY")
	text:SetFontObject(font)
	text:SetPoint(point, relativeTo, relativePoint, x, y)
	text:SetJustifyH(justify)
	text:SetWordWrap(false)
	return text
end

local function Fill(color, sublevel)
	local texture = panel:CreateTexture(nil, "ARTWORK", nil, sublevel)
	texture:SetColorTexture(color[1], color[2], color[3], color[4])
	texture:Hide()
	return texture
end

local function Create()
	font = CreateFont("TimmyUIXPBarFont")
	ApplyFont()
	anchor = CreateFrame("Frame", "TimmyUIXPBar", UIParent)
	anchor:SetFrameStrata("LOW")
	anchor:SetSize(Width(), HEIGHT)
	anchor:SetMovable(true)
	anchor:SetClampedToScreen(true)
	anchor:SetDontSavePosition(true)
	Feed.PlaceFrame(anchor, "xpBarX", "xpBarY")

	-- The bar, in the middle; the mouse goes through it all.
	panel = CreateFrame("Frame", nil, anchor)
	panel:SetSize(Width(), BAR_HEIGHT)
	panel:SetPoint("CENTER", anchor, "CENTER", 0, 0)
	Popover.Fill(panel, BACKGROUND)
	Popover.Border(panel, EDGE)
	fills.xp = Fill(XP_FILL, 1)
	fills.quest = Fill(QUEST_FILL, 2)
	fills.rested = Fill(RESTED_FILL, 3)
	-- Over the orange part: pointing at it lists the done quests; clicks still go through.
	questHover = CreateFrame("Frame", nil, panel)
	questHover:SetAllPoints(fills.quest)
	questHover:SetMouseMotionEnabled(true)
	questHover:SetMouseClickEnabled(false)
	questHover:SetScript("OnEnter", ShowQuests)
	questHover:SetScript("OnLeave", GameTooltip_Hide)
	questHover:Hide()

	texts.level = NewText(panel, "LEFT", panel, "LEFT", INSET, 0, "LEFT")
	texts.values = NewText(panel, "CENTER", panel, "CENTER", 0, 0, "CENTER")
	texts.percent = NewText(panel, "RIGHT", panel, "RIGHT", -INSET, 0, "RIGHT")
	texts.topLeft = NewText(panel, "BOTTOMLEFT", panel, "TOPLEFT", 0, GAP, "LEFT")
	texts.topRight = NewText(panel, "BOTTOMRIGHT", panel, "TOPRIGHT", 0, GAP, "RIGHT")
	texts.bottomLeft = NewText(panel, "TOPLEFT", panel, "BOTTOMLEFT", 0, -GAP, "LEFT")
	texts.bottomRight = NewText(panel, "TOPRIGHT", panel, "BOTTOMRIGHT", 0, -GAP, "RIGHT")
	panel:Hide()

	ns.Mover.Add({
		target = anchor,
		label = L.XP_MOVER,
		xKey = "xpBarX",
		yKey = "xpBarY",
		layout = function(box)
			box:SetSize(Width() + 8, HEIGHT + 8)
			box:ClearAllPoints()
			box:SetPoint("CENTER", anchor, "CENTER", 0, 0)
		end,
		enabled = function()
			return ns.db.xpBar
		end,
	})
	ns.Mover.Update()
end

------------------------------------------------------------------------------
-- The game's own XP bar, out of sight while this one is on

-- The game's status bars (Blizzard_StatusTrackingBar) sit in two holders, Edit Mode's Status
-- Tracking Bars 1 and 2, each showing one bar: the XP bar, the reputation bar of the faction you
-- watch... While TimmyUI's XP bar is on, the holder whose XP bar shows turns see-through and lets
-- the mouse by (no XP text or rested tooltip from a bar you can't see); in Edit Mode it shows, to
-- be placed. It isn't hidden: the game waits for a bar's animations to end before it swaps bars,
-- and a hidden bar's never end, so a reputation bar you start watching would never come.
--
-- It goes by whether the game's XP bar shows, and follows it the moment it does or stops (hooks
-- on its Show and Hide), the holders' Edit Mode changes and their new dividers. As TimmyUI's bar
-- refreshes (every second while it shows) it looks again, so nothing can bring the game's back
-- for longer than that. (On a fresh start of the game it did come back until this looked again.)
-- Hooks after the game's own code (hooksecurefunc), and only alpha and the mouse: none of the
-- game's code runs as TimmyUI's.
local EXPERIENCE -- the game's number for its XP bar (StatusTrackingBarInfo.BarsEnum)
local touched = {} -- the holders made see-through at some point: set back when they shouldn't be

local function Holders()
	local manager = StatusTrackingBarManager
	return manager and type(manager.barContainers) == "table" and manager.barContainers or {}
end

-- The game's XP bar in `holder` (each holder has one of each kind of bar).
local function XPBarOf(holder)
	local bar = type(holder.bars) == "table" and holder.bars[EXPERIENCE]
	return type(bar) == "table" and bar or nil
end

-- `holder` see-through while its XP bar shows and TimmyUI's is on (not in Edit Mode); as it was
-- otherwise. Its divider ticks too: they come and go with the layout.
local function Conceal(holder)
	local bar = XPBarOf(holder)
	local hide = ns.db.xpBar == true and bar ~= nil and bar:IsShown() and not holder.isInEditMode
	if not (hide or touched[holder]) then
		return
	end
	touched[holder] = true
	local alpha = hide and 0 or 1
	if holder.BarFrameTexture then
		holder.BarFrameTexture:SetAlpha(alpha)
	end
	local dividers = holder.HorizontalDividersPool
	if dividers and dividers.EnumerateActive then
		for divider in dividers:EnumerateActive() do
			divider:SetAlpha(alpha)
		end
	end
	if bar then
		bar:SetAlpha(alpha)
		bar:EnableMouse(not hide)
		if bar.ExhaustionTick then
			bar.ExhaustionTick:EnableMouse(not hide)
		end
	end
end

function ConcealAll()
	for _, holder in ipairs(Holders()) do
		Conceal(holder)
	end
end

-- Follows each holder's XP bar as it shows and hides, the holder entering and leaving Edit Mode
-- (UpdateShownState), and its dividers laid out again.
local function HookGameBar()
	local info = StatusTrackingBarInfo
	EXPERIENCE = info and info.BarsEnum and info.BarsEnum.Experience
	if not EXPERIENCE then
		return
	end
	for _, holder in ipairs(Holders()) do
		for _, method in ipairs({ "UpdateShownState", "UpdateDividers" }) do
			if type(holder[method]) == "function" then
				hooksecurefunc(holder, method, Conceal)
			end
		end
		local bar = XPBarOf(holder)
		if bar then
			for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
				hooksecurefunc(bar, method, function()
					Conceal(holder)
				end)
			end
		end
	end
	ConcealAll()
end

-- A new width: the frames and the fills along the bar follow it (the mover lays out its box again
-- after every setting change).
local function ApplyWidth()
	anchor:SetSize(Width(), HEIGHT)
	panel:SetSize(Width(), BAR_HEIGHT)
	XPBar.Refresh()
end

function XPBar.ResetPosition()
	Feed.ResetFramePosition(anchor, "xpBarX", "xpBarY")
end

--- For tests: the frames (anchor, panel, fills, texts).
function XPBar.Frames()
	return { anchor = anchor, panel = panel, fills = fills, texts = texts, questHover = questHover }
end

function XPBar.Init()
	Create()
	HookGameBar()
	-- A login starts a session; a /reload (or a loading screen) goes on with it.
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", function(isInitialLogin)
		if isInitialLogin == true or not Continues(Session()) then
			NewSession()
		end
		Sample()
		ApplyFont()
		QueueScan()
		XPBar.Refresh()
	end)
	ns.RegisterEvent("PLAYER_XP_UPDATE", function()
		Sample()
		XPBar.Refresh()
	end, "player")
	-- UnitLevel can still say the old level while this runs: the level comes with the event.
	ns.RegisterEvent("PLAYER_LEVEL_UP", function(level)
		level = Plain(level, "number")
		local session = Session()
		if session and level then
			session.played, session.playedAt, session.playedLevel = 0, GetTime(), level
		end
		Sample()
		QueueScan() -- the quests' XP changes with your level
	end)
	-- /played's answer, yours or TimmyUI's: the time at this level.
	ns.RegisterEvent("TIME_PLAYED_MSG", function(_, levelTime)
		levelTime = Plain(levelTime, "number")
		local session = Session()
		local level = Experience()
		if levelTime and session and level then
			session.played, session.playedAt, session.playedLevel = levelTime, GetTime(), level
		end
		if muted then
			C_Timer.After(0, Unmute) -- once every frame has had this answer
		end
		XPBar.Refresh()
	end)
	ns.RegisterEvent("QUEST_LOG_UPDATE", QueueScan)
	for _, event in ipairs({ "UPDATE_EXHAUSTION", "PLAYER_UPDATE_RESTING", "ENABLE_XP_GAIN", "DISABLE_XP_GAIN" }) do
		ns.RegisterEvent(event, XPBar.Refresh)
	end
	ns.On("SETTING_CHANGED", function(key)
		if key == "xpBar" then
			XPBar.Refresh()
			ConcealAll()
		elseif key == "xpBarX" or key == "xpBarY" then
			Feed.PlaceFrame(anchor, "xpBarX", "xpBarY")
		elseif key == "xpBarWidth" then
			ApplyWidth()
		elseif key == "font" then
			ApplyFont()
		end
	end)
end
