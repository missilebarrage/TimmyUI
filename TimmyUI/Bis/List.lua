-- BiS Tracker: your list. The guides' lists (Data.lua) are your class's to look at, as the guides have them:
-- they can't be changed. To change one, make a list of your own from it (New list): a copy of every slot, with
-- a name you give it. Yours can be changed slot by slot, with alternatives under a slot, renamed and deleted.
-- Every character has their own.
--
-- Saved in TimmyUIDB.bis: [GUID] = { list = the list in use ("mage-arcane:raid", a guide's; "yours:3", one of
-- yours), lists = { [ID] = { name, spec (the guide spec whose ranking and notes it uses), from (the list it was
-- copied from), slots = { [inventory slot] = { item = item ID (0: none), alts = { item IDs } } } } }, nextID }.
-- Before 0.1.18 you changed the guides' lists themselves: { changes = { [list] = { [slot] = { item, alts } } } };
-- each list you had changed becomes one of yours as the character logs in.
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
local MAX_LISTS = 50 -- of yours, a character
local MAX_NAME_BYTES = 40
local YOURS = "^yours:(%d+)$"

local data -- TimmyUIDB.bis
local sets -- [list key] = { spec, set }, your class's guides', once asked for
local specs -- [spec key] = spec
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

--- A list's name as typed: no colour codes or other escapes, one space between words, at most 40 bytes (whole
--- letters); nil when nothing is left.
function List.CleanName(text)
	if type(text) ~= "string" then
		return nil
	end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|", "")
	text = text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	text = ns.Truncate(text, MAX_NAME_BYTES):gsub(" $", "")
	return text ~= "" and text or nil
end

local function CleanList(raw)
	local name = type(raw) == "table" and List.CleanName(raw.name)
	if not name then
		return nil
	end
	return {
		name = name,
		spec = type(raw.spec) == "string" and raw.spec or nil,
		from = type(raw.from) == "string" and raw.from or nil,
		slots = CleanSlots(type(raw.slots) == "table" and raw.slots or {}),
	}
end

--- TimmyUIDB.bis, checked (ns.InitDB).
function List.Load(db)
	local clean = {}
	for guid, raw in pairs(type(db.bis) == "table" and db.bis or {}) do
		if type(guid) == "string" and type(raw) == "table" then
			local mine = { list = type(raw.list) == "string" and raw.list or nil, lists = {}, nextID = 1 }
			for id, list in pairs(type(raw.lists) == "table" and raw.lists or {}) do
				local kept = ValidID(id) and CleanList(list)
				if kept then
					mine.lists[id] = kept
					mine.nextID = math.max(mine.nextID, id + 1)
				end
			end
			-- Changes to the guides' lists, from before: for the character to take over as they log in.
			for key, slots in pairs(type(raw.changes) == "table" and raw.changes or {}) do
				local kept = type(key) == "string" and type(slots) == "table" and CleanSlots(slots)
				if kept and next(kept) then
					mine.changes = mine.changes or {}
					mine.changes[key] = kept
				end
			end
			clean[guid] = mine
		end
	end
	db.bis = clean
	data = clean
end

------------------------------------------------------------------------------
-- The guides' lists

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

local function SpecOf(key)
	if not specs then
		specs = {}
		for _, spec in ipairs(Data.SPECS) do
			specs[spec.key] = spec
		end
	end
	return key and specs[key] or nil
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

-- A guide's list's item in `slot`, your side's; nil: none.
local function GuideItem(entry, slot)
	local item = (" " .. entry.set.items):match(" " .. slot .. "=(%d+)")
	return item and List.MySide(tonumber(item)) or nil
end

-- "Arcane Raid BiS": what a list of yours made from a guide's is called at first.
local function GuideName(entry)
	return L.BIS_COPY_NAME:format(entry.spec.name, entry.set.name)
end

------------------------------------------------------------------------------
-- Your lists

