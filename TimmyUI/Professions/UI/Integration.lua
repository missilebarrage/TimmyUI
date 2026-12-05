local _, timmyUI = ...
local ns = timmyUI.Craft

--- Connects the Professions part to Blizzard's Professions window through post-hooks (hooksecurefunc,
--- HookScript) and EventRegistry callbacks; Blizzard's tables are only read and its frames only
--- get SetAlpha. One thing can't be done without taint: selecting a recipe in Blizzard's panel
--- (CraftingPage:SelectRecipe, what a click in Blizzard's own list runs, runs inside our click).
--- Crafting isn't protected, so that's harmless out of combat; in combat it doesn't
--- select at all.
---
--- It stays out of the way (the native window as is) when a frame it relies on is
--- missing, the gamepad UI is on, or the window shows someone else's or an NPC's recipes.
---@class CraftIntegration
local Integration = ns.Integration
local Events = ns.Events
local Database = ns.Database
local RecipeSet = ns.RecipeSet
local RecipeList = ns.RecipeList
local Pricing = ns.Pricing
local L = ns.L

-- The extras (cost panel, reagent clicks) run isolated: an error in one is reported (BugSack
-- shows it) without stopping the list.
local isolated = securecallfunction or function(fn, ...)
	return fn(...)
end

local frames = {} -- page, list, form
local ready = false
local context ---@type table? the open profession while this part is active
local lastSignature = nil -- what the list shows (prices aside)
local lastRevision = nil -- the prices it shows
local lastSubject = nil -- profession, search and order of the list shown (scroll resets when it changes)
local formSpell = nil -- the recipe Blizzard's form shows (the list highlights it)

-- Settings that change what the list contains or how rows look.
local LIST_SETTINGS = {
	listOverlay = true,
	sortMode = true,
	showProfit = true,
	colorByDifficulty = true,
	skillUpIcons = true,
	rowHeight = true,
}

local function Missing()
	local frame = ProfessionsFrame
	local page = frame and frame.CraftingPage
	local list = page and page.RecipeList
	local form = page and page.SchematicForm
	local checks = {
		{ "ProfessionsFrame.CraftingPage", page },
		{ "CraftingPage.SelectRecipe", page and page.SelectRecipe },
		{ "RecipeList.ScrollBox", list and list.ScrollBox },
		{ "RecipeList.ScrollBar", list and list.ScrollBar },
		{ "RecipeList.SearchBox", list and list.SearchBox },
		{ "CraftingPage.Init", page and page.Init },
		{ "SchematicForm.Init", form and form.Init },
		{ "SchematicForm.GetRecipeInfo", form and form.GetRecipeInfo },
		{ "C_TradeSkillUI", C_TradeSkillUI },
		{ "CreateScrollBoxListTreeListView", CreateScrollBoxListTreeListView },
		{ "CreateTreeDataProvider", CreateTreeDataProvider },
		{ "ScrollUtil", ScrollUtil },
		{ "EventRegistry", EventRegistry },
	}
	for _, check in ipairs(checks) do
		if not check[2] then
			return check[1]
		end
	end
	frames.page, frames.list, frames.form = page, list, form
	return nil
end

--- The open profession when this part should be active, else nil.
---@return table?
function Integration.Context()
	local trade = C_TradeSkillUI
	if not (ready and trade and Database.Get("listOverlay")) then
		return nil
	end
	if InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() then
		return nil
	end
	if Professions and Professions.InLocalCraftingMode and not Professions.InLocalCraftingMode() then
		return nil
	end
	if
		(trade.IsTradeSkillLinked and trade.IsTradeSkillLinked())
		or (trade.IsTradeSkillGuild and trade.IsTradeSkillGuild())
	then
		return nil
	end
	if ProfessionsUtil and ProfessionsUtil.IsCraftingMinimized and ProfessionsUtil.IsCraftingMinimized() then
		return nil
	end
	local child = trade.GetChildProfessionInfo and trade.GetChildProfessionInfo() or {}
	local base = trade.GetBaseProfessionInfo and trade.GetBaseProfessionInfo() or {}
	local parent = ns.Num(child.parentProfessionID)
	local profession = (parent and parent > 0) and parent or ns.Num(base.professionID)
	if not (profession and profession > 0) then
		return nil
	end
	local info = (ns.Num(child.professionID) or 0) ~= 0 and child or base
	return {
		profession = profession,
		child = ns.Num(info.professionID) or profession,
		skill = ns.Num(info.skillLevel) or 0,
	}
end

local function LearnedSignature(provider)
	if not (provider and provider.ForEach) then
		return "none"
	end
	local count, sum = 0, 0
	provider:ForEach(function(node)
		local data = node:GetData()
		if data.recipeInfo then
			count = count + 1
			sum = (sum + data.recipeInfo.recipeID * (data.recipeInfo.favoritesInstance and 3 or 1)) % 2147483647
		end
	end, false)
	return count .. "/" .. sum
end

local function Signature(ctx, provider)
	local parts = {
		ctx.child,
		ctx.skill,
		ctx.search,
		LearnedSignature(provider),
	}
	local keys = {}
	for key in pairs(LIST_SETTINGS) do
		keys[#keys + 1] = key
	end
	table.sort(keys)
	for _, key in ipairs(keys) do
		parts[#parts + 1] = key .. "=" .. tostring(Database.Get(key))
	end
	return table.concat(parts, "|")
end

--- Rebuilds the list from Blizzard's current recipe tree. When only prices changed, the rows
--- shown get their new profits in place (a rebuild replaces the row frames, which would drop a
--- click in progress), unless the list is ordered by profit.
function Integration.Refresh()
	if not ready then
		return
	end
	local ctx = Integration.Context()
	context = ctx
	if not ctx or not frames.page:IsVisible() then
		RecipeList.SetActive(false)
		isolated(ns.Costs.Update)
		lastSignature = nil
		return
	end
	RecipeList.SetActive(true)
	local provider = frames.list.ScrollBox:GetDataProvider()
	if not (provider and provider.GetRootNode) then
		provider = nil
		ctx.learnedIDs = C_TradeSkillUI.GetFilteredRecipeIDs and C_TradeSkillUI.GetFilteredRecipeIDs() or {}
	end
	ctx.provider = provider
	ctx.search = frames.list.SearchBox:GetText() or ""
	local signature = Signature(ctx, provider)
	local revision = Pricing.Revision()
	if signature == lastSignature and (revision == lastRevision or Database.Get("sortMode") ~= "profit") then
		if revision ~= lastRevision then
			lastRevision = revision
			RecipeSet.Reprice(RecipeList.Model())
		end
		RecipeList.RefreshRows()
		return
	end
	lastSignature, lastRevision = signature, revision
	local subject = ctx.child .. "|" .. ctx.search .. "|" .. tostring(Database.Get("sortMode"))
	local keepScroll = subject == lastSubject
	lastSubject = subject
	local model = RecipeSet.Build(ctx)
	RecipeList.SetModel(model, ctx.child, keepScroll)
	RecipeList.Select(formSpell)
	isolated(ns.Costs.Update)
end

local function ScheduleRefresh()
	Events.Debounce("integrationRefresh", 0, Integration.Refresh)
end

--- The open profession (while this part is active).
---@return table?
function Integration.Current()
	return context
end

--- Selects a learned recipe in Blizzard's window the way a click in Blizzard's own list does:
--- the form (and the Create buttons) show it at once, then Blizzard's hidden list follows.
--- (C_TradeSkillUI.OpenRecipe isn't used: the game can defer its answer, and then the click
--- seemed to do nothing.) Returns false when it can't now (combat).
---@param spell integer
---@return boolean selected
function Integration.SelectNative(spell)
	local info = frames.form and frames.form:GetRecipeInfo()
	if type(info) == "table" and info.recipeID == spell then
		return true -- already shown
	end
	if InCombatLockdown() then
		if not Integration.toldCombat then
			Integration.toldCombat = true
			ns.Print(L.SELECT_AFTER_COMBAT)
		end
		return false
	end
	local recipeInfo = C_TradeSkillUI.GetRecipeInfo(spell)
	if type(recipeInfo) ~= "table" then
		return false
	end
	frames.page:SelectRecipe(recipeInfo)
	return true
end

local function ToggleFavorite(owner, spell)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		local trade = C_TradeSkillUI
		if trade.IsRecipeFavorite(spell) then
			root:CreateButton(L.UNFAVORITE, function()
				trade.SetRecipeFavorite(spell, false)
			end)
		else
			root:CreateButton(L.FAVORITE, function()
				trade.SetRecipeFavorite(spell, true)
			end)
		end
	end)
end

--- What a click on a list row does (mirrors Blizzard's rows).
---@param row CraftRow
---@param mouseButton string
---@param button table the row frame
function Integration.OnRecipeClick(row, mouseButton, button)
	local trade = C_TradeSkillUI
	if mouseButton == "RightButton" then
		if trade.SetRecipeFavorite then
			ToggleFavorite(button, row.spell)
		end
		return
	end
	if IsModifiedClick and IsModifiedClick() then
		local link = trade.GetRecipeLink and trade.GetRecipeLink(row.spell)
		if link and HandleModifiedItemClick and HandleModifiedItemClick(link) then
			return
		end
		if IsModifiedClick("RECIPEWATCHTOGGLE") and trade.SetRecipeTracked then
			local tracked = trade.IsRecipeTracked and trade.IsRecipeTracked(row.spell, false)
			trade.SetRecipeTracked(row.spell, not tracked, false)
		end
		return
	end
	-- The highlight follows Blizzard's form (OnFormInit), so it never shows a recipe the form
	-- doesn't.
	Integration.SelectNative(row.spell)
end

local function OnFormInit(form)
	local info = form.GetRecipeInfo and form:GetRecipeInfo()
	formSpell = type(info) == "table" and ns.Num(info.recipeID) or nil
	-- Whoever selected it (our list, a reagent click, the tracker, a link), the list follows.
	RecipeList.Select(formSpell)
	if context then
		isolated(ns.Reagents.HookSlots, form)
	end
	isolated(ns.Costs.Update)
end

local function Setup()
	if ready then
		return
	end
	local missing = Missing()
	if missing then
		ns.Print(string.format(L.SAFE_MODE, missing))
		return
	end
	ready = true
	RecipeList.Create(frames.list, Integration.OnRecipeClick)
	RecipeList.SetActive(false)
	hooksecurefunc(frames.page, "Init", ScheduleRefresh)
	hooksecurefunc(frames.form, "Init", OnFormInit)
	frames.page:HookScript("OnShow", ScheduleRefresh)
	EventRegistry:RegisterCallback("Professions.ProfessionSelected", ScheduleRefresh, Integration)
	Events.On("CF_SETTINGS_CHANGED", function(key)
		if LIST_SETTINGS[key] then
			ScheduleRefresh()
		end
	end)
	Events.On("CF_PRICES_CHANGED", ScheduleRefresh)
	Events.On("SKILL_LINES_CHANGED", ScheduleRefresh)
	Events.On("NEW_RECIPE_LEARNED", ScheduleRefresh)
	Events.On("BAG_UPDATE_DELAYED", function()
		if context then
			RecipeList.RefreshRows()
		end
	end)
	isolated(ns.Costs.Create, frames.form)
	isolated(ns.Reagents.Install)
	ScheduleRefresh()
end

function Integration.Init()
	if EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", Setup)
	else
		Events.On("ADDON_LOADED", function(name)
			if name == "Blizzard_Professions" then
				Setup()
			end
		end)
	end
end
