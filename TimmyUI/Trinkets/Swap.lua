-- Trinkets > swapping: putting a trinket on, now or as soon as the game allows it.
--
-- A swap picks the item up (from the bags, or from the other trinket slot) and drops it on the
-- slot, as dragging it there by hand does; what was there goes where the new one came from. When
-- the item is still on the cursor afterwards, the game refused: it goes back, and nothing is
-- swapped for the next 3 s.
--
-- Trinkets can't change in combat: a swap then waits for the end of the fight. It waits too while
-- you are dead (Feign Death aside) and, for one you pick yourself, while you cast or choose a
-- spell's target (a swap then would be refused or stop the cast). Each slot has at most one
-- waiting swap; the bar shows it, and right-clicking the slot cancels it. Waiting swaps are tried
-- when the fight ends, when your cast ends, when you are alive again and twice a second; one the
-- game keeps refusing is dropped after 20 tries, and one whose item has left your bags at once.
--
-- An item that binds when equipped and isn't bound to you yet goes on only when you pick it, and
-- through the game's own question (Equip it there, or cancel). Nothing else puts one on.
local _, ns = ...
local L = ns.L
local Items = ns.TrinketItems

local Swap = {}
ns.TrinketSwap = Swap

local REFUSED_WAIT = 3 -- seconds without swaps after the game refused one
local TRIES = 20 -- tries of a waiting swap the game keeps refusing

local waiting = {} -- [slot] = the waiting swap: an item entry, with how, tries
local refusedUntil = 0
local refusedSaid = {} -- [item ID]: its refusal was said once
local bindSaid = {} -- [item ID]: that it isn't put on by itself was said once

local Secret = Items.Secret

local function Changed()
	ns.Fire("TRINKET_WAITING_CHANGED")
end

local function Name(item)
	return item.name or Items.Name(item.id)
end

--- Whether you are dead (as the game counts it for swaps: Feign Death is not).
function Swap.Dead()
	if not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") == true) then
		return false
	end
	return not (UnitIsFeignDeath and UnitIsFeignDeath("player") == true)
end

--- Whether something is on the cursor or a spell waits for its target: a swap would get in the way.
function Swap.HandsBusy()
	return (CursorHasItem and CursorHasItem() == true) or (SpellIsTargeting and SpellIsTargeting() == true) or false
end

--- Whether you are casting or channelling anything (fishing and mining too).
function Swap.Casting()
	for _, info in ipairs({ UnitCastingInfo or false, UnitChannelInfo or false }) do
		if info then
			local ok, name = pcall(info, "player")
			if ok and (Secret(name) or name ~= nil) then
				return true
			end
		end
	end
	return false
end

--- Whether the game refused a swap a moment ago (nothing is tried before the wait is over).
function Swap.Refused()
	return GetTime() < refusedUntil
end

-- Where `entry`'s item is now: the entry itself, a fresh one if it moved in the bags, the entry
-- of the other slot wearing it, "here" (worn in `slot` already), or nil (gone).
local function Locate(entry, slot)
	local id = entry.id
	if entry.worn then
		if entry.worn == slot then
			return "here"
		end
		if Items.Worn(entry.worn) == id then
			return entry
		end
	elseif entry.bag and C_Container.GetContainerItemID(entry.bag, entry.bagSlot) == id then
		local info = C_Container.GetContainerItemInfo(entry.bag, entry.bagSlot)
		entry.locked = type(info) == "table" and info.isLocked == true
		return entry
	end
	local found = Items.FindInBags(id)
	if found then
		return found
	end
	local other = Items.Other(slot)
	if Items.Worn(other) == id then
		return Items.WornEntry(other)
	end
	if Items.Worn(slot) == id then
		return "here"
	end
	return nil
end

local function PickUp(item)
	if item.worn then
		PickupInventoryItem(item.worn)
	else
		C_Container.PickupContainerItem(item.bag, item.bagSlot)
	end
end

local function CursorHolds(id)
	local kind, cursorID = GetCursorInfo()
	if Secret(kind) or Secret(cursorID) then
		return true
	end
	return kind == "item" and cursorID == id
end

