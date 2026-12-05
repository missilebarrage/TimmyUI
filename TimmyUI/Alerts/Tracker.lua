-- Buff-expired messages (and buff-gained ones when the aura container is missing).
--
-- The tracker remembers which watched buffs you have and announces a change when it sees
-- one. While aura data is secret (combat, encounters, keystones, PvP matches) it can only
-- read spells the game marks as never secret; for the rest it keeps what it knew. Just
-- before a restriction starts it takes a last look, and right after it ends it looks again,
-- so a buff that dropped during combat is announced when combat ends.
local _, ns = ...

local Tracker = {}
ns.Tracker = Tracker

-- [rule] = { key = what it watches, have = true | false | nil (unknown) }
local state = setmetatable({}, { __mode = "k" })
local frozen = false -- during loading screens, when auras are in flux
local queued = false

local RESTRICTION_ACTIVATING = Enum and Enum.AddOnRestrictionState and Enum.AddOnRestrictionState.Activating or 1
local RESTRICTION_INACTIVE = Enum and Enum.AddOnRestrictionState and Enum.AddOnRestrictionState.Inactive or 0

-- true / false, or nil when it can't be known right now.
local function Present(rule)
	local unknown = false
	for _, id in ipairs(rule.spells) do
		if ns.SpellAuraSecret(id) then
			unknown = true
		elseif ns.HasAura(id) then
			return true
		end
	end
	if unknown then
		return nil
	end
	return false
end

local function Watched(rule)
	if not rule.enabled or not rule.spells or #rule.spells == 0 then
		return false
	end
	if rule.event == "buffExpired" then
		return true
	end
	return rule.event == "buffGained" and not ns.Gains.Available()
end

local function Key(rule)
	return rule.event .. ":" .. table.concat(rule.spells, ",")
end

-- Reads every watched buff. With `announce`, changes since the last look are shown.
function Tracker.Check(announce)
	if frozen then
		return
	end
	for _, rule in ipairs(ns.Rules()) do
		if Watched(rule) then
			local key = Key(rule)
			local entry = state[rule]
			if not entry or entry.key ~= key then
				-- New, or now watching other spells: what was known no longer applies.
				entry = { key = key }
				state[rule] = entry
			end
			local before, now = entry.have, Present(rule)
			if now == nil then
				-- Unreadable now (combat): an expiry is still found when combat ends, but a
				-- gain seen only then is old news.
				if rule.event == "buffGained" then
					entry.have = nil
				end
			else
				if announce and before ~= nil and before ~= now then
					if (rule.event == "buffExpired" and not now) or (rule.event == "buffGained" and now) then
						ns.Feed.ShowRule(rule)
					end
				end
				entry.have = now
			end
		end
	end
end

-- Looks again on the next frame (UNIT_AURA can fire many times in one frame).
local function Queue()
	if queued then
		return
	end
	queued = true
	C_Timer.After(0, function()
		queued = false
		Tracker.Check(true)
	end)
end

-- Reads everything again without announcing (after loading screens and edits). What can't
-- be read right now keeps what was known, so an expiry during combat isn't lost.
function Tracker.Resync()
	Tracker.Check(false)
end

function Tracker.State(rule)
	local entry = state[rule]
	return entry and entry.have
end

function Tracker.Init()
	ns.RegisterEvent("UNIT_AURA", Queue, "player")
	ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", function(_, restrictionState)
		if restrictionState == RESTRICTION_ACTIVATING then
			-- Sent before the restriction applies: the last chance to read everything.
			Tracker.Check(true)
		elseif restrictionState == RESTRICTION_INACTIVE then
			Tracker.Check(true)
		end
	end)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", Queue)
	ns.RegisterEvent("PLAYER_LEAVING_WORLD", function()
		frozen = true
	end)
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
		frozen = false
		Tracker.Resync()
	end)
	ns.On("RULES_CHANGED", Tracker.Resync)
	ns.On("GAINS_UNAVAILABLE", Tracker.Resync)
	Tracker.Resync()
end
