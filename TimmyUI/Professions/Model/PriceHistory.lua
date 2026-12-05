local _, timmyUI = ...
local ns = timmyUI.Craft

--- Price history: the auction price of each item you keep among your favorites (Prices tab), by
--- day, over the last 30 days, kept apart for each auction house (on WoW Forever your ruleset and
--- faction, elsewhere your realm and faction, as Auctionator keeps its prices). Auctionator tells
--- addons only the last price it saw and how many days ago, so the history is TimmyUI's own: each
--- favorite's price goes under the day Auctionator
--- saw it, whenever Auctionator's prices change (a scan, logging in) and when an item becomes a
--- favorite. A day keeps the last price seen that day. Days more than 30 back go. Unstarring an
--- item deletes its history (the Prices tab asks first).
---
--- Saved in TimmyUIDB.craft.prices.history: [house] = { [itemID] = { [day] = copper } }, the house
--- such as "PvP Alliance" (or "<realm> Alliance"), days counted from local midnight (as
--- Auctionator's are, so its ages line up).
---@class CraftPriceHistory
local History = ns.PriceHistory
local Database = ns.Database
local Events = ns.Events
local Pricing = ns.Pricing

History.DAYS = 30

local EPOCH = time({ year = 2024, month = 1, day = 1, hour = 0 }) -- a local midnight: day 0

--- Today's day number.
---@return integer
function History.Today()
	return math.floor((time() - EPOCH) / 86400)
end

--- A time on day `day` (its noon, clear of daylight saving's hour), for date().
---@param day integer
---@return integer
function History.DayTime(day)
	return EPOCH + day * 86400 + 43200
end

local function Active(rule)
	if rule == nil then
		return false
	end
	local ok, active = pcall(C_GameRules.IsGameRuleActive, rule)
	return ok and active == true
end

-- The ruleset of the realm you're on: "PvP", "PvE", "RP", "RPPvP" or "HC"; nil when the game
-- won't say.
local function Ruleset()
	local rules = Enum and Enum.GameRule
	if not (C_GameRules and C_GameRules.IsGameRuleActive and rules) then
		return nil
	end
	local pvp, rp = Active(rules.PvPRuleset), Active(rules.RPRuleset)
	if pvp and rp then
		return "RPPvP"
	elseif pvp then
		return "PvP"
	elseif rp then
		return "RP"
	elseif Active(rules.HardcoreRuleset) then
		return "HC"
	end
	return "PvE"
end

-- Your auction house, as Auctionator keeps its prices: on WoW Forever, where realm names are
-- regional, the ruleset's and your faction's ("PvP Alliance"); there the realm name the game
-- gives is the instance you landed on, which changes between logins, or nothing at all.
-- Elsewhere the realm's and your faction's. Nil while the game won't say.
local function HouseKey()
	local faction = UnitFactionGroup and UnitFactionGroup("player")
	if type(faction) ~= "string" or faction == "" then
		return nil
	end
	local regional = false
	if RegionalUniqueNamesEnabled then
		local ok, enabled = pcall(RegionalUniqueNamesEnabled)
		regional = ok and enabled == true
	end
	local place = regional and Ruleset() or nil
	if not place then
		local realm = GetRealmName and GetRealmName()
		place = type(realm) == "string" and realm ~= "" and realm or nil
	end
	return place and place .. " " .. faction or nil
end

local function Histories()
	local section = Database.Section("prices")
	if type(section.history) ~= "table" then
		section.history = {}
	end
	return section.history
end

-- Drops days more than DAYS back (and anything that isn't a day's price), then items and
-- auction houses left with none.
local function Prune(today)
	local oldest = today - History.DAYS + 1
	local histories = Histories()
	for key, house in pairs(histories) do
		if type(house) == "table" then
			for itemID, days in pairs(house) do
				if type(days) == "table" then
					for day, price in pairs(days) do
						if type(day) ~= "number" or day < oldest or not ns.Num(price) then
							days[day] = nil
						end
					end
				end
				if type(days) ~= "table" or next(days) == nil then
					house[itemID] = nil
				end
			end
		end
		if type(house) ~= "table" or next(house) == nil then
			histories[key] = nil
		end
	end
end

--- Notes your favorites' prices at this auction house, each under the day Auctionator saw it.
function History.Record()
	local key = HouseKey()
	local favorites = Database.Section("prices").favorites
	if not (key and Pricing.HasAuctionData() and type(favorites) == "table") then
		return
	end
	local today = History.Today()
	local histories = Histories()
	local house = type(histories[key]) == "table" and histories[key] or {}
	histories[key] = house
	for itemID, on in pairs(favorites) do
		if on == true and type(itemID) == "number" then
			local price, age = Pricing.AuctionPrice(itemID)
			local day = age and today - math.floor(age)
			if price and day then -- one more than 30 days back goes with the pruning below
				if type(house[itemID]) ~= "table" then
					house[itemID] = {}
				end
				house[itemID][day] = price
			end
		end
	end
	Prune(today)
end

--- Whether any auction house has a price of item `itemID` saved.
---@param itemID integer
---@return boolean
function History.Has(itemID)
	local histories = Database.Section("prices").history
	for _, house in pairs(type(histories) == "table" and histories or {}) do
		local days = type(house) == "table" and house[itemID]
		if type(days) == "table" and next(days) ~= nil then
			return true
		end
	end
	return false
end

--- Deletes item `itemID`'s prices at every auction house.
---@param itemID integer
function History.Forget(itemID)
	local histories = Database.Section("prices").history
	if type(histories) ~= "table" then
		return
	end
	for key, house in pairs(histories) do
		if type(house) == "table" then
			house[itemID] = nil
			if next(house) == nil then
				histories[key] = nil
			end
		end
	end
end

--- Item `itemID`'s prices at this auction house over the last 30 days, oldest first:
--- { { day = n, price = copper } }.
---@param itemID integer
---@return table[]
function History.Days(itemID)
	local key = HouseKey()
	local histories = Database.Section("prices").history
	local house = key and type(histories) == "table" and histories[key]
	local days = type(house) == "table" and house[itemID]
	local list = {}
	if type(days) == "table" then
		local oldest = History.Today() - History.DAYS + 1
		for day, price in pairs(days) do
			if type(day) == "number" and day >= oldest and ns.Num(price) then
				list[#list + 1] = { day = day, price = price }
			end
		end
	end
	table.sort(list, function(a, b)
		return a.day < b.day
	end)
	return list
end

--- Its lowest, highest and average price over the last 30 days and how many days had one, or nil
--- when none did.
---@param itemID integer
---@return { days: integer, low: integer, high: integer, average: integer }?
function History.Summary(itemID)
	local days = History.Days(itemID)
	if #days == 0 then
		return nil
	end
	local low, high, sum = math.huge, 0, 0
	for _, entry in ipairs(days) do
		low, high, sum = math.min(low, entry.price), math.max(high, entry.price), sum + entry.price
	end
	return { days = #days, low = low, high = high, average = math.floor(sum / #days + 0.5) }
end

--- Called at PLAYER_LOGIN: Auctionator's prices change after a scan and as you log in (CF_PRICES_CHANGED).
function History.Init()
	Events.On("CF_PRICES_CHANGED", History.Record)
end
