-- BiS Tracker: your list. It starts as one of the sets of your class's guides (Data.lua) and keeps what you
-- change on it: a slot's item, and alternatives for a slot. Each set keeps its own changes, so another set
-- can be looked at without losing them. Every character has their own.
--
-- Saved in TimmyUIDB.bis: [GUID] = { list = "mage-arcane:raid" (the set in use), changes = { [set] = {
-- [inventory slot] = { item = item ID (0: none), alts = { item IDs } } } } }.
local _, ns = ...
local L = ns.L
local Data = ns.BisData
local Sources = ns.BisSources

local List = {}
ns.BisList = List

-- Inventory slots in the order a list shows them, and the pairs whose items can go in either.
List.SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local PAIRS = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }
local RELICS = { PALADIN = true, SHAMAN = true, DRUID = true }
local MAX_ALTS = 12
local MAX_ID = 2 ^ 31 - 1

local data -- TimmyUIDB.bis
local sets -- [set key] = { spec, set }, your class's, once asked for
local otherSide -- [item ID] = your side's version of it

local function Changed()
	ns.Fire("BIS_CHANGED")
end

local function ValidID(id)
	return type(id) == "number" and id >= 1 and id <= MAX_ID and id == math.floor(id)
end

local function PlayerClass()
	return (select(2, UnitClass("player")))
end

------------------------------------------------------------------------------
-- Saved data

