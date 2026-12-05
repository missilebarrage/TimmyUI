local _, timmyUI = ...
local ns = timmyUI.Craft

--- The rows of the recipe list, copied read-only from the tree Blizzard just built for the open
--- profession (so its search, filters, favorites and category order are respected exactly),
--- each with its economics. Sorting by profit flattens the tree into one ranked list.
---@class CraftRecipeSet
local RecipeSet = ns.RecipeSet
local Compat = ns.Compat
local Database = ns.Database
local Economics = ns.Economics
local Recipes = ns.Recipes

---@class CraftRow
---@field kind string "category" | "recipe"
---@field spell integer?
---@field name string
---@field favorite boolean? a copy shown in the favorites group
---@field recipeInfo table? Blizzard's recipe info
---@field evaluation CraftEvaluation?
---@field categoryID integer?
---@field children CraftRow[]?

local function RecipeRow(info)
	local spell = info.recipeID
	local row = {
		kind = "recipe",
		spell = spell,
		name = info.name or Compat.SpellName(spell) or "",
		recipeInfo = info,
		favorite = info.favoritesInstance == true,
	}
	local recipe = Recipes.Get(spell)
	if recipe then
		row.evaluation = Economics.Evaluate(recipe)
	end
	return row
end

-- Copies Blizzard's tree: categories and learned recipe rows, in Blizzard's order.
local function CopyProvider(provider, rows)
	local function Copy(node, into)
		for _, child in ipairs(node:GetNodes()) do
			local data = child:GetData()
			if data.categoryInfo and not data.categoryInfo.unlearned then
				local info = data.categoryInfo
				local row = { kind = "category", categoryID = info.categoryID, name = info.name or "", children = {} }
				into[#into + 1] = row
				Copy(child, row.children)
			elseif data.recipeInfo and data.recipeInfo.learned ~= false then
				into[#into + 1] = RecipeRow(data.recipeInfo)
			end
		end
	end
	Copy(provider:GetRootNode(), rows)
end

local function Flatten(rows, into, seen)
	for _, row in ipairs(rows) do
		if row.kind == "category" then
			Flatten(row.children, into, seen)
		elseif not row.favorite and not seen[row.spell] then
			seen[row.spell] = true
			into[#into + 1] = row
		end
	end
	return into
end

-- Highest profit first; recipes whose profit is unknown last, by name.
local function ProfitOrder(a, b)
	local pa = a.evaluation and a.evaluation.profit
	local pb = b.evaluation and b.evaluation.profit
	if pa and pb and pa ~= pb then
		return pa > pb
	elseif (pa ~= nil) ~= (pb ~= nil) then
		return pa ~= nil
	end
	if a.name ~= b.name then
		return a.name < b.name
	end
	return a.spell < b.spell
end

--- Gives the rows of a model their current economics (after prices changed; same rows, same
--- order).
---@param model CraftListModel?
function RecipeSet.Reprice(model)
	local function Walk(rows)
		for _, row in ipairs(rows) do
			if row.kind == "category" then
				Walk(row.children)
			else
				local recipe = Recipes.Get(row.spell)
				row.evaluation = recipe and Economics.Evaluate(recipe) or nil
			end
		end
	end
	if model then
		Walk(model.rows)
	end
end

---@class CraftListContext
---@field provider table? Blizzard's recipe tree (nil: rows come from learnedIDs)
---@field learnedIDs integer[]? fallback when there is no provider

---@class CraftListModel
---@field rows CraftRow[]
---@field flat boolean rows are one ranked list (profit sort)
---@field learned integer

--- Builds the list for the open profession.
---@param ctx CraftListContext
---@return CraftListModel
function RecipeSet.Build(ctx)
	local rows = {}
	if ctx.provider then
		CopyProvider(ctx.provider, rows)
	else
		for _, spell in ipairs(ctx.learnedIDs or {}) do
			local info = C_TradeSkillUI.GetRecipeInfo(spell)
			if info then
				rows[#rows + 1] = RecipeRow(info)
			end
		end
	end
	local recipes = Flatten(rows, {}, {})
	local model = { rows = rows, flat = false, learned = #recipes }
	if Database.Get("sortMode") == "profit" then
		table.sort(recipes, ProfitOrder)
		model.rows = recipes
		model.flat = true
	end
	return model
end
