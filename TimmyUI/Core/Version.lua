-- Newer versions. Each copy of Grey Tools says its version over the game's hidden addon channel: to the guild
-- once you're in the game (after logging in or a /reload), and to your group as you join one. Hearing of a newer
-- release it says so in chat, once for each newer version in a play session (General > Newer version warning),
-- a few seconds later: by then every answer has come, and it names the newest.
-- One with a release that hears an older version answers on the same channel a moment later, unless another
-- answered first (and each player at most once a minute), so that whoever comes online late hears of it too.
-- Only releases ("0.1.21", "v0.1.21") are newer versions: a test or development build ("0.1.21-dev") says its
-- version but never answers, nor makes anyone else's warning.
--
-- /grey version asks your group which version each has ("2\t?"); every copy since 0.1.22 answers a moment
-- later with its version and who it is ("2\t0.1.22\t<GUID>", taken only from that player). The answers show in
-- a window (Core/VersionWindow.lua) as they come. 0.1.21 knows no such question, so for those who don't answer
-- the version they told the group as they joined it or logged in is used, where it's clear whose it was.
local _, ns = ...
local L = ns.L

local Version = {}
ns.Version = Version

local PREFIX = "GreyTools"
local PROTOCOL = "1"
local QUESTION = "2" -- /grey version's question and its answers (0.1.21 leaves both alone)
local SETTLE = 10 -- seconds after logging in before telling the guild: the game knows your guild late
local JOINED = 2 -- seconds after joining a group
local WAIT, SPREAD = 2, 6 -- an answer waits 2 to 8 seconds, for another to come first
local AGAIN = 60 -- seconds at least between two answers to a player
local GATHER = 10 -- seconds from the first newer version heard to the chat line
local COLLECT = 4 -- seconds /grey version waits for the answers
local SOON, LATER = 0.5, 2.5 -- an answer to it comes 0.5 to 3 seconds later, not all at once
local QUIET = 3 -- seconds at least between two answers to one asker

local own, ownText -- your version: its numbers, and as shown ("0.1.21", or "0.1.21-dev")
local release = false -- yours is a release
local warned -- the numbers of the newest version you were told of
local pending -- the newest version heard, to tell you of in a moment
local waiting = {} -- [channel] = true while an answer waits
local answered = {} -- [player] = GetTime() they were last answered (by you, or another before you)
local wasInGroup = false
local toldGroup = false -- your group has heard your version since you joined it
local latest -- the newest release heard from anyone, or yours
local said = {} -- [first name, lower case] = the version a group member told the group (no more to go on)
local answers = {} -- [GUID] = version: the answers to your last question
local asking = false -- your question waits for its answers
local state -- how the last question went: "asking", "done", "solo" (no group to ask) or "blocked"
local asked = {} -- [asker] = GetTime() you last answered their question

--- Version `text`'s numbers ({ major, minor, patch }) and whether it is a release, or nil: not a version.
function Version.Parse(text)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then
		return nil
	end
	local major, minor, patch, rest = text:match("^v?(%d+)%.(%d+)%.(%d+)(.*)$")
	if not major then
		return nil
	end
	return { tonumber(major), tonumber(minor), tonumber(patch) }, rest == ""
end

-- Whether version numbers `a` come after `b`.
local function Newer(a, b)
	for index = 1, 3 do
		if a[index] ~= b[index] then
			return a[index] > b[index]
		end
	end
	return false
end

local function Text(numbers)
	return ("%d.%d.%d"):format(numbers[1], numbers[2], numbers[3])
end

local function Plain(value)
	if type(value) == "string" and not (issecretvalue and issecretvalue(value)) then
		return value
	end
end

-- A name's first part, in lower case: "wren" of "Wren Holt" and of "Wren-Realm".
local function First(name)
	local first = Plain(name) and name:match("^[^%s%-]+")
	return first and first:lower()
end

-- Sends `text` to `channel`; whether the game took it.
local function SendText(channel, text)
	if not (channel and C_ChatInfo and C_ChatInfo.SendAddonMessage) then
		return false
	end
	local ok, result = pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, channel)
	local success = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.Success or 0
	return ok and (result == nil or result == true or result == success)
end

local function Send(channel)
	if own then
		SendText(channel, PROTOCOL .. "\t" .. ownText)
	end
end

local function Group()
	if IsInRaid() then
		return "RAID"
	elseif IsInGroup() then
		return "PARTY"
	end
end

local function TellGroup()
	if not toldGroup and Group() then
		toldGroup = true
		Send(Group())
	end
end

local function Announce()
	if IsInGuild and IsInGuild() then
		Send("GUILD")
	end
	TellGroup()
end

-- `player` on `channel` has an older version: yours, a moment later, unless someone else says it first.
local function Answer(channel, player)
	local now = GetTime()
	if not release or (answered[player] and now - answered[player] < AGAIN) then
		return
	end
	answered[player] = now
	if waiting[channel] then
		return -- one answer for all who ask meanwhile
	end
	waiting[channel] = true
	C_Timer.After(WAIT + math.random() * SPREAD, function()
		if waiting[channel] then
			waiting[channel] = nil
			Send(channel)
		end
	end)
end

local function Tell()
	local newest = pending
	pending = nil
	if ns.db.versionWarning and not (warned and not Newer(newest, warned)) then
		warned = newest
		ns.Print(L.VERSION_NEWER:format(Text(newest), ownText))
	end
end

