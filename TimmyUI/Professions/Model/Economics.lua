local _, timmyUI = ...
local ns = timmyUI.Craft

--- What a craft costs and brings:
---  cost   = sum of reagent unit prices (Pricing.Buy) x counts; unknown when any is unknown.
---           Reagents the player has unticked (they have them already) cost nothing.
---  value  = unit sell value (Pricing.Sell) x average yield; 0 for enchantments (no item to
---           sell: their profit is minus what the reagents cost)
---  profit = value - cost
--- Results are cached per recipe until prices change.
---@class CraftEconomics
local Economics = ns.Economics
local Pricing = ns.Pricing
local Database = ns.Database

local cache = {}
local cacheRevision = nil

---@class CraftEvaluation
---@field spell integer
---@field cost number? copper for one craft's reagents; nil when a price is missing
---@field missing integer[] reagents without any price (unticked ones aside)
---@field parts { item: integer, count: integer, price: CraftPrice?, excluded: boolean }[]
---@field stale boolean some auction price is older than the stale setting
---@field enchant boolean the recipe makes no item
---@field yield number average number of items made
---@field value number? what the made items sell for
---@field valueSource string? "vendor" | "auction"
---@field profit number?

--- Whether the player unticked a reagent (they have it already): its price is left out of
--- every recipe's cost.
---@param itemID integer
---@return boolean
function Economics.IsExcluded(itemID)
	return Database.Section("excluded")[itemID] == true
end

--- Leaves a reagent's price out of (or back in) every cost; every profit is recomputed.
---@param itemID integer
---@param excluded boolean
function Economics.SetExcluded(itemID, excluded)
	Database.Section("excluded")[itemID] = excluded and true or nil
	Pricing.Invalidate()
end

--- Evaluates a recipe.
---@param recipe CraftRecipe
---@return CraftEvaluation
function Economics.Evaluate(recipe)
	local revision = Pricing.Revision()
	if revision ~= cacheRevision then
		cache, cacheRevision = {}, revision
	end
	local cached = cache[recipe.spell]
	if cached then
		return cached
	end
	local result = {
		spell = recipe.spell,
		parts = {},
		missing = {},
		stale = false,
		enchant = recipe.product == 0,
		yield = (recipe.qmin + recipe.qmax) / 2,
	}
	local cost = 0
	for _, reagent in ipairs(recipe.reagents) do
		local price = Pricing.Buy(reagent.item)
		local excluded = Economics.IsExcluded(reagent.item)
		result.parts[#result.parts + 1] =
			{ item = reagent.item, count = reagent.count, price = price, excluded = excluded }
		if not excluded then
			if price then
				cost = cost + price.unit * reagent.count
				result.stale = result.stale or price.stale
			else
				result.missing[#result.missing + 1] = reagent.item
			end
		end
	end
	if #result.missing == 0 then
		result.cost = cost
	end
	if result.enchant then
		result.value = 0
	else
		local sell = Pricing.Sell(recipe.product)
		if sell then
			result.value = sell.unit * result.yield
			result.valueSource = sell.source
			result.stale = result.stale or sell.stale
		end
	end
	if result.cost and result.value then
		result.profit = result.value - result.cost
	end
	cache[recipe.spell] = result
	return result
end

function Economics.Invalidate()
	cache, cacheRevision = {}, nil
end
