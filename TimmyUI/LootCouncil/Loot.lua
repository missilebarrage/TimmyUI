-- Loot council: the master looter's side, and the trades.
--   A corpse: with "Run the loot council" on, the items you loot as master looter at or above the master
--     loot threshold go to the session (Session.lua), named after the boss killed last. The same corpse
--     opened again adds nothing (the game says which corpse an item is on; when it doesn't, the same items
--     within 10 minutes are taken for the same corpse).
--   Add from bags: tradeable items at or above the threshold in your bags that the session lacks.
--   Trade time: what an item's tooltip says is left of its trade time, for the one who holds it.
--   Trading: opening a trade with a winner puts the items awarded to them that you hold into the trade
--     window (up to 6); you click Trade. Once one has left your bags it is marked as traded.
local _, ns = ...
local L = ns.L
local Comm = ns.LootComm
local Session = ns.LootSession
local Plain = Comm.Plain

local Loot = {}
ns.LootCouncilLoot = Loot

local SAME_CORPSE = 10 * 60 -- seconds: the same items again within this are the same corpse
local BOSS = 15 * 60 -- seconds: loot this soon after a boss died is that boss's
local TRADE_SLOTS = MAX_TRADABLE_ITEMS or 6
local BAGS = { 0, 1, 2, 3, 4 }
local ITEM_SLOT = Enum and Enum.LootSlotType and Enum.LootSlotType.Item or 1
local TRADE_LINE = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.TradeTimeRemaining or 36
local UNITS = { d = 86400, h = 3600, m = 60, s = 1 }

local lastWindow -- the last corpse's items without a source: { signature, at }
local lastBoss -- { name, at }
local handed = {} -- items put into the open trade: { index, link, count (in your bags before) }

local function Threshold()
	return Plain(GetLootThreshold and GetLootThreshold(), "number") or 4
end

------------------------------------------------------------------------------
-- Bags

