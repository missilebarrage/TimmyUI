-- Trinkets > rotation (Forever Trinket Menu's auto-queue): each trinket slot can have a list of
-- trinkets, best first, and the rotation keeps the best one that is ready on.
--
-- - A trinket with 30 s or less left counts as ready (equipping one starts 30 s on it anyway).
-- - A ready trinket with a "Use:" stays on until you use it: only a higher one marked Priority
--   takes its place. A used one, a passive one or an empty slot takes the first ready trinket of
--   the list.
-- - Held: a trinket that isn't in the slot's list (one you put on yourself, say), or one marked
--   "Keep until used", stays on until you use it (one without a "Use:", until you take it off).
--   With "Hold only what I put on", only a trinket you put on yourself is held, whatever the list
--   says. Alt+right-click on the slot, the lock on it, or /grey trinkets resume lets it go.
-- - Waiting for the effect: a trinket you used stays on while its buff (or its totem) lasts, at
--   most 3 minutes, and at least for the delay (the general one, or the trinket's own if longer).
--   While the game hides auras (in combat) the buff counts as still there.
-- - Both slots count: when a slot's pick would take off a ready trinket while the other slot wears
--   a used, passive or lower one, the pick goes in the other slot.
-- - Out of combat it equips at once. In combat it queues the swap for the end of the fight, and
--   takes the swap back if it's no longer wanted by then.
-- - Items that would bind to you aren't put on (said once); you put them on yourself the first time.
--
-- Each character has its own lists and switches (TimmyUIDB.trinketRotation[GUID] = { on, slots =
-- { [13] = { on, ids }, [14] = ... } }). A trinket's own settings (TimmyUIDB.trinketItems[itemID] =
-- { priority, keep, delay }) and the saved queues (TimmyUIDB.trinketQueues, at most 10) are shared
-- by all characters.
local _, ns = ...
local L = ns.L
local Items = ns.TrinketItems
local Swap = ns.TrinketSwap

local Rotation = {}
ns.TrinketRotation = Rotation

local SLOTS = Items.SLOTS
local NEAR_READY = Items.NEAR_READY
local CHECK_EVERY = 0.5 -- seconds between two checks (each one reads every bag slot)
local MAX_EFFECT_WAIT = 180
local USE_GRACE = 1.5 -- the buff can show up a moment after the cooldown starts
Rotation.MAX_DELAY = 600
Rotation.MAX_QUEUES = 10
local MAX_LIST = 40
local MAX_NAME = 40
local NONE = {} -- the settings of a trinket that has none (never written to)

local Secret = Items.Secret

-- This session's state, by slot: the trinket you put on yourself (handWorn), the one given back
-- to the rotation (released), and the slots paused until a reload.
local handWorn, released, paused = {}, {}, {}
local lastCheck
local bindNoted = {}

local function Changed()
	ns.Fire("TRINKET_ROTATION_CHANGED")
end

local function SlotName(slot)
	return slot == 13 and L.TRINKET_SLOT_TOP or L.TRINKET_SLOT_BOTTOM
end
Rotation.SlotName = SlotName

------------------------------------------------------------------------------
-- Saved data

local function IDs(list)
	local out, seen = {}, {}
	for _, id in ipairs(type(list) == "table" and list or {}) do
		if type(id) == "number" and id > 0 and id == math.floor(id) and not seen[id] and #out < MAX_LIST then
			seen[id] = true
			out[#out + 1] = id
		end
	end
	return out
end

local function CleanName(name)
	if type(name) ~= "string" then
		return nil
	end
	name = name:gsub("[%c|]", ""):match("^%s*(.-)%s*$")
	if name == "" then
		return nil
	end
	return ns.Truncate(name, MAX_NAME)
end

--- Checks the trinkets' saved data (at ADDON_LOADED): what doesn't hold up goes.
function Rotation.Load(db)
	local rotations = {}
	for guid, entry in pairs(type(db.trinketRotation) == "table" and db.trinketRotation or {}) do
		if type(guid) == "string" and type(entry) == "table" then
			local clean = { on = entry.on == true, slots = {} }
			local slots = type(entry.slots) == "table" and entry.slots or {}
			for _, slot in ipairs(SLOTS) do
				local saved = type(slots[slot]) == "table" and slots[slot] or {}
				clean.slots[slot] = { on = saved.on ~= false, ids = IDs(saved.ids) }
			end
			rotations[guid] = clean
		end
	end
	db.trinketRotation = rotations
	local orders = {}
	for guid, list in pairs(type(db.trinketOrder) == "table" and db.trinketOrder or {}) do
		if type(guid) == "string" then
			orders[guid] = IDs(list)
		end
	end
	db.trinketOrder = orders
	local items = {}
	for id, stats in pairs(type(db.trinketItems) == "table" and db.trinketItems or {}) do
		if type(id) == "number" and type(stats) == "table" then
			local delay = tonumber(stats.delay)
			local clean = {
				priority = stats.priority == true or nil,
				keep = stats.keep == true or nil,
				delay = delay and delay > 0 and math.min(Rotation.MAX_DELAY, math.floor(delay + 0.5)) or nil,
			}
			if next(clean) then
				items[id] = clean
			end
		end
	end
	db.trinketItems = items
	local hidden = {}
	for id, on in pairs(type(db.trinketHidden) == "table" and db.trinketHidden or {}) do
		if type(id) == "number" and on == true then
			hidden[id] = true
		end
	end
	db.trinketHidden = hidden
	local queues, names = {}, {}
	for _, queue in ipairs(type(db.trinketQueues) == "table" and db.trinketQueues or {}) do
		local name = type(queue) == "table" and CleanName(queue.name)
		if name and not names[name:lower()] and #queues < Rotation.MAX_QUEUES then
			names[name:lower()] = true
			queues[#queues + 1] = { name = name, ids = IDs(queue.ids) }
		end
	end
	db.trinketQueues = queues
end

local function Me()
	local guid = UnitGUID("player")
	if Secret(guid) or type(guid) ~= "string" then
		return nil
	end
	return guid
end

local scratch -- this character's data while the game doesn't say who you are

--- This character's rotation: { on, slots = { [13] = { on, ids }, [14] = ... } }.
function Rotation.Data()
	local guid = Me()
	local all = ns.db.trinketRotation
	local data = guid and all[guid]
	if not data then
		data = { on = false, slots = { [13] = { on = true, ids = {} }, [14] = { on = true, ids = {} } } }
		if guid then
			all[guid] = data
		else
			scratch = scratch or data
			data = scratch
		end
	end
	return data
end

--- The list of `slot` (item IDs, best first).
function Rotation.List(slot)
	return Rotation.Data().slots[slot].ids
end

--- Item `id`'s place in the list of `slot`, or nil.
function Rotation.Rank(slot, id)
	for rank, each in ipairs(Rotation.List(slot)) do
		if each == id then
			return rank
		end
	end
	return nil
end

--- Forgets a character's trinket lists (Profiles: forgetting a character).
function Rotation.Forget(guid)
	ns.db.trinketRotation[guid] = nil
	ns.db.trinketOrder[guid] = nil
end

------------------------------------------------------------------------------
-- The lists and switches

--- Whether this character's rotation is on.
function Rotation.IsOn()
	return Rotation.Data().on == true
end

--- Switches this character's rotation on or off.
function Rotation.SetOn(on)
	local data = Rotation.Data()
	data.on = on == true
	Changed()
	if data.on then
		Rotation.Check(true)
	end
end

--- Whether the rotation of `slot` is switched on (it runs only with the character's on too).
function Rotation.SlotOn(slot)
	return Rotation.Data().slots[slot].on ~= false
end

--- Switches the rotation of `slot` on or off; `say`: in chat.
function Rotation.SetSlotOn(slot, on, say)
	Rotation.Data().slots[slot].on = on == true
	if say then
		ns.Print((on and L.TRINKET_SLOT_ON or L.TRINKET_SLOT_OFF):format(SlotName(slot)))
		if on and not Rotation.IsOn() then
			ns.Print(L.TRINKET_ROTATION_OFF_HINT)
		end
	end
	Changed()
	if on then
		Rotation.Check(true)
	end
end

--- Whether the rotation of `slot` runs now: on for this character and for the slot, a list, not
--- paused.
function Rotation.Runs(slot)
	local data = Rotation.Data()
	return data.on == true and data.slots[slot].on ~= false and #data.slots[slot].ids > 0 and not paused[slot]
end

--- Adds item `id` at the end of the list of `slot` (no double). Returns its place.
function Rotation.Add(slot, id)
	local list = Rotation.List(slot)
	local rank = Rotation.Rank(slot, id)
	if not rank and #list < MAX_LIST then
		list[#list + 1] = id
		rank = #list
		Changed()
		Rotation.Check(true)
	end
	return rank
end

--- Takes item `id` off the list of `slot`.
function Rotation.Remove(slot, id)
	local rank = Rotation.Rank(slot, id)
	if rank then
		table.remove(Rotation.List(slot), rank)
		Changed()
		Rotation.Check(true)
	end
end

--- Moves the item at place `rank` of the list of `slot` up (-1) or down (+1).
function Rotation.Move(slot, rank, offset)
	local list = Rotation.List(slot)
	local to = rank + offset
	if rank < 1 or rank > #list or to < 1 or to > #list then
		return false
	end
	list[rank], list[to] = list[to], list[rank]
	Changed()
	Rotation.Check(true)
	return true
end

--- Alt+click in the list: item `id` in or out of the rotation of `slot` (said in chat).
function Rotation.Toggle(slot, id)
	local name = Items.Name(id)
	if Rotation.Rank(slot, id) then
		Rotation.Remove(slot, id)
		ns.Print(L.TRINKET_QUEUE_REMOVED:format(name, SlotName(slot)))
		return
	end
	local rank = Rotation.Add(slot, id)
	if rank then
		ns.Print(L.TRINKET_QUEUE_ADDED:format(name, rank, SlotName(slot)))
		if not Rotation.Runs(slot) then
			ns.Print(L.TRINKET_ROTATION_OFF_HINT)
		end
	end
end

--- Item `id`'s own settings: { priority, keep, delay } (nil fields when unset). Read only.
function Rotation.ItemStats(id)
	local all = ns.db.trinketItems
	return id and all[id] or NONE
end

--- Sets one of item `id`'s settings: "priority" and "keep" (true/false), "delay" (seconds).
function Rotation.SetItemStat(id, key, value)
	if key == "delay" then
		value = tonumber(value) or 0
		value = math.max(0, math.min(Rotation.MAX_DELAY, math.floor(value + 0.5)))
	else
		value = value == true
	end
	if value == false or value == 0 then
		value = nil
	end
	local all = ns.db.trinketItems
	local stats = all[id] or {}
	stats[key] = value
	all[id] = next(stats) and stats or nil
	Changed()
	Rotation.Check(true)
end

------------------------------------------------------------------------------
-- Holding, pausing, resuming

--- Whether the trinket `id` worn in `slot` stays on until you use it (see the top). `ready`:
--- whether its cooldown counts as ready (read when nil).
function Rotation.IsHeld(slot, id, ready)
	if not id or released[slot] == id then
		return false
	end
	if ready == nil then
		ready = Items.Ready(Items.SlotRemaining(slot))
	end
	if Items.HasUse(id) and not ready then
		return false -- used: the rotation goes on
	end
	if ns.db.trinketHoldHand then
		return handWorn[slot] == id
	end
	return Rotation.ItemStats(id).keep == true or not Rotation.Rank(slot, id)
end

-- A higher ready trinket may take this one's place even before it is used: it was given back to
-- the rotation, or (with "Hold only what I put on") the rotation put it on.
local function MayReplace(slot, id)
	if released[slot] == id then
		return true
	end
	return ns.db.trinketHoldHand == true and handWorn[slot] ~= id
end

--- Whether `slot` shows the lock: its rotation runs and holds what you wear there.
function Rotation.ShowsLock(slot)
	local id = Items.Worn(slot)
	local data = Rotation.Data()
	return data.on == true
		and data.slots[slot].on ~= false
		and #data.slots[slot].ids > 0
		and id ~= nil
		and Rotation.IsHeld(slot, id)
end

--- Gives `slot` (nil: both) back to the rotation: the trinket you put on is no longer held, and a
--- pause ends. `quiet`: nothing said.
function Rotation.Resume(slot, quiet)
	for _, each in ipairs(SLOTS) do
		if not slot or slot == each then
			handWorn[each] = nil
			released[each] = Items.Worn(each)
			paused[each] = nil
		end
	end
	if not quiet then
		ns.Print(L.TRINKET_RESUMED:format(slot and SlotName(slot) or L.TRINKET_BOTH))
	end
	Changed()
	Rotation.Check(true)
end

--- Pauses the rotation of `slot` (nil: both) until you resume it or reload; resuming also lets go
--- of a held trinket.
function Rotation.Pause(slot, pause)
	if not pause then
		Rotation.Resume(slot)
		return
	end
	for _, each in ipairs(SLOTS) do
		if not slot or slot == each then
			paused[each] = true
		end
	end
	ns.Print(L.TRINKET_PAUSED:format(slot and SlotName(slot) or L.TRINKET_BOTH))
	Changed()
end

--- Whether the rotation of `slot` is paused.
function Rotation.Paused(slot)
	return paused[slot] == true
end

--- Alt+right-click on a slot of the bar: a held trinket is let go; a running rotation stops for
--- the slot; a stopped one starts (only this slot, if the character's rotation was off).
function Rotation.ToggleSlot(slot)
	local data = Rotation.Data()
	if #data.slots[slot].ids == 0 then
		ns.Print(L.TRINKET_SLOT_EMPTY:format(SlotName(slot)))
		return
	end
	if Rotation.Runs(slot) then
		local worn = Items.Worn(slot)
		if worn and Rotation.IsHeld(slot, worn) then
			Rotation.Resume(slot)
		else
			Rotation.SetSlotOn(slot, false, true)
		end
		return
	end
	if not data.on then
		data.on = true
		local other = Items.Other(slot)
		if #data.slots[other].ids > 0 then
			data.slots[other].on = false
		end
	end
	paused[slot] = nil
	Rotation.SetSlotOn(slot, true, true)
	Rotation.Resume(slot, true)
end

--- You put item `id` on in `slot` yourself (from the list): it is yours until used, and with "Stop
--- the rotation when I swap by hand" the slot's rotation goes off.
function Rotation.ManualSwap(slot, id)
	handWorn[slot] = id
	released[slot] = nil
	if ns.db.trinketStopOnSwap and Rotation.Runs(slot) then
		Rotation.SetSlotOn(slot, false, true)
	end
	Changed()
end

------------------------------------------------------------------------------
-- The rules

-- Whether one of the given values is hidden or missing, or they are equal.
local function Same(a, b)
	if Secret(a) or Secret(b) then
		return false
	end
	return a ~= nil and a == b
end

local function Plain(value)
	return not Secret(value) and type(value) == "number"
end

-- A totem you put down when you used the trinket and that is still up: true, false, or nil while
-- the game hides totems.
local function TotemUp(usedAt)
	if not GetTotemInfo then
		return false
	end
	local hidden = false
	for index = 1, tonumber(MAX_TOTEMS) or 4 do
		local ok, have, _, start, duration = pcall(GetTotemInfo, index)
		if ok then
			if Secret(have) or Secret(start) or Secret(duration) then
				hidden = true
			elseif
				have
				and type(start) == "number"
				and type(duration) == "number"
				and start > 0
				and math.abs(start - usedAt) <= 3
				and start + duration > GetTime()
			then
				return true
			end
		end
	end
	if hidden then
		return nil
	end
	return false
end

-- A buff on you from the trinket: the one of its "Use:" spell (by ID or name), or one of your own
-- short buffs that started when it was used (effects named otherwise). Only while auras show.
local function BuffActive(spellName, spellID, usedAt)
	local byID = C_UnitAuras.GetPlayerAuraBySpellID
	if byID and spellID and not Secret(spellID) then
		local ok, aura = pcall(byID, spellID)
		if ok and (Secret(aura) or aura ~= nil) then
			return true
		end
	end
	for index = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
		if not ok or aura == nil then
			break
		end
		if not Secret(aura) then
			if Same(aura.name, spellName) or Same(aura.spellId, spellID) then
				return true
			end
			local duration, expires = aura.duration, aura.expirationTime
			if
				usedAt
				and Same(aura.sourceUnit, "player")
				and Plain(duration)
				and Plain(expires)
				and duration > 0
				and duration <= 60
				and math.abs((expires - duration) - usedAt) <= 0.5
			then
				return true
			end
		end
	end
	return false
end

--- Whether the rotation must leave trinket `id` on in `slot` for now: its delay isn't over, or its
--- effect is still on (see the top).
function Rotation.ShouldKeep(slot, id)
	if not id then
		return false
	end
	local start, duration = Items.SlotCooldown(slot)
	if Secret(start) or Secret(duration) then
		return true
	end
	local usedAt
	if type(start) == "number" and type(duration) == "number" and duration > 1.5 and start > 0 then
		usedAt = start
	end
	local since = usedAt and GetTime() - usedAt
	local delay = math.max(ns.db.trinketDelay or 0, Rotation.ItemStats(id).delay or 0)
	if since and since < delay then
		return true
	end
	if not ns.db.trinketWaitEffect or not Items.HasUse(id) then
		return false
	end
	if Swap.Casting() then
		return true
	end
	if since then
		-- A totem may last longer than an effect is waited for.
		local totem = TotemUp(usedAt)
		if totem or (totem == nil and since < MAX_EFFECT_WAIT) then
			return true
		end
	end
	if not since or since >= MAX_EFFECT_WAIT then
		return false
	end
	if since < USE_GRACE or ns.AurasSecret() then
		return true
	end
	local spellName, spellID = Items.UseSpell(id)
	return BuffActive(spellName, spellID, usedAt)
end
local ShouldKeep = Rotation.ShouldKeep

--- What the rotation would put in `slot` now (a bag entry), or nil. `bags`: [item ID] = entry.
function Rotation.Pick(slot, list, bags)
	local current = Items.Worn(slot)
	if current and Items.SlotLocked(slot) then
		return nil
	end
	local remaining = Items.SlotRemaining(slot)
	if remaining == nil or ShouldKeep(slot, current) then
		return nil
	end
	local ready = remaining <= NEAR_READY
	local hasUse = current and Items.HasUse(current)
	if current and Rotation.IsHeld(slot, current, ready) then
		return nil
	end
	local replaceable = current and MayReplace(slot, current)
	for _, id in ipairs(list) do
		if id == current then
			if ready then
				break -- ready again: only the trinkets above it may take its place
			end
		elseif bags[id] then
			-- A ready trinket you can use goes only for a higher one marked Priority (else neither
			-- could be used for 30 s); a used or passive one, or an empty slot, takes the first ready.
			if not current or not ready or not hasUse or replaceable or Rotation.ItemStats(id).priority then
				if Items.Ready(Items.ItemRemaining(id)) then
					return bags[id]
				end
			end
		end
	end
	return nil
end

--- Whether the trinket the rotation picked for `from` would do better in `to`: `from` wears a
--- ready one (a swap would waste it), while `to` wears a used, passive or lower one, or none, and
--- is free to change.
function Rotation.BetterInOtherSlot(from, to, target)
	local here = Items.Worn(from)
	if not here or not Items.HasUse(here) then
		return false
	end
	local hereLeft = Items.SlotRemaining(from)
	if hereLeft == nil or hereLeft > NEAR_READY then
		return false
	end
	local targetRank = Rotation.Rank(to, target.id)
	if not targetRank or Items.SlotLocked(to) then
		return false
	end
	local there = Items.Worn(to)
	if not there then
		return true
	end
	if ShouldKeep(to, there) then
		return false
	end
	local thereLeft = Items.SlotRemaining(to)
	if thereLeft == nil then
		return false
	end
	local thereReady = thereLeft <= NEAR_READY
	if Rotation.IsHeld(to, there, thereReady) then
		return false
	end
	if not Items.HasUse(there) or not thereReady then
		return true
	end
	-- Both ready: the new one takes the place of the lower of the two (later in the list, or not in it).
	local thereRank = Rotation.Rank(to, there)
	if thereRank and thereRank <= targetRank then
		return false
	end
	local hereRank = Rotation.Rank(from, here)
	return not thereRank or (hereRank ~= nil and thereRank > hereRank)
end

-- The bag trinkets the rotation may put on, by item ID: not those that would bind to you (said
-- once for one in a list).
local function BagMap()
	local map = {}
	for _, item in ipairs(Items.InBags()) do
		if Items.WouldBind(item) then
			if (Rotation.Rank(13, item.id) or Rotation.Rank(14, item.id)) and not bindNoted[item.id] then
				bindNoted[item.id] = true
				ns.Print(L.TRINKET_ROTATION_BIND:format(item.name or Items.Name(item.id)))
			end
		elseif not map[item.id] then
			map[item.id] = item
		end
	end
	return map
end

--- The rotation's check (at most twice a second unless `force`): puts on, or queues, what each
--- slot's rules pick.
function Rotation.Check(force)
	if not (ns.Trinkets and ns.Trinkets.Active()) then
		return
	end
	local data = Rotation.Data()
	if not data.on or (#data.slots[13].ids == 0 and #data.slots[14].ids == 0) then
		return
	end
	local now = GetTime()
	if not force and lastCheck and now - lastCheck < CHECK_EVERY - 0.01 then
		return
	end
	lastCheck = now
	-- Holding an item or choosing a spell's target, dead, just refused: not now. Out of combat a
	-- swap would get in the way of a cast (in combat swaps only queue).
	if Swap.HandsBusy() or Swap.Dead() or Swap.Refused() then
		return
	end
	local inCombat = InCombatLockdown()
	if not inCombat and Swap.Casting() then
		return
	end
	local bags
	local done = {}
	for _, first in ipairs(SLOTS) do
		local slot = first
		if not done[slot] and Rotation.Runs(slot) then
			bags = bags or BagMap()
			local target = Rotation.Pick(slot, data.slots[slot].ids, bags)
			if target then
				local other = Items.Other(slot)
				if not done[other] and Rotation.Runs(other) and Rotation.BetterInOtherSlot(slot, other, target) then
					slot = other
				end
				bags[target.id] = nil
			end
			done[slot] = true
			local queued = Swap.Waiting(slot)
			if queued and queued.how == "rotation" and not (target and target.id == queued.id) then
				Swap.Cancel(slot, true) -- the rotation's swap from the fight: no longer wanted
				queued = nil
			end
			-- A swap you picked yourself that waits for the slot goes first.
			if target and not queued then
				local result = Swap.Equip(target, slot, "rotation")
				if result == "done" or result == "queued" then
					ns.Print(L.TRINKET_ROTATION_SWAP:format(target.name or Items.Name(target.id), SlotName(slot)))
					handWorn[slot], released[slot] = nil, nil -- the rotation put it on
				end
			end
		end
	end
end

------------------------------------------------------------------------------
-- Saved queues: lists by name, shared by all characters, loaded into either slot.

local function FindQueue(name)
	local lower = (CleanName(name) or ""):lower()
	for index, queue in ipairs(ns.db.trinketQueues) do
		if queue.name:lower() == lower then
			return index, queue
		end
	end
	return nil
end

--- The saved queues: { name, ids } each, in the order saved.
function Rotation.Queues()
	return ns.db.trinketQueues
end

--- Saves the list of `slot` as queue `name` (replacing one of that name). Returns the name, or
--- nil and why ("NAME", "FULL").
function Rotation.SaveQueue(name, slot)
	name = CleanName(name)
	if not name then
		return nil, "NAME"
	end
	local queues = ns.db.trinketQueues
	local index = FindQueue(name)
	if not index and #queues >= Rotation.MAX_QUEUES then
		return nil, "FULL"
	end
	local saved = { name = name, ids = IDs(Rotation.List(slot)) }
	if index then
		queues[index] = saved
	else
		queues[#queues + 1] = saved
	end
	Changed()
	return name
end

--- Loads queue `name` into the list of `slot`. Returns whether it was there.
function Rotation.LoadQueue(name, slot)
	local _, queue = FindQueue(name)
	if not queue then
		return false
	end
	Rotation.Data().slots[slot].ids = IDs(queue.ids)
	Changed()
	Rotation.Check(true)
	return true
end

--- Deletes queue `name`. Returns whether it was there.
function Rotation.DeleteQueue(name)
	local index = FindQueue(name)
	if not index then
		return false
	end
	table.remove(ns.db.trinketQueues, index)
	Changed()
	return true
end

--- For tests: forgets this session's state (a reload).
function Rotation.ResetSession()
	handWorn, released, paused, lastCheck, bindNoted = {}, {}, {}, nil, {}
end
