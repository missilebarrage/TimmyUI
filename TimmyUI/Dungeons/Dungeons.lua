-- Dungeons: when you reset your instances while in a group, the game's answer ("The
-- Deadmines has been reset.", or why one couldn't be) goes to party chat (raid chat in a
-- raid), so the group knows without asking. Off until switched on (/timmy >
-- Dungeons).
--
-- Only resets you start count: the game's reset messages are passed on for a few seconds
-- after your ResetInstances() call (the unit frame menu's "Reset all instances" and any
-- addon's reset button end in it). The text goes out as the game wrote it, with one
-- exception: "Cannot reset X. There are players still inside the instance." The reset goes
-- through anyway (whoever was inside keeps the old instance until they leave, and gets the
-- new one coming back in), so the group reads "X has been reset. Anyone still inside has to
-- leave and come back in." instead.
local _, ns = ...

local Dungeons = {}
ns.Dungeons = Dungeons

local WINDOW = 5 -- seconds after your reset during which its messages arrive
local MAX_LINES = 5 -- per reset: one per instance, and never a flood
local L = ns.L

-- The game's messages about a reset (GlobalStrings), with their English text as a fallback.
-- `inside`: the one saying players are still inside, which is retold (see above).
local MESSAGES = {
	{ "INSTANCE_RESET_SUCCESS", "%s has been reset." },
	{ "INSTANCE_RESET_FAILED", "Cannot reset %s.  There are players still inside the instance.", inside = true },
	{ "INSTANCE_RESET_FAILED_OFFLINE", "Cannot reset %s.  There are players offline in your party." },
	{
		"INSTANCE_RESET_FAILED_ZONING",
		"Cannot reset %s.  There are players in your party attempting to zone into an instance.",
	},
}

local resetAt
local sent = 0
local patterns

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function Patterns()
	if not patterns then
		patterns = {}
		for _, message in ipairs(MESSAGES) do
			local format = _G[message[1]]
			if type(format) ~= "string" or Secret(format) then
				format = message[2]
			end
			patterns[#patterns + 1] = { pattern = ns.FormatPattern(format), inside = message.inside }
		end
	end
	return patterns
end

--- What the group is told for the game's reset message `text`, or nil when `text` isn't one.
---@param text any
---@return string?
function Dungeons.Announcement(text)
	if type(text) ~= "string" or Secret(text) then
		return nil
	end
	for _, entry in ipairs(Patterns()) do
		local name = entry.pattern and text:match(entry.pattern)
		if name then
			return entry.inside and L.RESET_INSIDE:format(name) or text
		end
	end
	return nil
end

-- True if `text` is one of the game's reset messages.
function Dungeons.IsResetMessage(text)
	return Dungeons.Announcement(text) ~= nil
end

local function OnReset()
	resetAt = GetTime()
	sent = 0
end

local function OnSystemMessage(text)
	if not ns.db.announceReset or not resetAt or GetTime() - resetAt > WINDOW or sent >= MAX_LINES then
		return
	end
	local announcement = IsInGroup() and Dungeons.Announcement(text)
	if not announcement then
		return
	end
	sent = sent + 1
	-- Fails quietly where the game doesn't allow addon chat (it does for groups out in the world).
	pcall(C_ChatInfo.SendChatMessage, announcement, IsInRaid() and "RAID" or "PARTY")
end

function Dungeons.Init()
	if type(ResetInstances) ~= "function" or not (C_ChatInfo and C_ChatInfo.SendChatMessage) then
		return
	end
	hooksecurefunc("ResetInstances", OnReset)
	ns.RegisterEvent("CHAT_MSG_SYSTEM", OnSystemMessage)
end