local Mine

-- `name`, or "name 2", "name 3"... whichever none of yours (but `except`) has yet.
local function FreeName(lists, name, except)
	local function Taken(wanted)
		for id, list in pairs(lists) do
			if id ~= except and list.name:lower() == wanted:lower() then
				return true
			end
		end
		return false
	end
	local free, number = name, 1
	while Taken(free) do
		number = number + 1
		free = ns.Truncate(name, MAX_NAME_BYTES - 4) .. " " .. number
	end
	return free
end

-- A new list of yours: `slots` (every slot's { item, alts }) under `name`. Returns its key, nil when you have
-- as many as there can be.
local function Add(mine, name, spec, from, slots)
	local count = 0
	for _ in pairs(mine.lists) do
		count = count + 1
	end
	if count >= MAX_LISTS then
		return nil
	end
	local id = mine.nextID
	mine.nextID = id + 1
	mine.lists[id] = { name = FreeName(mine.lists, name), spec = spec, from = from, slots = slots }
	return "yours:" .. id
end

-- The changes made to the guides' lists before 0.1.18, as lists of yours: each guide's list with the changes
-- on it, called "Arcane Raid BiS, edited". The one in use is again.
local function TakeOver(mine)
	local keys = {}
	for key in pairs(mine.changes) do
		keys[#keys + 1] = key
	end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local entry = Sets()[key]
		if entry then
			local slots = {}
			for _, slot in ipairs(List.SLOTS) do
				local changed = mine.changes[key][slot] or {}
				local alts = {}
				for index, id in ipairs(changed.alts or {}) do
					alts[index] = id
				end
				slots[slot] = { item = changed.item or GuideItem(entry, slot) or 0, alts = alts }
			end
			local made = Add(mine, L.BIS_EDITED:format(GuideName(entry)), entry.spec.key, key, slots)
			if made and mine.list == key then
				mine.list = made
			end
		end
	end
	mine.changes = nil
end

-- This character's data.
function Mine()
	local guid = UnitGUID("player") or ""
	data[guid] = data[guid] or { lists = {}, nextID = 1 }
	local mine = data[guid]
	if mine.changes then
		TakeOver(mine)
	end
	return mine
end

-- Your list with key `key`, or nil.
local function Yours(key)
	local id = type(key) == "string" and tonumber(key:match(YOURS))
	return id and Mine().lists[id] or nil, id
end

------------------------------------------------------------------------------
-- The list in use

--- The lists to pick from: your class's guides', by spec, then yours: { { name, sets = { { key, name } } } }.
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
	local ids = {}
	for id in pairs(Mine().lists) do
		ids[#ids + 1] = id
	end
	table.sort(ids)
	if #ids > 0 then
		local choice = { name = L.BIS_YOUR_LISTS, sets = {} }
		for index, id in ipairs(ids) do
			choice.sets[index] = { key = "yours:" .. id, name = Mine().lists[id].name }
		end
		out[#out + 1] = choice
	end
	return out
end

--- The list in use: its key; nil until you pick one.
function List.Current()
	local key = Mine().list
	return key and (Sets()[key] or Yours(key)) and key or nil
end

--- Whether the list in use is yours: one you can change.
function List.IsYours()
	return Yours(List.Current()) ~= nil
end

-- The list in use: { spec, set } of a guide's, { spec, list } of yours; nil: none.
local function Entry()
	local key = List.Current()
	if not key then
		return nil
	end
	local guide = Sets()[key]
	if guide then
		return guide
	end
	local list = Yours(key)
	return { spec = SpecOf(list.spec), list = list }
end

--- What the list in use is called: "Arcane: Raid BiS", or the name you gave yours.
function List.Name()
	local entry = Entry()
	if not entry then
		return nil
	end
	return entry.list and entry.list.name or L.BIS_LIST_NAME:format(entry.spec.name, entry.set.name)
end

--- Puts list `key` in use: one of your class's guides' lists, or yours.
function List.Use(key)
	if (Sets()[key] or Yours(key)) and Mine().list ~= key then
		Mine().list = key
		Changed()
	end
end

--- The guide's ranking for `slot`, the best first: { { item, tag } }. Yours use their spec's.
function List.Options(slot)
	local entry, out = Entry(), {}
	local spec = entry and entry.spec
	local packed = spec and (spec.options[slot] or spec.options[PAIRS[slot] or 0])
	for item, tag in (packed or ""):gmatch("(%d+):(%d+)") do
		out[#out + 1] = { item = List.MySide(tonumber(item)), tag = Data.TAGS[tonumber(tag)] }
	end
	return out
end

--- The random suffix item `item` should have ("of Magic"), or nil.
function List.Note(item)
	local entry = Entry()
	local spec = entry and entry.spec
	return spec and spec.notes and spec.notes[item] or nil
end

--- What a guide's list in use is called, without its details ("Raid BiS"); nil for yours.
function List.Kind()
	local entry = Entry()
	return entry and entry.set and entry.set.name:match("^[^,]+") or nil
end

--- The item in `slot` (nil: none) and its alternatives ({}).
function List.Slot(slot)
	local entry = Entry()
	if not entry then
		return nil, {}
	elseif entry.set then
		return GuideItem(entry, slot), {}
	end
	local kept = entry.list.slots[slot]
	local item = kept and kept.item or 0
	return item ~= 0 and item or nil, kept and kept.alts or {}
end

------------------------------------------------------------------------------
-- Making, naming and deleting lists of yours

--- Makes a list of your own from the one in use (a copy of every slot) and puts it in use; `name`: what to call
--- it (the copy's name unless given). Returns its key, nil when you can't have more.
function List.New(name)
	local entry = Entry()
	if not entry then
		return nil
	end
	local slots = {}
	for _, slot in ipairs(List.SLOTS) do
		local item, alts = List.Slot(slot)
		local copy = {}
		for index, id in ipairs(alts) do
			copy[index] = id
		end
		slots[slot] = { item = item or 0, alts = copy }
	end
	local wanted = List.CleanName(name) or (entry.list and entry.list.name or GuideName(entry))
	local spec = entry.spec and entry.spec.key or entry.list.spec
	local key = Add(Mine(), wanted, spec, entry.list and entry.list.from or List.Current(), slots)
	if key then
		Mine().list = key
		Changed()
	end
	return key
end

--- Gives your list in use the name `name`. Returns whether it took one (nothing left of it: no).
function List.Rename(name)
	local list, id = Yours(List.Current())
	name = List.CleanName(name)
	if not (list and name) then
		return false
	end
	list.name = FreeName(Mine().lists, name, id)
	Changed()
	return true
end

--- Deletes your list in use; the guide's list it came from is in use again (none: pick one).
function List.Delete()
	local list, id = Yours(List.Current())
	if not list then
		return
	end
	local mine = Mine()
	mine.lists[id] = nil
	mine.list = list.from and Sets()[list.from] and list.from or nil
	Changed()
end

------------------------------------------------------------------------------
-- Changing a list of yours

-- Keeps `item` (0: none) and `alts` for `slot` of your list in use.
local function Keep(slot, item, alts)
	local list = Yours(List.Current())
	list.slots[slot] = { item = item, alts = alts and #alts > 0 and alts or nil }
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

--- Puts `item` in `slot` of your list in use (nil: leaves the slot empty). An alternative that becomes the
--- slot's item is no longer one; a ring or trinket already in the other slot changes places with this one's.
--- A guide's list doesn't change.
function List.Set(slot, item)
	if not List.IsYours() then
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

--- Makes `item` an alternative for `slot` of your list in use, or no longer one. Not the slot's own item.
function List.ToggleAlt(slot, item)
	if not List.IsYours() then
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