-- Asks the game for the swap. Returns "done", "here", "missing", "cursor" (something is on the
-- cursor), "bind" (asked through the game, or left alone), "busy" (the item or the slot is still
-- moving from the last swap) or "refused".
local function Send(entry, slot, byHand)
	local item = Locate(entry, slot)
	if item == "here" then
		return "here"
	elseif not item then
		return "missing"
	end
	if CursorHasItem() then
		return "cursor"
	end
	if Items.WouldBind(item) then
		if byHand then
			pcall(C_Item.EquipItemByName, item.link or item.id, slot)
			ns.Print(L.TRINKET_BIND_ASK:format(Name(item)))
		elseif not bindSaid[item.id] then
			bindSaid[item.id] = true
			ns.Print(L.TRINKET_BIND_SKIP:format(Name(item)))
		end
		return "bind"
	end
	if Items.SlotLocked(slot) or item.locked or (item.worn and Items.SlotLocked(item.worn)) then
		return "busy"
	end
	local takenOff = Items.Worn(slot)
	PickUp(item)
	PickupInventoryItem(slot)
	local refused = false
	if CursorHasItem() then
		refused = CursorHolds(item.id)
		PickUp(item) -- back where it came from
	end
	if refused or CursorHasItem() then
		ClearCursor()
		refusedUntil = GetTime() + REFUSED_WAIT
		if not refusedSaid[item.id] then
			refusedSaid[item.id] = true
			ns.Print(L.TRINKET_REFUSED:format(Name(item)))
		end
		return "refused"
	end
	ns.Fire("TRINKET_SWAPPED", slot, item.id, takenOff, item.bag ~= nil)
	return "done"
end

-- Keeps the swap for later; the same item waiting for the other slot moves here (it can only go
-- on once). `message`: said in chat, with the item's name.
local function Wait(entry, slot, how, message)
	for other, swap in pairs(waiting) do
		if other ~= slot and swap.id == entry.id then
			waiting[other] = nil
		end
	end
	local swap = {}
	for key, value in pairs(entry) do
		swap[key] = value
	end
	swap.how, swap.tries = how, 0
	waiting[slot] = swap
	if message then
		ns.Print(message:format(Name(entry)))
	end
	Changed()
	return "queued"
end

--- Puts `entry`'s item (an entry of Items: in the bags, or worn in the other slot) on in trinket
--- slot `slot`: now if the game allows it, else as soon as it does. `how`: "hand" (you picked
--- it), "rotation" or nil. Returns "done", "queued" (it waits), "here", "missing", "cursor",
--- "bind", "busy" or "refused".
function Swap.Equip(entry, slot, how)
	if entry.worn == slot then
		return "here"
	end
	local byHand = how == "hand"
	if Swap.Dead() then
		return Wait(entry, slot, how, byHand and L.TRINKET_WAIT_ALIVE or nil)
	end
	if InCombatLockdown() then
		return Wait(entry, slot, how, byHand and L.TRINKET_WAIT_COMBAT or nil)
	end
	if byHand and (Swap.Casting() or (SpellIsTargeting and SpellIsTargeting() == true)) then
		return Wait(entry, slot, how, L.TRINKET_WAIT_CAST)
	end
	local result = Send(entry, slot, byHand)
	if result == "done" or result == "here" then
		if waiting[slot] then
			waiting[slot] = nil
			Changed()
		end
	elseif result == "cursor" then
		if byHand then
			ns.Print(L.TRINKET_CURSOR)
		end
	elseif byHand and (result == "busy" or result == "refused") then
		return Wait(entry, slot, how, L.TRINKET_WAIT_RETRY)
	end
	return result
end

--- The swap waiting for `slot`, or nil: the item's entry, with .how ("hand", "rotation", nil).
function Swap.Waiting(slot)
	return waiting[slot]
end

--- Whether any swap waits.
function Swap.AnyWaiting()
	return next(waiting) ~= nil
end

--- Cancels the swap waiting for `slot` (right-click on the bar). Returns whether there was one.
function Swap.Cancel(slot, quiet)
	local swap = waiting[slot]
	if not swap then
		return false
	end
	waiting[slot] = nil
	if not quiet then
		ns.Print(L.TRINKET_CANCELLED:format(Name(swap)))
	end
	Changed()
	return true
end

--- Drops every waiting swap (the feature went off).
function Swap.Clear()
	if next(waiting) then
		waiting = {}
		Changed()
	end
end

--- Tries the waiting swaps, when the game allows swaps now. Returns whether any waits or was done.
function Swap.Flush()
	if not next(waiting) then
		return false
	end
	if InCombatLockdown() or Swap.Dead() or Swap.HandsBusy() or Swap.Casting() or Swap.Refused() then
		return true
	end
	local pending = waiting
	waiting = {}
	for slot, swap in pairs(pending) do
		local busy = Items.SlotLocked(slot)
		local result = Send(swap, slot, swap.how == "hand")
		if result == "done" then
			ns.Print(L.TRINKET_SWAPPED:format(Name(swap)))
		elseif result ~= "bind" and result ~= "missing" and result ~= "here" then
			-- Not done yet and still yours: tried again, but not forever while the game refuses.
			swap.tries = swap.tries + (busy and 0 or 1)
			if swap.tries < TRIES then
				waiting[slot] = swap
			end
		end
	end
	Changed()
	return true
end
