local _, timmyUI = ...
local ns = timmyUI.Craft

--- Unit prices of items.
---  * Buying (reagents): the cheaper of a vendor's price and the auction price. A vendor price
---    counts when the shipped data (Data/Vendors.lua) says a vendor of the player's faction sells
---    the item without a stock limit, or when Auctionator saw it at a merchant.
---  * Selling (crafted items): the better of the vendor sell price and the auction price after
---    the 5% auction house cut; items that can't be traded (bind on pickup, quest items) only
---    sell to vendors.
--- Auction prices come from Auctionator's database. Prices are cached per item until the
--- revision changes (Auctionator scan, settings, item data arriving).
---@class CraftPricing
local Pricing = ns.Pricing
local Events = ns.Events
local Database = ns.Database
local Compat = ns.Compat

Pricing.AH_CUT = 0.05

local BIND_ON_PICKUP, BIND_QUEST = 1, 4

local auctionator ---@type table? Auctionator.API.v1
local revision = 0
local buyCache, sellCache = {}, {}
local requested = {} -- itemID -> true while loading, "failed" when the client couldn't load it

local function Call(name, itemID)
	local fn = auctionator and auctionator[name]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, value = pcall(fn, ns.NAME, itemID)
	return ok and ns.Num(value) or nil
end

---@return integer
function Pricing.Revision()
	return revision
end

--- Forgets every cached price and tells listeners (CF_PRICES_CHANGED).
function Pricing.Invalidate()
	wipe(buyCache)
	wipe(sellCache)
	revision = revision + 1
	Events.Fire("CF_PRICES_CHANGED")
end

---@return boolean
function Pricing.HasAuctionData()
	return auctionator ~= nil
end

--- The last auction price Auctionator saw (copper, floored), its age in days and whether it's
--- older than the stale setting. Returns nil when there is none.
---@param itemID integer
---@return integer? price
---@return number? age
---@return boolean stale
function Pricing.AuctionPrice(itemID)
	local price = Call("GetAuctionPriceByItemID", itemID)
	if not price or price <= 0 then
		return nil, nil, false
	end
	local age = Call("GetAuctionAgeByItemID", itemID)
	local stale = age ~= nil and age > Database.Get("staleDays")
	return math.floor(price), age, stale
end

--- What a vendor charges for one item, when the player can buy it from one without limits.
---@param itemID integer
---@return number?
function Pricing.VendorPrice(itemID)
	-- Auctionator only remembers merchants' unlimited, gold-priced items: a price seen in game.
	local seen = Call("GetVendorPriceByItemID", itemID)
	if seen and seen > 0 then
		return seen
	end
	local price = ns.VENDOR_PRICES and ns.VENDOR_PRICES[itemID]
	if not price then
		return nil
	end
	local only = ns.VENDOR_FACTIONS and ns.VENDOR_FACTIONS[itemID]
	if only and only ~= Compat.PlayerFaction() then
		return nil
	end
	return price
end

-- An item's vendor sell price and bind type; nil while the client loads it (asked for once).
local function ItemFacts(itemID)
	local sellPrice, bindType = Compat.ItemSale(itemID)
	if sellPrice == nil and requested[itemID] == nil then
		requested[itemID] = true
		Compat.RequestItem(itemID)
	end
	return sellPrice, bindType
end

---@class CraftPrice
---@field unit number copper for one item
---@field source string "vendor" | "auction"
---@field age number? days, for auction prices
---@field stale boolean

--- What one reagent costs, or nil when nothing is known.
---@param itemID integer
---@return CraftPrice?
function Pricing.Buy(itemID)
	local cached = buyCache[itemID]
	if cached ~= nil then
		return cached or nil
	end
	local vendor = Pricing.VendorPrice(itemID)
	local auction, age, stale = Pricing.AuctionPrice(itemID)
	if stale and Database.Get("ignoreStale") then
		auction = nil
	end
	local price = false
	if vendor and (not auction or vendor <= auction) then
		price = { unit = vendor, source = "vendor", stale = false }
	elseif auction then
		price = { unit = auction, source = "auction", age = age, stale = stale }
	end
	buyCache[itemID] = price
	return price or nil
end

--- What one crafted item sells for (the better of vendor and auction), or nil while unknown.
---@param itemID integer
---@return CraftPrice?
function Pricing.Sell(itemID)
	local cached = sellCache[itemID]
	if cached ~= nil then
		return cached or nil
	end
	local vendor, bind = ItemFacts(itemID)
	if vendor == nil then
		return nil -- loading; not cached so the next call asks again
	end
	local price = false
	local auction, age, stale
	if bind ~= BIND_ON_PICKUP and bind ~= BIND_QUEST then
		auction, age, stale = Pricing.AuctionPrice(itemID)
		if stale and Database.Get("ignoreStale") then
			auction = nil
		end
	end
	local afterCut = auction and math.floor(auction * (1 - Pricing.AH_CUT))
	if afterCut and afterCut > vendor then
		price = { unit = afterCut, source = "auction", age = age, stale = stale }
	elseif vendor > 0 then
		price = { unit = vendor, source = "vendor", stale = false }
	end
	sellCache[itemID] = price
	return price or nil
end

--- Connects to Auctionator when it's loaded. Called at PLAYER_LOGIN.
function Pricing.Init()
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if type(api) == "table" and type(api.GetAuctionPriceByItemID) == "function" then
		auctionator = api
		if type(api.RegisterForDBUpdate) == "function" then
			pcall(api.RegisterForDBUpdate, ns.NAME, function()
				-- Runs inside Auctionator's scan processing: only schedule work here.
				pcall(Events.Debounce, "auctionatorUpdate", 2, Pricing.Invalidate)
			end)
		end
	end
	Events.On("ITEM_DATA_LOAD_RESULT", function(itemID, success)
		itemID = ns.Num(itemID)
		if not (itemID and requested[itemID] == true) then
			return
		end
		if success then
			requested[itemID] = nil
			Events.Debounce("itemDataLoaded", 0.3, Pricing.Invalidate)
		else
			-- Asking again would fail again: the item stays unpriced (no rebuild loop).
			requested[itemID] = "failed"
		end
	end)
	Events.On("CF_SETTINGS_CHANGED", function(key)
		if key == "staleDays" or key == "ignoreStale" then
			Pricing.Invalidate()
		end
	end)
	-- Auctionator builds its price database at PLAYER_LOGIN; forget anything looked up earlier.
	Events.On("PLAYER_ENTERING_WORLD", function(isInitialLogin, isReloadingUi)
		if isInitialLogin or isReloadingUi then
			Pricing.Invalidate()
		end
	end)
end
