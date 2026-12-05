-- Misc > Daily reset countdown: chat lines before the daily reset, 1 hour before it, then 30, 10,
-- 5 and 1 minute before, and when it happens ("Daily reset in 10 minutes."). Off until switched
-- on (/timmy > Misc), where Next reset > Show says when the next one is.
--
-- The time comes from the game's own reset timer (C_DateAndTime.GetSecondsUntilDailyReset), so it
-- is right on any realm and across daylight saving time (10 AM Eastern Standard Time on US
-- realms). The timer is read once a second; when it starts over, the reset has happened. A line
-- due during a fight comes when the fight ends, with the time left then (an addon's chat line
-- printed during a fight can make the chat window's own code fail).
local _, ns = ...
local L = ns.L

local DailyReset = {}
ns.DailyReset = DailyReset

local MARKS = { 3600, 1800, 600, 300, 60 } -- seconds before the reset that get a line
local TICK = 1 -- seconds between looks at the timer
local RESTART = 3600 -- the timer jumping up by more than this: it started over (the reset)
local NEAR = 30 -- seconds before the reset within which the last look was, for "now"

local last -- seconds left at the last look; nil before the first
local generation = 0 -- the current chain of looks (switching off and on starts a new one)
local heldMark, heldReset = false, false -- lines that came due during a fight

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- Seconds until the daily reset, or nil when the game doesn't say.
function DailyReset.SecondsLeft()
	local get = C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset or GetQuestResetTime
	if type(get) ~= "function" then
		return nil
	end
	local ok, seconds = pcall(get)
	if ok and type(seconds) == "number" and not Secret(seconds) and seconds >= 0 and seconds <= 2 * 86400 then
		return seconds
	end
	return nil
end

-- The line for `seconds` before the reset, in whole minutes rounded up: "Daily reset in 1 hour.",
-- "... in 30 minutes.", "... in 1 minute.".
local function Line(seconds)
	local minutes = math.max(1, math.ceil(seconds / 60))
	if minutes >= 60 then
		return L.DAILY_RESET_HOUR
	elseif minutes == 1 then
		return L.DAILY_RESET_MINUTE
	end
	return L.DAILY_RESET_MINUTES:format(minutes)
end

-- Says the line for `seconds` left, or (nil) that the reset is now; during a fight, when it ends.
local function Say(seconds)
	if InCombatLockdown() then
		if seconds then
			heldMark = true
		else
			heldReset = true
		end
		return
	end
	ns.Print(seconds and Line(seconds) or L.DAILY_RESET_NOW)
end

local function OnCombatEnd()
	local mark, reset = heldMark, heldReset
	heldMark, heldReset = false, false
	if reset then
		ns.Print(L.DAILY_RESET_NOW)
	elseif mark then
		local left = DailyReset.SecondsLeft()
		if left and left > 0 and left <= MARKS[1] then
			ns.Print(Line(left))
		end
	end
end

-- One look at the timer: a line when it passed one of the marks, or started over just after
-- reaching the reset (a jump from far before it, such as after a long loading screen, says
-- nothing).
local function Look()
	local left = DailyReset.SecondsLeft()
	local before = last
	last = left
	if not (left and before) then
		return
	end
	if left > before + RESTART then
		if before <= NEAR then
			Say(nil)
		end
		return
	end
	for _, mark in ipairs(MARKS) do
		if before > mark and left <= mark then
			Say(left)
			return
		end
	end
end

local function On()
	return ns.db.dailyReset == true
end

-- Starts looking at the timer once a second (a new chain; an older one stops at its next look).
local function Start()
	generation = generation + 1
	local mine = generation
	last = nil
	local function Next()
		if mine ~= generation or not On() then
			return
		end
		Look()
		C_Timer.After(TICK, Next)
	end
	Next()
end

local function Duration(seconds)
	local hours, minutes = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)
	if hours > 0 then
		return L.DAILY_RESET_HOURS_MINUTES:format(hours, minutes)
	elseif minutes > 0 then
		return L.DAILY_RESET_ONLY_MINUTES:format(minutes)
	end
	return L.DAILY_RESET_SECONDS:format(seconds)
end

-- The local clock at `when` (time()), as the game's clock shows it (24-hour or with AM/PM).
local function Clock(when)
	local ok, military = pcall(GetCVarBool, "timeMgrUseMilitaryTime")
	if ok and military then
		return date("%H:%M", when)
	end
	return (date("%I:%M %p", when):gsub("^0", ""))
end

-- Next reset > Show: how long until the next reset, and at what time.
function DailyReset.ShowNext()
	local left = DailyReset.SecondsLeft()
	if not left then
		ns.Print(L.DAILY_RESET_UNKNOWN)
		return
	end
	ns.Print(L.DAILY_RESET_NEXT:format(Duration(left), Clock(time() + left)))
end

function DailyReset.Init()
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", OnCombatEnd)
	ns.On("SETTING_CHANGED", function(key)
		if key == "dailyReset" then
			heldMark, heldReset = false, false
			Start()
		end
	end)
	Start()
end
