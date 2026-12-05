-- Alerts > "Spell ready" and "Item ready" messages: a message in the feed when one of your
-- spells or items comes off cooldown and can be used again (IDs on the Messages page; any of a
-- message's IDs).
--
-- Spells: in combat the game hides spell cooldown times from addons, but not whether a spell
-- is on cooldown at all (SpellCooldownInfo.isActive), nor whether that is only the global
-- cooldown (isOnGCD, which the game vouches for only inside SPELL_UPDATE_COOLDOWN). So a spell
-- counts as cooling down when that event finds it active and not on the global cooldown, and
-- as ready once it no longer reads active.
--
-- Items: their cooldown times stay readable in combat (C_Container.GetItemCooldown). An item
-- counts as cooling down while a cooldown longer than a global cooldown runs, or while its
-- cooldown is on hold (one that starts only once something ends, such as the item's effect),
-- and as ready once neither is true. Items that share a cooldown (potions) all count.
--
-- Whatever is cooling down is checked ten times a second.
local _, ns = ...

local Cooldowns = {}
ns.Cooldowns = Cooldowns

local POLL = 0.1
local GCD = 1.5 -- the longest global cooldown

local KINDS = { "spell", "item" }
-- The message event of each kind of ID.
local EVENTS = { spell = "cooldownReady", item = "itemReady" }

local cooling = { spell = {}, item = {} } -- kind -> ID -> true while on a real cooldown
local polling = false

-- Values the game keeps secret can't even be compared: test first.
local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- The value, or nil if it is secret.
local function Plain(value)
	if Secret(value) then
		return nil
	end
	return value
end

local function SpellInfo(id)
	if not (C_Spell and C_Spell.GetSpellCooldown) then
		return nil
	end
	local ok, info = pcall(C_Spell.GetSpellCooldown, id)
	if ok and type(info) == "table" then
		return info
	end
	return nil
end

-- Whether spell `id` is on cooldown, a global cooldown included (nil: the game won't say).
local function SpellCooling(id)
	local info = SpellInfo(id)
	if not info then
		return false
	end
	local active = Plain(info.isActive)
	if active == nil then
		return nil
	end
	return active == true
end

local function ItemCooldown(id)
	local get = C_Container and C_Container.GetItemCooldown or C_Item and C_Item.GetItemCooldown
	if not get then
		return nil
	end
	local ok, start, duration, enable = pcall(get, id)
	if not ok then
		return nil
	end
	return start, duration, enable
end

-- Whether item `id` is on a real cooldown or on hold (nil: the game won't say).
local function ItemCooling(id)
	local start, duration, enable = ItemCooldown(id)
	if Secret(start) or Secret(duration) or Secret(enable) then
		return nil
	end
	if type(start) ~= "number" or type(duration) ~= "number" or duration <= 0 then
		return false -- no cooldown (or no such item)
	end
	if enable == 0 or enable == false then
		return true -- on hold
	end
	return duration > GCD and start + duration > GetTime()
end

local CHECKS = { spell = SpellCooling, item = ItemCooling }

-- IDs of the enabled messages of one kind.
local function Tracked(kind)
	local ids = {}
	for _, rule in ipairs(ns.ActiveRules(EVENTS[kind])) do
		for _, id in ipairs(rule.spells) do
			ids[id] = true
		end
	end
	return ids
end

-- Shows each message with an ID in ready[kind], once even when several of its IDs are.
local function ShowReady(ready)
	for _, kind in ipairs(KINDS) do
		local ids = ready[kind]
		if ids then
			for _, rule in ipairs(ns.ActiveRules(EVENTS[kind])) do
				for _, id in ipairs(rule.spells) do
					if ids[id] then
						ns.Feed.ShowRule(rule)
						break
					end
				end
			end
		end
	end
end

local function Poll()
	local any, ready = false, {}
	for _, kind in ipairs(KINDS) do
		for id in pairs(cooling[kind]) do
			if CHECKS[kind](id) == false then
				cooling[kind][id] = nil
				ready[kind] = ready[kind] or {}
				ready[kind][id] = true
			else
				any = true
			end
		end
	end
	ShowReady(ready)
	if any then
		C_Timer.After(POLL, Poll)
	else
		polling = false
	end
end

local function Watch()
	if not polling and (next(cooling.spell) or next(cooling.item)) then
		polling = true
		C_Timer.After(POLL, Poll)
	end
end

local function CheckItems()
	for id in pairs(Tracked("item")) do
		if ItemCooling(id) then
			cooling.item[id] = true
		end
	end
end

-- Inside the spell cooldown event: which tracked spells are now on a real (not global)
-- cooldown. Items too: their cooldowns start with the spell they cast.
local function OnSpellCooldownEvent()
	for id in pairs(Tracked("spell")) do
		local info = SpellInfo(id)
		if info and Plain(info.isActive) == true and Plain(info.isOnGCD) ~= true then
			cooling.spell[id] = true
		end
	end
	CheckItems()
	Watch()
end

local function OnItemCooldownEvent()
	CheckItems()
	Watch()
end

-- Outside the event (logging in, a new message): a tracked spell already on cooldown. isOnGCD
-- can't be trusted here, so it takes a readable cooldown longer than a global cooldown.
local function CheckNow()
	for id in pairs(Tracked("spell")) do
		local info = SpellInfo(id)
		local duration = info and Plain(info.duration)
		if info and Plain(info.isActive) == true and type(duration) == "number" and duration > GCD then
			cooling.spell[id] = true
		end
	end
	for id in pairs(Tracked("item")) do
		ns.ItemName(id) -- has the game load the item's name, for the message
	end
	CheckItems()
	Watch()
end

-- IDs being watched, of one kind ("spell" or "item"; for tests).
function Cooldowns.Cooling(kind)
	local ids = {}
	for id in pairs(cooling[kind or "spell"]) do
		ids[#ids + 1] = id
	end
	table.sort(ids)
	return ids
end

function Cooldowns.Init()
	ns.RegisterEvent("SPELL_UPDATE_COOLDOWN", OnSpellCooldownEvent)
	ns.RegisterEvent("BAG_UPDATE_COOLDOWN", OnItemCooldownEvent)
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", CheckNow)
	ns.On("RULES_CHANGED", CheckNow)
end
