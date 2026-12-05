local _, timmyUI = ...
local ns = timmyUI.Craft

--- Recipes as the game describes them (C_TradeSkillUI.GetRecipeSchematic): reagents, the item
--- made and how many. A recipe's schematic never changes during a session, so it's read once.
--- Also answers "which learned recipe of the open profession makes this item?" for reagent
--- clicks.
---@class CraftRecipes
local Recipes = ns.Recipes
local Events = ns.Events

local BASIC_REAGENT = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1

local recipes = {} ---@type table<integer, CraftRecipe|false>
local producers ---@type table<integer, integer>? item -> learned recipe of the open profession
local producersOf ---@type integer? the profession (child skill line) `producers` describes

---@class CraftRecipe
---@field spell integer
---@field product integer the item made (0 for enchantments)
---@field qmin integer
---@field qmax integer
---@field reagents { item: integer, count: integer }[]

--- A recipe's reagents and product, or nil when the game doesn't describe it.
---@param spell integer
---@return CraftRecipe?
function Recipes.Get(spell)
	local recipe = recipes[spell]
	if recipe ~= nil then
		return recipe or nil
	end
	local trade = C_TradeSkillUI
	local schematic = trade and trade.GetRecipeSchematic and trade.GetRecipeSchematic(spell, false)
	if type(schematic) ~= "table" then
		recipes[spell] = false
		return nil
	end
	local qmin = ns.Num(schematic.quantityMin) or 1
	recipe = {
		spell = spell,
		product = ns.Num(schematic.outputItemID) or 0,
		qmin = qmin,
		qmax = math.max(qmin, ns.Num(schematic.quantityMax) or qmin),
		reagents = {},
	}
	for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
		local reagent = slot.reagents and slot.reagents[1]
		local item = reagent and ns.Num(reagent.itemID)
		if item and slot.reagentType == BASIC_REAGENT then
			recipe.reagents[#recipe.reagents + 1] = { item = item, count = ns.Num(slot.quantityRequired) or 1 }
		end
	end
	recipes[spell] = recipe
	return recipe
end

--- A learned recipe of the open profession that makes an item, or nil.
---@param itemID integer
---@return integer?
function Recipes.MadeBy(itemID)
	local trade = C_TradeSkillUI
	local child = trade and trade.GetChildProfessionInfo and trade.GetChildProfessionInfo()
	local open = type(child) == "table" and ns.Num(child.professionID) or 0
	if not producers or producersOf ~= open then
		producers, producersOf = {}, open
		for _, spell in ipairs(trade and trade.GetAllRecipeIDs and trade.GetAllRecipeIDs() or {}) do
			local info = trade.GetRecipeInfo(spell)
			local recipe = type(info) == "table" and info.learned and Recipes.Get(spell)
			if recipe and recipe.product > 0 and not producers[recipe.product] then
				producers[recipe.product] = spell
			end
		end
	end
	return producers[itemID]
end

--- Forgets which recipes the open profession has (a recipe was learned).
function Recipes.Reset()
	producers = nil
end

Events.On("NEW_RECIPE_LEARNED", Recipes.Reset)
