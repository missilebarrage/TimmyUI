-- Newer versions. Each copy of Grey Tools says its version over the game's hidden addon channel: to the guild
-- once you're in the game (after logging in or a /reload), and to your group as you join one. Hearing of a newer
-- release it says so in chat, once for each newer version in a play session (General > Newer version warning),
-- a few seconds later: by then every answer has come, and it names the newest.
-- One with a release that hears an older version answers on the same channel a moment later, unless another
-- answered first (and each player at most once a minute), so that whoever comes online late hears of it too.
-- Only releases ("0.1.21", "v0.1.21") are newer versions: a test or development build ("0.1.21-dev") says its
-- version but never answers, nor makes anyone else's warning.
local _, ns = ...
local L = ns.L

local Version = {}
ns.Version = Version

local PREFIX = "GreyTools"
local PROTOCOL = "1"
local SETTLE = 10 -- seconds after logging in before telling the guild: the game knows your guild late
local JOINED = 2 -- seconds after joining a group
local WAIT, SPREAD = 2, 6 -- an answer waits 2 to 8 seconds, for another to come first
local AGAIN = 60 -- seconds at least between two answers to a player
local GATHER = 10 -- seconds from the first newer version heard to the chat line

local own, ownText -- your version: its numbers, and as shown ("0.1.21", or "0.1.21-dev")
local release = false -- yours is a release
local warned -- the numbers of the newest version you were told of
local pending -- the newest version heard, to tell you of in a moment
local waiting = {} -- [channel] = true while an answer waits
local answered = {} -- [player] = GetTime() they were last answered (by you, or another before you)
local wasInGroup = false
local toldGroup = false -- your group has heard your version since you joined it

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

local function Send(channel)
	if own and channel and C_ChatInfo and C_ChatInfo.SendAddonMessage then
		pcall(C_ChatInfo.SendAddonMessage, PREFIX, PROTOCOL .. "\t" .. ownText, channel)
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
	if not pending then
		pending = theirs
		C_Timer.After(GATHER, Tell)
	elseif Newer(theirs, pending) then
		pending = theirs
	end
end

local function Heard(prefix, text, channel, sender)
	if prefix ~= PREFIX or type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then
		return
	end
	local protocol, version = text:match("^(%d+)\t(.+)$")
	local theirs, isRelease = Version.Parse(version)
	if protocol ~= PROTOCOL or not (theirs and own) then
		return
	end
	if isRelease and Newer(theirs, own) then
		Warn(theirs)
	end
	if Newer(own, theirs) then
		local named = type(sender) == "string" and not (issecretvalue and issecretvalue(sender))
		Answer(channel, named and sender or channel)
	elseif isRelease then
		waiting[channel] = nil -- someone said as much as you would have
	end
end

function Version.Init()
	own, release = Version.Parse(ns.VERSION)
	ownText = own and (release and Text(own) or ns.VERSION) or nil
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