local function CleanSlots(raw)
	local slots = {}
	for _, slot in ipairs(List.SLOTS) do
		local entry = raw[slot]
		if type(entry) == "table" then
			local item = (ValidID(entry.item) or entry.item == 0) and entry.item or nil
			local alts, seen = {}, {}
			for _, id in ipairs(type(entry.alts) == "table" and entry.alts or {}) do
				if ValidID(id) and not seen[id] and #alts < MAX_ALTS then
					seen[id] = true
					alts[#alts + 1] = id
				end
			end
			if item or #alts > 0 then
				slots[slot] = { item = item, alts = #alts > 0 and alts or nil }
			end
		end
	end
	return slots
end

--- TimmyUIDB.bis, checked (ns.InitDB).
function List.Load(db)
	local clean = {}
	for guid, raw in pairs(type(db.bis) == "table" and db.bis or {}) do
		if type(guid) == "string" and type(raw) == "table" then
			local mine = { list = type(raw.list) == "string" and raw.list or nil, changes = {} }
			for key, slots in pairs(type(raw.changes) == "table" and raw.changes or {}) do
				local kept = type(key) == "string" and type(slots) == "table" and CleanSlots(slots)
				if kept and next(kept) then
					mine.changes[key] = kept
				end
			end
			clean[guid] = mine
		end
	end
	db.bis = clean
	data = clean
end

-- This character's data.
local function Mine()
	local guid = UnitGUID("player") or ""
	data[guid] = data[guid] or { changes = {} }
	return data[guid]
end

------------------------------------------------------------------------------
-- The guides' sets

local function Sets()
	if not sets then
		sets = {}
		local class = PlayerClass()
		for _, spec in ipairs(Data.SPECS) do
			for _, set in ipairs(spec.class == class and spec.sets or {}) do
				sets[spec.key .. ":" .. set.key] = { spec = spec, set = set }
			end
		end
	end
	return sets
end

--- Your side's version of item `item` (most items have one for both sides).
function List.MySide(item)
	if not otherSide then
		otherSide = {}
		local horde = UnitFactionGroup("player") == "Horde"
		for alliance, hordes in pairs(Data.TWINS) do
			if horde then
				otherSide[alliance] = hordes
			else
				otherSide[hordes] = alliance
			end
		end
	end
	return otherSide[item] or item
end

--- Your class's sets, by spec: { { name, sets = { { key, name } } } }.
function List.Choices()
	local class, out = PlayerClass(), {}
	for _, spec in ipairs(Data.SPECS) do
		if spec.class == class then
			local choice = { name = spec.name, sets = {} }
			for index, set in ipairs(spec.sets) do
				choice.sets[index] = { key = spec.key .. ":" .. set.key, name = set.name }
			end
			out[#out + 1] = choice
		end
	end
	return out
end

--- The set in use: its key; nil until you pick one.
function List.Current()
	local key = Mine().list
	return key and Sets()[key] and key or nil
end

local function Entry()
	local key = List.Current()
	return key and Sets()[key] or nil
end

--- "Arcane: Raid BiS", of the set in use.
function List.Name()
	local entry = Entry()
	return entry and L.BIS_LIST_NAME:format(entry.spec.name, entry.set.name) or nil
end

--- Puts set `key` in use, with the changes you made to it.
function List.Use(key)
	if Sets()[key] and Mine().list ~= key then
		Mine().list = key
		Changed()
	end
end

--- The item the set in use has in `slot`, without your changes; nil: none.
function List.Own(slot)
	local entry = Entry()
	local item = entry and (" " .. entry.set.items):match(" " .. slot .. "=(%d+)")
	return item and List.MySide(tonumber(item)) or nil
end

--- The guide's ranking for `slot`, the best first: { { item, tag } }.
function List.Options(slot)
	local entry, out = Entry(), {}
	local packed = entry and (entry.spec.options[slot] or entry.spec.options[PAIRS[slot] or 0])
	for item, tag in (packed or ""):gmatch("(%d+):(%d+)") do
		out[#out + 1] = { item = List.MySide(tonumber(item)), tag = Data.TAGS[tonumber(tag)] }
	end
	return out
end

--- The random suffix item `item` should have ("of Magic"), or nil.
function List.Note(item)
	local entry = Entry()
	return entry and entry.spec.notes and entry.spec.notes[item] or nil
end

--- What the set in use is called, without its details ("Raid BiS").
function List.Kind()
	local entry = Entry()
	return entry and entry.set.name:match("^[^,]+") or nil
end

------------------------------------------------------------------------------
-- Your changes

local function Changes(make)
	local key, mine = List.Current(), Mine()
	if key and make then
		mine.changes[key] = mine.changes[key] or {}
	end
	return key and mine.changes[key] or nil
end

--- The item in `slot` (nil: none) and its alternatives ({}); and whether you changed any of it.
function List.Slot(slot)
	local changes = Changes()
	local mine = changes and changes[slot]
	local item = mine and mine.item or List.Own(slot)
	return item ~= 0 and item or nil, mine and mine.alts or {}, mine ~= nil
end

-- Keeps `item` (nil: the set's own; 0: none) and `alts` for `slot`; nothing is kept that isn't a change.
local function Keep(slot, item, alts)
	local changes = Changes(true)
	if item == (List.Own(slot) or 0) then
		item = nil
	end
	alts = alts and #alts > 0 and alts or nil
	changes[slot] = (item or alts) and { item = item, alts = alts } or nil
	if not next(changes) then
		Mine().changes[List.Current()] = nil
	end
end

local function Without(alts, item)
	local out = {}
	for _, each in ipairs(alts) do
		if each ~= item then
			out[#out + 1] = each
		end
	end
	return out
end

--- Puts `item` in `slot` (nil: leaves the slot empty). An alternative that becomes the slot's item is no
--- longer one; a ring or trinket already in the other slot changes places with this one's.
function List.Set(slot, item)
	if not List.Current() then
		return
	end
	local old, alts = List.Slot(slot)
	local other = PAIRS[slot]
	if item and other and List.Slot(other) == item then
		local _, others = List.Slot(other)
		Keep(other, old or 0, Without(others, old))
	end
	Keep(slot, item or 0, item and Without(alts, item) or alts)
	Changed()
end

--- Makes `item` an alternative for `slot`, or no longer one. Not the slot's own item.
function List.ToggleAlt(slot, item)
	if not List.Current() then
		return
	end
	local current, alts = List.Slot(slot)
	if item == current then
		return
	end
	local kept = Without(alts, item)
	if #kept == #alts and #alts < MAX_ALTS then
		kept[#kept + 1] = item
	end
	Keep(slot, current or 0, kept)
	Changed()
end

--- `slot` as the set has it, without alternatives; nil: every slot.
function List.Reset(slot)
	local changes = Changes()
	if not changes then
		return
	end
	if slot then
		Keep(slot)
	else
		Mine().changes[List.Current()] = nil
	end
	Changed()
end

--- Whether you changed anything on the set in use.
function List.HasChanges()
	return Changes() ~= nil
end

------------------------------------------------------------------------------
-- Items

--- Whether the game knows item `item`, and whether it goes in `slot`.
function List.Fits(slot, item)
	if not ns.ItemExists(item) then
		return false, false
	end
	local equip = select(4, C_Item.GetItemInfoInstant(item))
	if equip == "INVTYPE_2HWEAPON" then
		return true, slot == 16
	end
	for _, each in ipairs(ns.LootSession.Slots("item:" .. item)) do
		if each == slot then
			return true, true
		end
	end
	return true, false
end

-- What you wear in `slot` (nil: nothing, or the game doesn't say).
local function Worn(slot)
	local item = GetInventoryItemID("player", slot)
	if issecretvalue and issecretvalue(item) then
		return nil
	end
	return item
end

--- "worn", "bags" (your bags or bank), or nil: not yours yet.
function List.Have(item)
	for slot = 1, 18 do
		if Worn(slot) == item then
			return "worn"
		end
	end
	local ok, count = pcall(C_Item.GetItemCount, item, true)
	return ok and type(count) == "number" and count > 0 and "bags" or nil
end

--- How many of the list's items you have, and how many it has.
function List.Progress()
	local have, all = 0, 0
	for _, slot in ipairs(List.SLOTS) do
		local item = List.Slot(slot)
		if item then
			all = all + 1
			have = have + (List.Have(item) and 1 or 0)
		end
	end
	return have, all
end

--- The source of `item` where you are now, if it is something you can still get there: in a dungeon or a
--- raid, one of its drops (or a quest's reward) you don't have yet.
function List.Here(item)
	local _, map = ns.GroupInstance()
	if not map or map == 0 or List.Have(item) then
		return nil
	end
	return Sources.In(item, map)
end

--- How many of the list's items and alternatives are from where you are now.
function List.CountHere()
	local count, seen = 0, {}
	for _, slot in ipairs(List.SLOTS) do
		local item, alts = List.Slot(slot)
		for _, each in ipairs({ item or 0, unpack(alts) }) do
			if each ~= 0 and not seen[each] then
				seen[each] = true
				count = count + (List.Here(each) and 1 or 0)
			end
		end
	end
	return count
end

--- "Head", "Ring", "Relic"...: a slot's name.
function List.SlotName(slot)
	if slot == 18 and RELICS[PlayerClass()] then
		return L.BIS_RELIC
	end
	return L.BIS_SLOTS[slot]
end
