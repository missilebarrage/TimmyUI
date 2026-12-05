local _, timmyUI = ...
local ns = timmyUI.Craft

--- The Prices tab's favorites are the game's own Auction House favorites (the star on an item in
--- its Buy page): the two are kept the same. The game shares its favorites with addons only while
--- the auction house is open, so that is when they meet:
--- * as it opens, and whenever its favorites change, each item starred on one side and not the
---   other follows the side that changed since they last agreed (the first time, the two lists
---   merge);
--- * the items of the auction house's searches are checked for a star (its favorites search, which
---   it runs itself as it opens, shows every starred item on sale), so stars the Prices tab never
---   saw join it;
--- * a star clicked in the auction house reaches the Prices tab at once, and one clicked on the
---   Prices tab reaches the auction house at once while it is open (else the next time it opens).
--- An item unstarred in the auction house keeps its price history here (the Prices tab asks before
--- deleting one, and the auction house can't); its days age out. Only while the Prices tab is on.
---
--- Saved: prices.ahAgreed = { [item ID] = true }, the favorites both sides had when they last
--- agreed, which tells which side changed since.
---@class CraftAuctionFavorites
local Sync = ns.AuctionFavorites
local Database = ns.Database
local Events = ns.Events
local L = ns.L

local MAX_CHECKED = 500 -- items of a search checked for a star, at most

local pushing = false -- TimmyUI is setting a favorite in the auction house (not your click there)
local following = false -- the Prices tab follows the auction house (nothing to send back)
local comparing = false
local warnedFull = false

local function On()
	return Database.Get("pricesTab") == true
end

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- The favorites both sides had when they last agreed.
local function Agreed()
	local section = Database.Section("prices")
	if type(section.ahAgreed) ~= "table" then
		section.ahAgreed = {}
	end
	return section.ahAgreed
end

local function Mine()
	local favorites = Database.Section("prices").favorites
	return type(favorites) == "table" and favorites or {}
end

-- C_AuctionHouse.<name>(...), guarded: ok, result.
local function API(name, ...)
	local api = C_AuctionHouse
	if not (api and type(api[name]) == "function") then
		return false, nil
	end
	return pcall(api[name], ...)
end

-- Whether the game shares its favorites now (the auction house is open).
local function Available()
	local ok, available = API("FavoritesAreAvailable")
	return ok and available == true
end

local function Key(itemID)
	local ok, key = API("MakeItemKey", itemID)
	return ok and type(key) == "table" and key or nil
end

local function ItemOf(itemKey)
	local id = type(itemKey) == "table" and itemKey.itemID
	if type(id) ~= "number" or Secret(id) or id <= 0 then
		return nil
	end
	return id
end

-- Whether item `itemID` is starred in the auction house (nil: the game doesn't say).
local function There(itemID)
	local key = Key(itemID)
	if not key then
		return nil
	end
	local ok, starred = API("IsFavoriteItem", key)
	if ok and type(starred) == "boolean" then
		return starred
	end
	return nil
end

-- Stars (or unstars) item `itemID` in the auction house. Returns whether it could (its favorites
-- may be full).
local function SetThere(itemID, on)
	local key = Key(itemID)
	if not key then
		return false
	end
	if on then
		local okFull, full = API("HasMaxFavorites")
		if okFull and full == true then
			if not warnedFull then
				warnedFull = true
				ns.Print(L.PRICES_AH_FULL)
			end
			return false
		end
	end
	pushing = true
	local ok = API("SetFavoriteItem", key, on)
	pushing = false
	return ok
end

-- The Prices tab follows the auction house; an item unstarred there keeps its price history.
local function SetMine(itemID, on)
	if ns.Prices.IsFavorite(itemID) == on then
		return
	end
	following = true
	ns.Prices.SetFavorite(itemID, on, true)
	following = false
end

--- Compares the two sides (while the auction house is open): each item starred on one and not the
--- other follows the side that changed since they last agreed.
function Sync.Compare()
	if comparing or not (On() and Available()) then
		return
	end
	comparing = true
	local mine, agreed = Mine(), Agreed()
	local ids = {}
	for id, starred in pairs(mine) do
		if starred == true and type(id) == "number" then
			ids[id] = true
		end
	end
	for id in pairs(agreed) do
		if type(id) == "number" then
			ids[id] = true
		end
	end
	for id in pairs(ids) do
		local here, before, there = mine[id] == true, agreed[id] == true, There(id)
		if there ~= nil then
			if here == there then
				agreed[id] = here or nil
			elseif here == before then -- changed in the auction house
				SetMine(id, there)
				agreed[id] = there or nil
			elseif SetThere(id, here) then -- changed on the Prices tab
				agreed[id] = here or nil
			end
		end
	end
	comparing = false
end

-- An item starred in the auction house that the two hadn't agreed on: the Prices tab stars it too.
local function Starred(id)
	local agreed = Agreed()
	if agreed[id] then
		return -- they had agreed: a change since is Compare's to settle
	end
	SetMine(id, true)
	agreed[id] = true
end

-- The auction house's search results came: those starred there that the two hadn't agreed on
-- join the Prices tab.
local function Results()
	if not (On() and Available()) then
		return
	end
	local ok, results = API("GetBrowseResults")
	if not ok or type(results) ~= "table" then
		return
	end
	for index, result in ipairs(results) do
		if index > MAX_CHECKED then
			break
		end
		local id = type(result) == "table" and ItemOf(result.itemKey)
		if id and not Agreed()[id] and There(id) then
			Starred(id)
		end
	end
end

-- A star clicked in the auction house (its call, hooked): the Prices tab follows at once.
local function Clicked(itemKey, on)
	if pushing or not On() or type(on) ~= "boolean" then
		return
	end
	local id = ItemOf(itemKey)
	if id then
		SetMine(id, on)
		Agreed()[id] = on or nil
	end
end

--- The Prices tab's star changed for item `itemID`: the auction house's follows now while it is
--- open (else Compare sends it the next time it opens).
function Sync.Changed(itemID, on)
	if following or not On() or not Available() then
		return
	end
	if SetThere(itemID, on) then
		Agreed()[itemID] = on or nil
	end
end

function Sync.Init()
	if type(C_AuctionHouse) == "table" and type(C_AuctionHouse.SetFavoriteItem) == "function" and hooksecurefunc then
		hooksecurefunc(C_AuctionHouse, "SetFavoriteItem", Clicked)
	end
	Events.On("AUCTION_HOUSE_SHOW", Sync.Compare)
	Events.On("AUCTION_HOUSE_FAVORITES_UPDATED", Sync.Compare)
	Events.On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", Results)
	Events.On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", Results)
	Events.On("CF_SETTINGS_CHANGED", function(key)
		if key == "pricesTab" then
			Sync.Compare()
		end
	end)
end