-- Every item in your bags: { bag, slot, link, quality }.
local function BagItems()
	local items = {}
	for _, bag in ipairs(BAGS) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if type(info) == "table" and Plain(info.hyperlink, "string") then
				items[#items + 1] =
					{ bag = bag, slot = slot, link = info.hyperlink, quality = Plain(info.quality, "number") }
			end
		end
	end
	return items
end

-- Whether two links are the same item (the same link, or the same item ID).
local function Same(a, b)
	return a == b or (Session.ItemID(a) ~= nil and Session.ItemID(a) == Session.ItemID(b))
end

--- How many of `link` you carry.
function Loot.Count(link)
	local count = 0
	for _, item in ipairs(BagItems()) do
		count = count + (Same(item.link, link) and 1 or 0)
	end
	return count
end

-- "1 hour 45 min" -> seconds, or nil.
local function Seconds(text)
	local total, any = 0, false
	for number, unit in tostring(text or ""):gmatch("(%d+)%s*(%a)") do
		local factor = UNITS[unit:lower()]
		if factor then
			total, any = total + tonumber(number) * factor, true
		end
	end
	return any and total or nil
end

-- What is left of the trade time of the item in bag `bag`, slot `slot`, in seconds; nil: none.
local function TradeTime(bag, slot)
	if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then
		return nil
	end
	local ok, tip = pcall(C_TooltipInfo.GetBagItem, bag, slot)
	if not ok or type(tip) ~= "table" then
		return nil
	end
	for _, line in ipairs(tip.lines or {}) do
		if line.type == TRADE_LINE then
			return Seconds(Plain(line.leftText, "string"))
		end
	end
	return nil
end

--- What is left of the trade times of the items you hold at or above the master loot threshold: { [item ID]
--- = seconds } (the longest, with several copies).
function Loot.TradeTimes()
	local times, threshold = {}, Threshold()
	for _, item in ipairs(BagItems()) do
		local id = Session.ItemID(item.link)
		if id and item.quality and item.quality >= threshold then
			local left = TradeTime(item.bag, item.slot)
			if left and left > (times[id] or -1) then
				times[id] = left
			end
		end
	end
	return times
end

--- Adds the tradeable items at or above the master loot threshold in your bags that the session lacks.
--- Returns how many.
function Loot.AddFromBags()
	local session = Session.Current()
	if not (Session.IsMasterLooter() or (session and Session.IsMine() and not session.test)) then
		return 0
	end
	-- How many of each item the session has (by item ID: a link in your bags may differ from the corpse's).
	local threshold, held, added, drop = Threshold(), {}, 0, nil
	for _, item in ipairs(session and session.items or {}) do
		local id = Session.ItemID(item.link)
		if id and not item.removed then
			held[id] = (held[id] or 0) + 1
		end
	end
	for _, item in ipairs(BagItems()) do
		local id = Session.ItemID(item.link)
		if id and item.quality and item.quality >= threshold and TradeTime(item.bag, item.slot) then
			if (held[id] or 0) > 0 then
				held[id] = held[id] - 1
			else
				local index = Session.AddItem(item.link, item.quality, nil, nil, drop)
				drop = drop or index -- the items added together are one drop
				added = added + 1
			end
		end
	end
	return added
end

------------------------------------------------------------------------------
-- Corpses

-- The corpse the item in loot slot `slot` is on, when the game says.
local function Source(slot)
	if not GetLootSourceInfo then
		return nil
	end
	local ok, guid = pcall(GetLootSourceInfo, slot)
	return ok and Plain(guid, "string") or nil
end

-- Where you are: the instance's name, or out in the world the zone's ("Mount Hyjal").
local function Place()
	local name, kind = GetInstanceInfo()
	name, kind = Plain(name, "string"), Plain(kind, "string")
	if name and name ~= "" and kind and kind ~= "none" then
		return name
	end
	local zone = GetRealZoneText and Plain(GetRealZoneText(), "string")
	return zone ~= "" and zone or nil
end

local function Opened()
	if not (ns.db.lootCouncilRun and Session.IsMasterLooter()) then
		return
	end
	local threshold, found = Threshold(), {}
	for slot = 1, GetNumLootItems() do
		if GetLootSlotType(slot) == ITEM_SLOT then
			local link = Plain(GetLootSlotLink(slot), "string")
			local quality = Plain(select(5, GetLootSlotInfo(slot)), "number")
			if link and quality and quality >= threshold then
				found[#found + 1] = { link = link, quality = quality, source = Source(slot) }
			end
		end
	end
	if #found == 0 then
		return
	end
	-- Without sources: the same items as the last corpse's, a moment ago, are that corpse again.
	local signature = {}
	for index, item in ipairs(found) do
		signature[index] = (item.source or "") .. item.link
	end
	table.sort(signature)
	signature = table.concat(signature, ";")
	if
		not found[1].source
		and lastWindow
		and lastWindow.signature == signature
		and time() - lastWindow.at < SAME_CORPSE
	then
		return
	end
	lastWindow = { signature = signature, at = time() }
	-- With sources: what the session has from that corpse already.
	local had = {}
	local session = Session.Current()
	for _, item in ipairs(session and Session.IsMine() and session.items or {}) do
		if item.source then
			local key = item.source .. item.link
			had[key] = (had[key] or 0) + 1
		end
	end
	local from = lastBoss and time() - lastBoss.at < BOSS and lastBoss.name or nil
	local place, drop = Place(), nil
	for _, item in ipairs(found) do
		local key = item.source and item.source .. item.link
		if key and (had[key] or 0) > 0 then
			had[key] = had[key] - 1
		else
			local index = Session.AddItem(item.link, item.quality, from, place, drop)
			drop = drop or index -- this corpse's items are one drop
			Session.Current().items[index].source = item.source
		end
	end
end

------------------------------------------------------------------------------
-- Trades

-- The bag and slot of a copy of `link` not taken yet (`taken`: "bag:slot" keys).
local function Find(link, taken)
	for _, item in ipairs(BagItems()) do
		local key = item.bag .. ":" .. item.slot
		if Same(item.link, link) and not taken[key] then
			taken[key] = true
			return item.bag, item.slot
		end
	end
	return nil
end

-- A trade with a winner: their items into the trade window.
local function Fill()
	local session = Session.Current()
	local partner = Plain(UnitGUID("NPC"), "string")
	handed = {}
	if not (session and partner) or session.test or InCombatLockdown() then
		return
	end
	local taken, slot, placed = {}, 1, {}
	for index, item in ipairs(session.items) do
		if item.award == partner and not item.removed and not item.traded then
			local bag, bagSlot = Find(item.link, taken)
			while bag and slot <= TRADE_SLOTS and GetTradePlayerItemLink(slot) do
				slot = slot + 1
			end
			if bag and slot <= TRADE_SLOTS then
				local count = Loot.Count(item.link)
				ClearCursor()
				C_Container.PickupContainerItem(bag, bagSlot)
				ClickTradeButton(slot)
				ClearCursor()
				handed[#handed + 1] = { index = index, link = item.link, count = count }
				placed[#placed + 1] = item.link
				slot = slot + 1
			end
		end
	end
	if #placed > 0 then
		ns.Print(L.LC_TRADE_PLACED:format(table.concat(placed, ", ")))
	end
end

-- The trade is over: the items that left your bags were traded.
local function Closed()
	local session = Session.Current()
	local done = handed
	handed = {}
	for _, entry in ipairs(done) do
		local item = session and session.items[entry.index]
		if item and Loot.Count(entry.link) < entry.count then
			item.traded = true
			ns.Fire("LOOT_COUNCIL_CHANGED", "award", entry.index)
		end
	end
end

function Loot.Init()
	ns.RegisterEvent("LOOT_OPENED", Opened)
	ns.RegisterEvent("ENCOUNTER_END", function(_, name, _, _, success)
		name = Plain(name, "string")
		if name and success == 1 then
			lastBoss = { name = name, at = time() }
		end
	end)
	ns.RegisterEvent("TRADE_SHOW", function()
		C_Timer.After(0.3, Fill)
	end)
	ns.RegisterEvent("TRADE_CLOSED", function()
		C_Timer.After(1, Closed)
	end)
end
