-- Trinkets: what you wear in the two trinket slots and carry in your bags, and their cooldowns,
-- for the bar, its list, the swaps and the rotation (Trinkets/*.lua).
--
-- A cooldown counts once it lasts over 1.5 s: shorter ones are the lock every item gets while you
-- shoot or use a wand. Equipping a trinket with a "Use:" starts 30 s on it, so one with 30 s or
-- less left counts as ready (it is as ready as one put on now would be). A value the game hides
-- from addons (secret) reads as unknown (nil), never as ready.
local _, ns = ...

local Items = {}
ns.TrinketItems = Items

Items.SLOTS = { 13, 14 } -- the top and the bottom trinket
Items.NEAR_READY = 30
local MIN_COOLDOWN = 1.5
-- Enum.ItemBind: bind on equip, and warbound until equipped (it binds to you on equip too).
local BINDS_ON_EQUIP = { [2] = true, [9] = true }
local SLOT_NAMES = { [13] = "TRINKET0SLOT", [14] = "TRINKET1SLOT" }
local EMPTY_TEXTURE = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket"
local QUESTION = 134400 -- INV_Misc_QuestionMark

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end
Items.Secret = Secret

local function Number(value)
	if Secret(value) or type(value) ~= "number" then
		return nil
	end
	return value
end

--- Whether `slot` is a trinket slot.
function Items.IsSlot(slot)
	return slot == 13 or slot == 14
end

--- The other trinket slot.
function Items.Other(slot)
	return slot == 13 and 14 or 13
end

--- Seconds left of a cooldown that started at `start` and lasts `duration`: 0 without one, nil
--- while the game hides it.
function Items.Remaining(start, duration)
	if Secret(start) or Secret(duration) then
		return nil
	end
	if type(start) == "number" and type(duration) == "number" and duration > MIN_COOLDOWN and start > 0 then
		return math.max(0, start + duration - GetTime())
	end
	return 0
end

--- The cooldown of what you wear in `slot`: start, duration (as the game gives them, maybe secret).
function Items.SlotCooldown(slot)
	return GetInventoryItemCooldown("player", slot)
end

--- Seconds left on what you wear in `slot` (0: ready or nothing there; nil: hidden).
function Items.SlotRemaining(slot)
	return Items.Remaining(GetInventoryItemCooldown("player", slot))
end

--- Seconds left on item `id` (0: ready; nil: hidden).
function Items.ItemRemaining(id)
	return Items.Remaining(C_Container.GetItemCooldown(id))
end

--- Whether `remaining` seconds left counts as ready for the rotation.
function Items.Ready(remaining)
	return remaining ~= nil and remaining <= Items.NEAR_READY
end

--- The item worn in `slot`, or nil.
function Items.Worn(slot)
	return Number(GetInventoryItemID("player", slot))
end

--- Whether the game is still moving what is in `slot` (a swap on its way).
function Items.SlotLocked(slot)
	return IsInventoryItemLocked ~= nil and IsInventoryItemLocked(slot) == true
end

------------------------------------------------------------------------------
-- Item data: asked for once each; the bar and the list refresh when it arrives (Trinkets.lua).

local requested = {}

function Items.Request(id)
	if requested[id] or not (C_Item and C_Item.RequestLoadItemDataByID) then
		return
	end
	requested[id] = true
	pcall(C_Item.RequestLoadItemDataByID, id)
end

--- Whether item `id`'s data was asked for (its arrival refreshes the trinkets).
function Items.Requested(id)
	return requested[id] == true
end

--- What the game knows of item `id`: { id, name, link, icon, quality, bind }; name and link are
--- nil until its data has loaded (it is asked for).
function Items.Info(id)
	local name, link, quality, _, _, _, _, _, _, icon, _, _, _, bind = C_Item.GetItemInfo(id)
	if Secret(name) then
		name, link, quality, icon, bind = nil, nil, nil, nil, nil
	end
	if not name then
		Items.Request(id)
	end
	if not icon and C_Item.GetItemIconByID then
		icon = C_Item.GetItemIconByID(id)
	end
	return { id = id, name = name, link = link, icon = icon or QUESTION, quality = quality, bind = bind }
end

--- Item `id`'s name, or "Item <id>" until it has loaded.
function Items.Name(id)
	local name = C_Item.GetItemInfo(id)
	if type(name) == "string" and not Secret(name) then
		return name
	end
	Items.Request(id)
	return ns.L.TRINKET_ITEM_N:format(id)
end

--- Whether item `id` has a "Use:" (its own spell). Unknown until its data loads: false meanwhile.
function Items.HasUse(id)
	if not id then
		return false
	end
	if C_Item.GetItemSpell(id) ~= nil then
		return true
	end
	if not C_Item.GetItemInfo(id) then
		Items.Request(id)
	end
	return false
end

--- Item `id`'s "Use:" spell: name, spell ID (nil without one).
function Items.UseSpell(id)
	return C_Item.GetItemSpell(id)
end

--- Whether item `id` is worn in a trinket slot (from the item's own data, no loading needed).
function Items.IsTrinket(id)
	local _, _, _, equipLoc = C_Item.GetItemInfoInstant(id)
	return equipLoc == "INVTYPE_TRINKET"
end

--- The texture an empty `slot` shows.
function Items.EmptyTexture(slot)
	local info = C_PaperDollInfo and C_PaperDollInfo.GetInventorySlotInfo
	if info then
		local ok, _, texture = pcall(info, SLOT_NAMES[slot])
		if ok and texture then
			return texture
		end
	end
	return EMPTY_TEXTURE
end

local function ByName(a, b)
	local an, bn = a.name or "", b.name or ""
	if an ~= bn then
		return an < bn
	end
	return a.id < b.id
end
Items.ByName = ByName

--- The trinkets in your bags, by name then ID: { id, name, link, icon, quality, bind, bag,
--- bagSlot, bound, locked } each.
function Items.InBags()
	local list = {}
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for bagSlot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local id = Number(C_Container.GetContainerItemID(bag, bagSlot))
			if id and Items.IsTrinket(id) then
				local item = Items.Info(id)
				local info = C_Container.GetContainerItemInfo(bag, bagSlot)
				item.bag, item.bagSlot = bag, bagSlot
				if type(info) == "table" then
					item.bound = info.isBound == true
					item.locked = info.isLocked == true
					item.link = item.link or info.hyperlink
					item.icon = info.iconFileID or item.icon
				end
				list[#list + 1] = item
			end
		end
	end
	table.sort(list, ByName)
	return list
end

--- Your trinket item `id` in the bags (the first one), or nil.
function Items.FindInBags(id)
	for _, item in ipairs(Items.InBags()) do
		if item.id == id then
			return item
		end
	end
	return nil
end

--- The entry for what you wear in `slot`, or nil: as a bag entry, with worn = the slot.
function Items.WornEntry(slot)
	local id = Items.Worn(slot)
	if not id then
		return nil
	end
	local item = Items.Info(id)
	item.worn = slot
	item.link = item.link or GetInventoryItemLink("player", slot)
	item.icon = GetInventoryItemTexture("player", slot) or item.icon
	return item
end

--- Whether putting `item` (a bag entry) on would bind it to you: the game asks first.
function Items.WouldBind(item)
	return item ~= nil and item.bag ~= nil and not item.bound and BINDS_ON_EQUIP[item.bind] == true
end