local function Warn(theirs)
	if not (latest and not Newer(theirs, latest)) then
		latest = theirs
	end
	if not pending then
		pending = theirs
		C_Timer.After(GATHER, Tell)
	elseif Newer(theirs, pending) then
		pending = theirs
	end
end

-- Your group's members, you too: { guid, name, class } each.
local function Members()
	local Comm = ns.LootComm
	if Comm and Comm.Members then
		return Comm.Members()
	end
	return { { guid = Plain(UnitGUID("player")), name = Plain(UnitName("player")) or "?" } }
end

local function Member(guid)
	local Comm = ns.LootComm
	return Comm and Comm.Member and Comm.Member(guid) or nil
end

-- A question or an answer of /grey version's, from `sender`.
local function Question(rest, channel, sender)
	local me = Plain(UnitGUID("player"))
	if rest == "?" then
		local now = GetTime()
		if
			not (own and me and sender)
			or channel == "GUILD"
			or (asking and First(sender) == First(UnitName("player")))
		then
			return -- nothing to say, a question to the guild, or your own
		elseif asked[sender] and now - asked[sender] < QUIET then
			return
		end
		asked[sender] = now
		C_Timer.After(SOON + math.random() * LATER, function()
			SendText(channel, QUESTION .. "\t" .. ownText .. "\t" .. me)
		end)
		return
	end
	local version, guid = rest:match("^([^\t]+)\t([^\t]+)$")
	local member = guid and Member(guid)
	if not (member and First(member.name) == First(sender)) then
		return -- not from the one it names
	end
	if asking then
		answers[guid] = version
		ns.Fire("VERSIONS_CHANGED")
	end
	local theirs, isRelease = Version.Parse(version)
	if theirs and isRelease and own and Newer(theirs, own) then
		Warn(theirs)
	end
end

local function Heard(prefix, text, channel, sender)
	if prefix ~= PREFIX or type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then
		return
	end
	local protocol, version = text:match("^(%d+)\t(.+)$")
	sender = Plain(sender)
	if protocol == QUESTION then
		return Question(version, channel, sender)
	end
	local theirs, isRelease = Version.Parse(version)
	if protocol ~= PROTOCOL or not (theirs and own) then
		return
	end
	if channel ~= "GUILD" and First(sender) then
		said[First(sender)] = version
	end
	if isRelease and not (latest and not Newer(theirs, latest)) then
		latest = theirs
	end
	if isRelease and Newer(theirs, own) then
		Warn(theirs)
	end
	if Newer(own, theirs) then
		Answer(channel, sender or channel)
	elseif isRelease then
		waiting[channel] = nil -- someone said as much as you would have
	end
end

--- Your group as your last question found it: { state, answered, total, rows = { { name, class, version,
--- kind } } }. Kinds, as the rows come: "older" (the oldest first), "newest", "test" (test builds), "silent" (no
--- answer, or none yet while asking).
function Version.Results()
	local members, shared = Members(), {}
	for _, member in ipairs(members) do
		local first = First(member.name) or ""
		shared[first] = (shared[first] or 0) + 1
	end
	local me = Plain(UnitGUID("player"))
	local rows, replied = {}, 0
	for _, member in ipairs(members) do
		local first = First(member.name) or ""
		local version = answers[member.guid] or (member.guid == me and ownText) or (shared[first] == 1 and said[first])
		local numbers, isRelease = Version.Parse(version)
		local kind = "silent"
		if numbers then
			replied = replied + 1
			kind = not isRelease and "test" or (latest and Newer(latest, numbers) and "older") or "newest"
		end
		rows[#rows + 1] = { name = member.name, class = member.class, version = numbers and version, kind = kind }
	end
	local rank = { older = 1, newest = 2, test = 3, silent = 4 }
	table.sort(rows, function(a, b)
		if a.kind ~= b.kind then
			return rank[a.kind] < rank[b.kind]
		elseif a.version and b.version and a.version ~= b.version then
			local first, second = Version.Parse(a.version), Version.Parse(b.version)
			return Newer(second, first) -- the oldest first
		end
		return (a.name or "") < (b.name or "")
	end)
	return { state = state, answered = replied, total = #members, rows = rows }
end

--- Asks your group which version each has; the answers come in over a few seconds (VERSIONS_CHANGED).
function Version.Ask()
	local channel = Group()
	if asking then
		return
	elseif not channel then
		state = "solo"
	elseif SendText(channel, QUESTION .. "\t?") then
		state, asking, answers = "asking", true, {}
		C_Timer.After(COLLECT, function()
			state, asking = "done", false
			ns.Fire("VERSIONS_CHANGED")
		end)
	else
		state = "blocked"
	end
	ns.Fire("VERSIONS_CHANGED")
end

function Version.Init()
	own, release = Version.Parse(ns.VERSION)
	ownText = own and (release and Text(own) or ns.VERSION) or nil
	latest = release and own or nil
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
		C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
	end
	ns.RegisterEvent("CHAT_MSG_ADDON", Heard)
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", function(login, reload)
		if login or reload then
			C_Timer.After(SETTLE, Announce)
		end
	end)
	ns.RegisterEvent("GROUP_ROSTER_UPDATE", function()
		local inGroup = IsInGroup()
		if inGroup and not wasInGroup then
			C_Timer.After(JOINED, TellGroup)
		elseif not inGroup then
			toldGroup = false
		end
		wasInGroup = inGroup
	end)
	wasInGroup = IsInGroup()
end
