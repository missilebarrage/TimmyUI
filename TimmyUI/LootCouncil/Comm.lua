-- Loot council messages between the TimmyUIs of a raid (or a party): over the game's hidden addon channel,
-- one self-contained message each (at most 255 characters: never parts that all have to arrive). The game
-- allows an addon about 10 messages at once, then one a second, and none during a boss fight (it answers
-- "lockdown"): messages wait in a queue for their turn, through a lockdown too (up to 15 minutes). Long
-- lists that catch someone up give way to everything else (Comm.Idle).
--
-- A message: protocol version, kind, the sender's GUID, then the kind's fields, tab-separated. The GUID says
-- who sent it (Forever's names are "First Surname", realmless): it must be a member of your group, the one
-- the game names as the sender. Your own messages come back from the game: they are left out, as the code
-- that sends one has already done what it says.
--
-- Comm.Say is for chat that everyone reads (a raid warning): it waits out a boss fight too.
local _, ns = ...

local Comm = {}
ns.LootComm = Comm

local PREFIX = "TimmyUILC"
Comm.VERSION = 1
local SEP = "\t"
local MAX = 255
local BURST, REFILL = 9, 0.9 -- a hair under the game's 10 messages, and its 1 a second
local HOLD = 15 * 60 -- seconds a message waits through a lockdown at most
local RETRY = 2 -- seconds between tries meanwhile
local TRIES = 10 -- for any other failure

-- Answers of C_ChatInfo.SendAddonMessage (Enum.SendAddonMessageResult).
local RESULT = Enum and Enum.SendAddonMessageResult or {}
local SENT, THROTTLED = RESULT.Success or 0, RESULT.AddonMessageThrottle or 3
local CHANNEL_THROTTLE, LOCKDOWN = RESULT.ChannelThrottle or 8, RESULT.AddOnMessageLockdown or 11
local DROP = {
	[RESULT.InvalidPrefix or 1] = true,
	[RESULT.InvalidMessage or 2] = true,
	[RESULT.InvalidChatType or 4] = true,
	[RESULT.NotInGroup or 5] = true,
}

local queue = {} -- what to send: { text, queued, tries }
local idle = {} -- functions that send something, for when nothing else waits
local making = false -- one of them runs
local tokens, filled = BURST, nil
local waiting = false -- a Pump is due
local handlers = {}

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- `value` when it is readable and of type `kind`.
local function Plain(value, kind)
	if Secret(value) or type(value) ~= kind then
		return nil
	end
	return value
end
Comm.Plain = Plain

local function Channel()
	if IsInRaid() then
		return "RAID"
	elseif IsInGroup() then
		return "PARTY"
	end
end

--- `text` fit for a field: no tabs or line breaks.
function Comm.Field(text)
	return (tostring(text or ""):gsub("[\t\r\n]", " "))
end

--- Your GUID, or nil while the game doesn't say.
function Comm.Me()
	return Plain(UnitGUID("player"), "string")
end

local function Refill()
	local now = GetTime()
	tokens = math.min(BURST, tokens + (now - (filled or now)) * REFILL)
	filled = now
end

local Pump

local function Later(seconds)
	if not waiting then
		waiting = true
		C_Timer.After(seconds, function()
			waiting = false
			Pump()
		end)
	end
end

-- Tries to send the first message waiting. Returns whether to go on with the next one.
local function SendFirst()
	local entry = queue[1]
	tokens = tokens - 1
	local ok, result = pcall(C_ChatInfo.SendAddonMessage, PREFIX, entry.text, Channel())
	result = ok and (result == nil and SENT or result) or -1
	if result == SENT or result == CHANNEL_THROTTLE or DROP[result] then
		table.remove(queue, 1) -- sent (ChannelThrottle may deliver yet: never twice)
		return true
	elseif result == THROTTLED then
		tokens = 0
		return true
	end
	entry.tries = entry.tries + (result == LOCKDOWN and 0 or 1)
	if entry.tries >= TRIES or (result == LOCKDOWN and GetTime() - entry.queued > HOLD) then
		table.remove(queue, 1)
		return true
	end
	Later(RETRY)
	return false
end

-- Sends what the allowance lets through; the rest waits. With nothing waiting, the next idle function makes
-- something to send.
function Pump()
	while #queue > 0 or #idle > 0 do
		if not Channel() then
			queue, idle = {}, {} -- out of the group: nobody to tell
			return
		end
		Refill()
		if tokens < 1 then
			Later((1 - tokens) / REFILL)
			return
		end
		if #queue == 0 then
			making = true
			securecallfunction(table.remove(idle, 1))
			making = false
		elseif not SendFirst() then
			return
		end
	end
end

--- Sends a message of `kind` with fields `...` to the group. Returns whether it fits (it goes in turn).
function Comm.Send(kind, ...)
	local me = Comm.Me()
	if not (me and Channel()) then
		return false
	end
	local fields = { Comm.VERSION, kind, me }
	for index = 1, select("#", ...) do
		fields[#fields + 1] = Comm.Field((select(index, ...)))
	end
	local text = table.concat(fields, SEP)
	if #text > MAX then
		return false
	end
	queue[#queue + 1] = { text = text, queued = GetTime(), tries = 0 }
	if not making then
		Pump()
	end
	return true
end

--- Runs `fn`, which sends something (or nothing any more), once nothing else waits: for long lists that
--- nobody is waiting for, so that they don't hold up what happens now. In the order given.
function Comm.Idle(fn)
	idle[#idle + 1] = fn
	if not making then
		Pump()
	end
end

--- How long a message of `kind` with fields `...` would be (the limit: Comm.MAX).
function Comm.Length(kind, ...)
	local length = #tostring(Comm.VERSION) + #kind + #(Comm.Me() or "") + 2
	for index = 1, select("#", ...) do
		length = length + 1 + #Comm.Field((select(index, ...)))
	end
	return length
end
Comm.MAX = MAX

--- Messages waiting their turn (without the idle ones).
function Comm.Pending()
	return #queue
end

------------------------------------------------------------------------------
-- Chat

local lines = {} -- what waits to be said
local speaking = false -- another try is due

-- Whether to stay quiet now: in a boss fight, or while the game keeps addons from chatting.
local function Quiet()
	return (IsEncounterInProgress ~= nil and Plain(IsEncounterInProgress(), "boolean") == true)
		or (C_ChatInfo.InChatMessagingLockdown ~= nil and C_ChatInfo.InChatMessagingLockdown() == true)
end

-- Says what waits; what can't be said yet, a moment later.
local function Speak()
	while #lines > 0 do
		if Quiet() then
			if not speaking then
				speaking = true
				C_Timer.After(RETRY, function()
					speaking = false
					Speak()
				end)
			end
			return
		end
		local text, channel = table.remove(lines, 1)()
		if text then
			pcall(C_ChatInfo.SendChatMessage, text, channel)
		end
	end
end

--- Says in chat what `line()` gives: text and channel ("RAID_WARNING"...), or nothing. Asked when it can be
--- said: a boss fight holds it back until it's over.
function Comm.Say(line)
	lines[#lines + 1] = line
	Speak()
end

------------------------------------------------------------------------------
-- Who is who

--- Calls `fn(member, ...)` for each message of `kind` from another member of the group (member = Comm.Member).
function Comm.On(kind, fn)
	handlers[kind] = fn
end

-- WoW Forever: names are a first name and a surname, unique in the region.
local function Regional()
	if not RegionalUniqueNamesEnabled then
		return false
	end
	local ok, enabled = pcall(RegionalUniqueNamesEnabled)
	return ok and enabled == true
end
Comm.Regional = Regional

-- A group member's name as the game shows it: with the surname on Forever ("Tim Ashvale").
local function FullName(unit)
	local name, second = UnitName(unit)
	name, second = Plain(name, "string"), Plain(second, "string")
	if name and second and second ~= "" and Regional() then
		return name .. " " .. second
	end
	return name
end

-- The group's units: raid1..40, or player and party1..4.
local function Units()
	local units = {}
	if IsInRaid() then
		for index = 1, 40 do
			units[#units + 1] = "raid" .. index
		end
	else
		units[1] = "player"
		for index = 1, 4 do
			units[#units + 1] = "party" .. index
		end
	end
	return units
end

local function Describe(guid, unit)
	return {
		guid = guid,
		unit = unit,
		name = FullName(unit) or "?",
		class = Plain(select(2, UnitClass(unit)), "string"),
	}
end

--- The group member with GUID `guid`: { guid, unit, name, class }, or nil.
function Comm.Member(guid)
	if type(guid) ~= "string" or guid == "" then
		return nil
	end
	for _, unit in ipairs(Units()) do
		if Plain(UnitGUID(unit), "string") == guid then
			return Describe(guid, unit)
		end
	end
	return nil
end

--- The group's members, as Comm.Member gives them.
function Comm.Members()
	local list = {}
	for _, unit in ipairs(Units()) do
		local guid = Plain(UnitGUID(unit), "string")
		if guid then
			list[#list + 1] = Describe(guid, unit)
		end
	end
	return list
end

-- Whether the game's `sender` is `member` (their first names alike; unknown: yes).
local function SentBy(sender, member)
	local first = Plain(sender, "string") and sender:match("^[^%s%-]+")
	local name = Plain(UnitName(member.unit), "string")
	local own = name and name:match("^[^%s%-]+")
	return not (first and own) or first:lower() == own:lower()
end

local function Receive(prefix, text, _, sender)
	if prefix ~= PREFIX or not Plain(text, "string") then
		return
	end
	local fields = {}
	for field in (text .. SEP):gmatch("(.-)" .. SEP) do
		fields[#fields + 1] = field
	end
	local version, kind, guid = tonumber(fields[1]), fields[2], fields[3]
	if version ~= Comm.VERSION or not handlers[kind] or guid == Comm.Me() then
		return
	end
	local member = Comm.Member(guid)
	if not (member and SentBy(sender, member)) then
		return
	end
	handlers[kind](member, unpack(fields, 4))
end

function Comm.Init()
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
		C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
	end
	ns.RegisterEvent("CHAT_MSG_ADDON", Receive)
	-- A lockdown or a fight is over: what waited goes.
	ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", function()
		C_Timer.After(0.5, Pump)
	end)
	ns.RegisterEvent("ENCOUNTER_END", function()
		C_Timer.After(1, Pump)
	end)
end
