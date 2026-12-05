-- Fake professions API and a working model of Blizzard's Professions window: the recipe
-- list (a tree data provider in a scroll box), the recipe form with reagent slots, the Create
-- buttons, EventRegistry, ScrollUtil, Menu, TooltipDataProcessor... enough for Craft Forever
-- to hook into it the way it does in game. OpenRecipe answers synchronously, as on Forever.
local Module = {}
local Widgets

local function Copy(source)
	local copy = {}
	for key, value in pairs(source) do
		copy[key] = value
	end
	return copy
end

-- Tree data provider (Blizzard_SharedXML/TreeListDataProvider.lua, the parts used) ----------

local Node = {}
Node.__index = Node

local function NewNode(provider, parent, data)
	return setmetatable({ provider = provider, parent = parent, data = data, nodes = {}, collapsed = false }, Node)
end

function Node:GetData()
	return self.data
end
function Node:GetNodes()
	return self.nodes
end
function Node:Insert(data)
	local node = NewNode(self.provider, self, data)
	self.nodes[#self.nodes + 1] = node
	return node
end
function Node:SetCollapsed(collapsed)
	self.collapsed = collapsed == true
end
function Node:ToggleCollapsed()
	self.collapsed = not self.collapsed
end
function Node:IsCollapsed()
	return self.collapsed
end
function Node:SetSortComparator() end
function Node:HasSortComparator()
	return false
end

local function CreateTreeDataProvider()
	local provider = {}
	provider.root = NewNode(provider, nil, {})
	function provider:GetRootNode()
		return self.root
	end
	function provider:ForEach(fn, excludeCollapsed)
		local function Walk(node)
			for _, child in ipairs(node.nodes) do
				fn(child)
				if not (excludeCollapsed and child.collapsed) then
					Walk(child)
				end
			end
		end
		Walk(self.root)
	end
	function provider:Flatten()
		local list = {}
		local function Walk(node)
			for _, child in ipairs(node.nodes) do
				list[#list + 1] = child
				if not child.collapsed then
					Walk(child)
				end
			end
		end
		Walk(self.root)
		return list
	end
	function provider:IsEmpty()
		return #self.root.nodes == 0
	end
	return provider
end

local function CreateDataProvider(items)
	local provider = { collection = items or {} }
	function provider:Flatten()
		return self.collection
	end
	function provider:ForEach(fn)
		for _, item in ipairs(self.collection) do
			fn(item)
		end
	end
	function provider:IsEmpty()
		return #self.collection == 0
	end
	return provider
end

-- Scroll boxes: binding a data provider renders up to 40 visible elements through the view.

local function View(kind)
	local view = { kind = kind }
	function view:SetElementFactory(factory)
		self.factory = factory
	end
	function view:SetElementExtentCalculator(calculator)
		self.extent = calculator
	end
	function view:SetElementInitializer(template, initializer)
		self.factory = function(factory)
			factory(template, initializer)
		end
	end
	return view
end

local function Render(world, box)
	local view = box.view
	local provider = box.dataProvider
	if not (view and view.factory and provider) then
		return
	end
	for _, frame in ipairs(box.rows or {}) do
		frame.elementData = nil
		frame.shown = false
	end
	local pools = {}
	box.rows = {}
	box.pool = box.pool or {}
	for index, element in ipairs(provider:Flatten()) do
		if index > 40 then
			break
		end
		view.factory(function(templateOrType, initializer)
			local key = tostring(templateOrType)
			pools[key] = (pools[key] or 0) + 1
			box.pool[key] = box.pool[key] or {}
			local frame = box.pool[key][pools[key]]
			if not frame then
				frame = Module.CreateFromTemplate(world, templateOrType, box)
				box.pool[key][pools[key]] = frame
			end
			frame.shown = true
			frame.elementData = element
			frame.extent = view.extent and view.extent(index, element) or 20
			box.rows[#box.rows + 1] = frame
			if initializer then
				initializer(frame, element)
			end
		end, element)
	end
end

function Module.DefineWidgets(widgets)
	Widgets = widgets
	widgets.Define("SetDataProvider", function(self, provider, retainScroll)
		self.dataProvider = provider
		self.retainedScroll = retainScroll
		Render(self.world, self)
	end)
	widgets.Define("GetDataProvider", function(self)
		return self.dataProvider
	end)
	widgets.Define("ForEachFrame", function(self, callback)
		for _, frame in ipairs(self.rows or {}) do
			callback(frame, frame.elementData)
		end
	end)
	widgets.Define("FindFrame", function(self, element)
		for _, frame in ipairs(self.rows or {}) do
			if frame.elementData == element then
				return frame
			end
		end
	end)
	widgets.Define("ScrollToElementDataByPredicate", function(self, predicate)
		for _, frame in ipairs(self.rows or {}) do
			if predicate(frame.elementData) then
				self.scrolledTo = frame.elementData
				return frame.elementData
			end
		end
	end)
	widgets.Define("ScrollToElementData", function(self, element)
		self.scrolledTo = element
	end)
	widgets.Define("GetElementData", function(self)
		return self.elementData
	end)
	widgets.Define("GetFrameLevel", function(self)
		return self.frameLevel or (self.parent and (self.parent:GetFrameLevel() + 1)) or 1
	end)
	widgets.Define("SetFrameLevel", function(self, level)
		self.frameLevel = level
	end)
	widgets.Define("SetHighlightAtlas", function(self, atlas)
		self.highlightAtlas = atlas
	end)
	widgets.Define("SetRecipeReagentItem", function(self, recipeID, slot)
		self.recipeReagent = { recipeID, slot }
	end)
	widgets.Define("UpdateCollapsedState", function(self, collapsed)
		self.collapsedState = collapsed
	end)
end

--- Creates the frame a scroll box factory asks for (a frame type or a Blizzard template).
function Module.CreateFromTemplate(world, templateOrType, parent)
	if templateOrType == "Button" or templateOrType == "Frame" then
		return Widgets.Create(world, templateOrType, nil, parent)
	end
	local frame = Widgets.Create(world, "Button", nil, parent, { template = templateOrType })
	if templateOrType == "ProfessionsRecipeListCategoryTemplate" then
		-- ListHeaderVisualTemplate: a collapse button and Game15Font_Shadow text.
		frame.CollapseButton = Widgets.Create(world, "Button", nil, frame)
		function frame:SetNormalFontObject(font)
			self.normalFont = font
		end
		function frame:SetHighlightFontObject(font)
			self.highlightFont = font
		end
		function frame:Init(node)
			local info = node:GetData().categoryInfo
			self.headerText = info.name
			self.headerUnlearned = info.unlearned
			self.collapsedState = node:IsCollapsed()
		end
	end
	return frame
end

-- The Professions window ---------------------------------------------------------------

local function RecipeInfo(world, spell)
	local recipe = world.recipes[spell]
	if not recipe then
		return nil
	end
	return {
		recipeID = spell,
		name = recipe.name or ("Recipe " .. spell),
		learned = recipe.learned ~= false,
		categoryID = recipe.categoryID or 2576,
		relativeDifficulty = recipe.relativeDifficulty,
		maxTrivialLevel = recipe.maxTrivialLevel or 0,
		favorite = recipe.favorite == true,
		numSkillUps = 1,
		canSkillUp = recipe.relativeDifficulty ~= nil and recipe.relativeDifficulty < 3,
	}
end
Module.RecipeInfo = RecipeInfo

local function FilteredRecipeIDs(world)
	local ids = {}
	local search = (world.searchText or ""):lower()
	for spell, recipe in pairs(world.recipes) do
		local visible = recipe.learned ~= false
		if visible and search ~= "" then
			visible = (recipe.name or ""):lower():find(search, 1, true) ~= nil
		end
		if visible and world.filters.makeable then
			visible = (recipe.craftable or 0) > 0
		end
		if visible and world.filters.skillUp then
			visible = recipe.relativeDifficulty ~= nil and recipe.relativeDifficulty < 3
		end
		if visible then
			ids[#ids + 1] = spell
		end
	end
	table.sort(ids)
	return ids
end

-- Builds the recipe tree like Professions.GenerateCraftingDataProvider (learned only).
local function BuildProvider(world)
	local provider = CreateTreeDataProvider()
	local root = provider:GetRootNode()
	local favorites
	local categories = {}
	local order = {}
	for _, spell in ipairs(FilteredRecipeIDs(world)) do
		local info = RecipeInfo(world, spell)
		if info.favorite then
			favorites = favorites or {}
			local copy = Copy(info)
			copy.favoritesInstance = true
			favorites[#favorites + 1] = copy
		end
		local categoryID = info.categoryID
		if not categories[categoryID] then
			categories[categoryID] = {}
			order[#order + 1] = categoryID
		end
		table.insert(categories[categoryID], info)
	end
	if favorites then
		local node = root:Insert({ categoryInfo = { name = "Favorites", categoryID = -1, uiOrder = 0 }, group = 1 })
		for _, info in ipairs(favorites) do
			node:Insert({ recipeInfo = info, order = 0 })
		end
	end
	table.sort(order, function(a, b)
		return (world.categories[a] and world.categories[a].uiOrder or 0)
			< (world.categories[b] and world.categories[b].uiOrder or 0)
	end)
	for _, categoryID in ipairs(order) do
		local category = world.categories[categoryID] or { name = "Category " .. categoryID }
		local node = root:Insert({
			categoryInfo = { name = category.name, categoryID = categoryID, uiOrder = category.uiOrder or 0 },
			group = 2,
		})
		node:Insert({ topPadding = true, order = -1 })
		for _, info in ipairs(categories[categoryID]) do
			node:Insert({ recipeInfo = info, order = 0 })
		end
		node:Insert({ bottomPadding = true, order = 1 })
	end
	return provider
end

local function CreateWindow(world, env)
	local Create = Widgets.Create
	local frame = Create(world, "Frame", "ProfessionsFrame", env.UIParent)
	env.ProfessionsFrame = frame
	frame.shown = false
	local page = Create(world, "Frame", nil, frame)
	page.frameLevel = 100
	frame.CraftingPage = page
	-- Forever's professions overview (the book), shown in place of the recipes.
	frame.BookPage = Create(world, "Frame", nil, frame)
	frame.BookPage.shown = false
	frame.BookPage.frameLevel = 100

	-- The tabs down the window's right side (Camelot's Blizzard_ProfessionsFrame.xml/.lua): the
	-- overview's (ID 1), then seven for professions (IDs 2-8), each under the one before. The
	-- window checks the selected one in RightTabSelected; a profession tab's click casts the
	-- profession's spell (world.professionCasts here), and the trade skill opening (TRADE_SKILL_SHOW,
	-- Module.Open) shows its recipes.
	local function NewTab(id, above)
		local tab = env.CreateFrame("Frame", nil, frame, "LargeSideTabButtonTemplate")
		tab:SetID(id)
		if above then
			tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -2)
		else
			tab:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, -60)
		end
		return tab
	end
	frame.ProfessionsOverviewTab = NewTab(1)
	frame.ProfessionsOverviewTab:SetCustomOnMouseUpHandler(function(tab, button, upInside)
		if button == "LeftButton" and upInside then
			frame:SelectBookPage()
			frame:RightTabSelected(tab)
		end
	end)
	frame.rightProfessionTabs = {}
	for index = 1, 7 do
		local tab = NewTab(index + 1, frame.rightProfessionTabs[index - 1] or frame.ProfessionsOverviewTab)
		tab:SetCustomOnMouseUpHandler(function(self, button, upInside)
			if button == "LeftButton" and upInside then
				world.professionCasts[#world.professionCasts + 1] = self.skillLine
				frame.BookPage:Hide()
				frame.CraftingPage:Show()
				frame:RightTabSelected(self)
			end
		end)
		frame.rightProfessionTabs[index] = tab
	end
	function frame:RightTabSelected(tab)
		self.selectedGamepadTabID = tab:GetID()
		self.selectedSkillLine = tab.skillLine
		self.ProfessionsOverviewTab:SetChecked(tab == self.ProfessionsOverviewTab)
		for _, each in ipairs(self.rightProfessionTabs) do
			each:SetChecked(each == tab)
		end
	end
	function frame:SelectBookPage()
		self.BookPage:Show()
		self.CraftingPage:Hide()
		self:RightTabSelected(self.ProfessionsOverviewTab)
	end
	-- A tab for each of world.professionTabs (skill lines; Tailoring and Cooking unless a test
	-- sets them), the rest hidden; the open profession's tab is checked unless the overview shows.
	function frame:RefreshRightTabs()
		local skillLines = world.professionTabs or { 197, 185 }
		for index, tab in ipairs(self.rightProfessionTabs) do
			tab.skillLine = skillLines[index]
			tab:SetShown(skillLines[index] ~= nil)
		end
		for _, tab in ipairs(self.rightProfessionTabs) do
			if
				tab:IsShown()
				and tab.skillLine == world.profession.base.professionID
				and not self.BookPage:IsShown()
			then
				self:RightTabSelected(tab)
				return
			end
		end
	end
	frame:SetScript("OnShow", function(self)
		self:RefreshRightTabs()
	end)
	local list = Create(world, "Frame", nil, page)
	page.RecipeList = list
	list.ScrollBox = Create(world, "Frame", nil, list, { template = "WowScrollBoxList", allowChildren = true })
	list.ScrollBox.view = View("tree")
	list.ScrollBox.view:SetElementFactory(function(factory, node)
		local data = node:GetData()
		if data.categoryInfo then
			factory("ProfessionsRecipeListCategoryTemplate")
		elseif data.recipeInfo then
			factory("ProfessionsRecipeListRecipeTemplate")
		else
			factory("Frame")
		end
	end)
	list.ScrollBar = Create(world, "EventFrame", nil, list, { allowChildren = true })
	list.SearchBox = Create(world, "EditBox", nil, list)
	list.SearchBox.text = ""
	list.FilterDropdown = Create(world, "Button", nil, list)
	list.NoResultsText = Create(world, "FontString", nil, list)
	local form = Create(world, "Frame", nil, page)
	page.SchematicForm = form
	form.Background = form:CreateTexture(nil, "BACKGROUND")
	form.OutputText = form:CreateFontString(nil, "OVERLAY")
	form.Reagents = Create(world, "Frame", nil, form)
	form.OptionalReagents = Create(world, "Frame", nil, form)
	form.OptionalReagents.shown = false
	form.extraSlotFrames = {}
	form.slots = {}
	form.reagentSlotPool = {
		EnumerateActive = function()
			local index = 0
			return function()
				index = index + 1
				local slot = form.slots[index]
				if slot then
					return slot, true
				end
			end
		end,
	}
	for _, key in ipairs({ "CreateButton", "CreateAllButton", "CreateMultipleInputBox" }) do
		page[key] = Create(world, "Button", nil, page)
	end

	function form:Init(recipeInfo)
		world.formInits = (world.formInits or 0) + 1
		self.currentRecipeInfo = recipeInfo
		local schematic = recipeInfo and env.C_TradeSkillUI.GetRecipeSchematic(recipeInfo.recipeID, false)
		local slots = schematic and schematic.reagentSlotSchematics or {}
		for index, reagentSlot in ipairs(slots) do
			local slot = self.slots[index]
			if not slot then
				slot = Create(world, "Frame", nil, self)
				slot.Button = Create(world, "Button", nil, slot)
				self.slots[index] = slot
			end
			slot.schematic = reagentSlot
			function slot.GetReagentSlotSchematic(s)
				return s.schematic
			end
			-- Like ProfessionsRecipeSlotBaseMixin:Init: these scripts are reset every time.
			slot.Button:SetScript("OnEnter", nil)
			slot.Button:SetScript("OnClick", nil)
			slot.Button:SetScript("OnMouseDown", nil)
		end
		for index = #slots + 1, #self.slots do
			self.slots[index] = nil
		end
	end
	function form:GetRecipeInfo()
		return self.currentRecipeInfo
	end

	-- Like ProfessionsCraftingPageMixin:SelectRecipe: the form shows the recipe, then the list.
	function page:SelectRecipe(recipeInfo)
		world.pageSelects[#world.pageSelects + 1] = recipeInfo.recipeID
		self.SchematicForm:Init(recipeInfo)
		world:FireRegistry("Professions.RecipeSelected", self)
	end
	function page:Init(professionInfo)
		world.pageInits = (world.pageInits or 0) + 1
		local provider = BuildProvider(world)
		self.RecipeList.ScrollBox:SetDataProvider(provider)
		local target = professionInfo and professionInfo.openRecipeID
		local current = self.SchematicForm:GetRecipeInfo()
		local selected
		provider:ForEach(function(node)
			local data = node:GetData()
			if data.recipeInfo and not data.recipeInfo.favoritesInstance then
				local id = data.recipeInfo.recipeID
				if (target and id == target) or (not target and current and id == current.recipeID) then
					selected = data.recipeInfo
				end
				selected = selected or (not target and not current and data.recipeInfo) or nil
			end
		end, false)
		if selected then
			self.SchematicForm:Init(selected)
		end
	end
	return frame
end

function Module.Install(world, env)
	world.recipes = world.recipes or {}
	world.categories = world.categories or {}
	world.filters = { makeable = false, skillUp = false }
	world.searchText = ""
	world.profession = world.profession
		or {
			base = {
				professionID = 197,
				professionName = "Tailoring",
				skillLevel = 60,
				maxSkillLevel = 75,
				skillModifier = 0,
			},
			child = {
				professionID = 2948,
				parentProfessionID = 197,
				professionName = "Tailoring",
				skillLevel = 60,
				maxSkillLevel = 75,
				skillModifier = 0,
			},
		}
	world.tracked = {}
	world.linksInserted = {}
	world.registry = {}
	world.tooltipPostCalls = {}
	world.openedRecipes = {}
	world.pageSelects = {}
	world.professionCasts = {}
	world.sourceTexts = world.sourceTexts or {}

	function world:FireRegistry(event, ...)
		for _, entry in ipairs(self.registry[event] or {}) do
			entry.fn(entry.owner, ...)
		end
	end

	env.CreateTreeDataProvider = CreateTreeDataProvider
	env.CreateDataProvider = CreateDataProvider
	env.CreateScrollBoxListTreeListView = function()
		return View("tree")
	end
	env.CreateScrollBoxListLinearView = function()
		return View("linear")
	end
	env.ScrollBoxConstants = { RetainScrollPosition = true, DiscardScrollPosition = false }
	env.ScrollUtil = {
		InitScrollBoxListWithScrollBar = function(box, bar, view)
			box.view = view
			box.bar = bar
		end,
		AddInitializedFrameCallback = function() end,
	}
	env.EventRegistry = {
		RegisterCallback = function(_, event, fn, owner)
			world.registry[event] = world.registry[event] or {}
			table.insert(world.registry[event], { fn = fn, owner = owner })
		end,
		TriggerEvent = function(_, event, ...)
			world:FireRegistry(event, ...)
		end,
	}
	env.EventUtil = {
		ContinueOnAddOnLoaded = function(name, fn)
			if world.loadedAddons[name] then
				fn()
				return
			end
			world.pendingAddonCallbacks = world.pendingAddonCallbacks or {}
			world.pendingAddonCallbacks[name] = world.pendingAddonCallbacks[name] or {}
			table.insert(world.pendingAddonCallbacks[name], fn)
		end,
	}
	env.TooltipDataProcessor = {
		AddTooltipPostCall = function(kind, fn)
			world.tooltipPostCalls[#world.tooltipPostCalls + 1] = { kind = kind, fn = fn }
		end,
	}
	env.IsModifiedClick = function(action)
		if action == "RECIPEWATCHTOGGLE" then
			return world.modifiers.ctrl == true
		end
		if action == "CHATLINK" then
			return world.modifiers.shift == true
		end
		return world.modifiers.shift == true or world.modifiers.ctrl == true
	end
	env.HandleModifiedItemClick = function(link)
		if world.modifiers.shift and world.chatOpen then
			world.linksInserted[#world.linksInserted + 1] = link
			return true
		end
		return false
	end
	env.InputUtil = {
		IsGamepadUIEnabled = function()
			return world.gamepad == true
		end,
	}
	env.Professions = {
		InLocalCraftingMode = function()
			return not world.npcCrafting
		end,
	}
	env.ProfessionsUtil = {
		IsCraftingMinimized = function()
			return false
		end,
	}
	env.C_XMLUtil = {
		GetTemplateInfo = function(name)
			return name == "ProfessionsRecipeListCategoryTemplate" and { type = "Button" } or nil
		end,
	}
	env.AuctionHouseFrame = nil

	local trade = {}
	env.C_TradeSkillUI = trade
	function trade.GetBaseProfessionInfo()
		return Copy(world.profession.base)
	end
	function trade.GetChildProfessionInfo()
		return Copy(world.profession.child)
	end
	function trade.GetProfessionInfoBySkillLineID(skillLine)
		for _, info in pairs(world.profession) do
			if info.professionID == skillLine then
				return Copy(info)
			end
		end
		return { professionID = 0, skillLevel = 0, maxSkillLevel = 0, skillModifier = 0 }
	end
	function trade.GetRecipeInfo(spell)
		return RecipeInfo(world, spell)
	end
	function trade.GetRecipeSchematic(spell)
		local recipe = world.recipes[spell]
		if not recipe then
			return nil
		end
		local slots = {}
		for index, reagent in ipairs(recipe.reagents or {}) do
			slots[index] = {
				reagents = { { itemID = reagent[1] } },
				quantityRequired = reagent[2],
				reagentType = 1,
				dataSlotIndex = index,
			}
		end
		return {
			recipeID = spell,
			outputItemID = recipe.product,
			quantityMin = recipe.quantity or 1,
			quantityMax = recipe.quantity or 1,
			reagentSlotSchematics = slots,
		}
	end
	function trade.GetCategoryInfo(categoryID)
		local category = world.categories[categoryID]
		if not category or world.noCategoryInfo then
			return nil
		end
		return {
			categoryID = categoryID,
			name = category.name,
			parentCategoryID = category.parent,
			uiOrder = category.uiOrder or 0,
		}
	end
	function trade.GetFilteredRecipeIDs()
		return FilteredRecipeIDs(world)
	end
	function trade.GetAllRecipeIDs()
		local ids = {}
		for spell in pairs(world.recipes) do
			ids[#ids + 1] = spell
		end
		table.sort(ids)
		return ids
	end
	function trade.GetCraftableCount(spell)
		local recipe = world.recipes[spell]
		return recipe and recipe.craftable or 0
	end
	function trade.IsRecipeFavorite(spell)
		local recipe = world.recipes[spell]
		return recipe ~= nil and recipe.favorite == true
	end
	function trade.SetRecipeFavorite(spell, favorite)
		world.recipes[spell].favorite = favorite
	end
	function trade.GetRecipeLink(spell)
		return string.format("|cffffd000|Henchant:%d|h[%s]|h|r", spell, RecipeInfo(world, spell).name)
	end
	function trade.IsRecipeTracked(spell)
		return world.tracked[spell] == true
	end
	function trade.SetRecipeTracked(spell, tracked)
		world.tracked[spell] = tracked
	end
	function trade.IsDataSourceChanging()
		return world.dataSourceChanging == true
	end
	function trade.OpenRecipe(spell)
		world.openedRecipes[#world.openedRecipes + 1] = spell
		-- OPEN_RECIPE_RESPONSE is a synchronous event: Blizzard rebuilds and selects at once.
		local page = env.ProfessionsFrame and env.ProfessionsFrame.CraftingPage
		if page then
			page:Init({ openRecipeID = spell })
		end
	end
	function trade.GetOnlyShowMakeableRecipes()
		return world.filters.makeable
	end
	function trade.GetOnlyShowSkillUpRecipes()
		return world.filters.skillUp
	end
	function trade.AreAnyInventorySlotsFiltered()
		return world.filters.slots ~= nil
	end
	function trade.GetAllFilterableInventorySlotsCount()
		return world.filters.slots and #world.filters.slots or 0
	end
	function trade.GetFilterableInventorySlotName(index)
		return world.filters.slots[index].name
	end
	function trade.IsInventorySlotFiltered(index)
		return world.filters.slots[index].filtered == true
	end
	function trade.GetRecipeSourceText(spell)
		return world.sourceTexts[spell]
	end
	function trade.IsTradeSkillLinked()
		return world.linkedTradeSkill == true
	end
	function trade.IsTradeSkillGuild()
		return false
	end
	function trade.GetTradeSkillDisplayName(skillLine)
		return skillLine == 197 and "Tailoring" or nil
	end
	env.INVTYPE_LEGS = "Legs"
	env.INVTYPE_CHEST = "Chest"
	env.INVTYPE_ROBE = "Chest"
	env.INVTYPE_WAIST = "Waist"
end

--- "Loads" Blizzard_Professions: creates the window and runs ContinueOnAddOnLoaded callbacks.
function Module.Load(world)
	if world.loadedAddons.Blizzard_Professions then
		return world.env.ProfessionsFrame
	end
	local frame = CreateWindow(world, world.env)
	world.baselineGlobals.ProfessionsFrame = true
	world.loadedAddons.Blizzard_Professions = true
	for _, fn in ipairs((world.pendingAddonCallbacks or {}).Blizzard_Professions or {}) do
		fn()
	end
	world:Fire("ADDON_LOADED", "Blizzard_Professions")
	return frame
end

--- Opens the window on the current profession (TRADE_SKILL_SHOW), like the game does: the window
--- handles the event first here (it shows the recipes and checks the profession's tab).
function Module.Open(world)
	local frame = Module.Load(world)
	frame:Show()
	frame.BookPage:Hide()
	frame.CraftingPage:Show()
	frame:RefreshRightTabs()
	world:Fire("TRADE_SKILL_SHOW")
	frame.CraftingPage:Init(world.env.C_TradeSkillUI.GetChildProfessionInfo())
	world:Advance(0.1)
	return frame
end

--- Types in the recipe search box (the game filters and rebuilds the list).
function Module.Search(world, text)
	world.searchText = text
	local page = world.env.ProfessionsFrame.CraftingPage
	page.RecipeList.SearchBox.text = text
	page:Init(world.env.C_TradeSkillUI.GetChildProfessionInfo())
	world:Advance(0.1)
end

return Module
