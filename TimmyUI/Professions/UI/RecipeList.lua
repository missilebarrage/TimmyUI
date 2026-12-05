local _, timmyUI = ...
local ns = timmyUI.Craft

--- The compact recipe list. It lies over the native list's scroll area (Blizzard's search box
--- and filter button stay usable above it); the native rows underneath are made invisible
--- (alpha only) and can't be reached by the mouse. A header line holds the sort menu and the
--- profit column's caption.
---@class CraftRecipeList
local RecipeList = ns.RecipeList
local Rows = ns.Rows
local Style = ns.Style
local Database = ns.Database
local Format = ns.Format
local Events = ns.Events
local L = ns.L

local SEPARATOR = "  |cff808080·|r  "

local frame ---@type table?
local native ---@type table? Blizzard's RecipeList
local scrollBox, scrollBar, header, sortButton, caption, emptyText
local model ---@type CraftListModel?
local childLine ---@type integer? collapse states are kept per profession child line
local state = { selectedSpell = nil }
local onRecipeClick ---@type function?

local SORT_LABELS = { category = "SORT_CATEGORY", profit = "SORT_PROFIT" }

local function Collapsed()
	local ui = Database.Section("ui")
	if type(ui.collapsed) ~= "table" then
		ui.collapsed = {}
	end
	local key = childLine or 0
	if type(ui.collapsed[key]) ~= "table" then
		ui.collapsed[key] = {}
	end
	return ui.collapsed[key]
end

local function CraftableCount(spell)
	local trade = C_TradeSkillUI
	local count = trade and trade.GetCraftableCount and trade.GetCraftableCount(spell)
	return ns.Num(count) or 0
end
state.CraftableCount = CraftableCount

local function Money(amount)
	return amount and Format.Money(amount, { compact = true }) or Format.Unknown()
end

--- The tooltip line under a recipe's item: what its reagents cost and what it sells for.
---@param evaluation CraftEvaluation
---@return string
function RecipeList.CostLine(evaluation)
	local text = L.COST .. " " .. Money(evaluation.cost)
	if not evaluation.enchant then
		text = text .. SEPARATOR .. L.SELLS .. " " .. Money(evaluation.value)
		if evaluation.valueSource then
			local source = evaluation.valueSource == "auction" and L.SOURCE_AUCTION or L.SOURCE_VENDOR
			text = text .. " (" .. source .. ")"
		end
	end
	return text
end

local function ShowTooltip(button)
	local row = button.row
	if not row then
		return
	end
	button.Label:SetTextColor(HIGHLIGHT_FONT_COLOR:GetRGB())
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	local recipe = ns.Recipes.Get(row.spell)
	if recipe and recipe.product > 0 then
		GameTooltip:SetItemByID(recipe.product)
	else
		GameTooltip:SetSpellByID(row.spell)
	end
	local evaluation = row.evaluation
	if evaluation and Database.Get("showProfit") then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(RecipeList.CostLine(evaluation), 1, 1, 1)
		local unticked = {}
		for _, part in ipairs(evaluation.parts) do
			if part.excluded then
				unticked[#unticked + 1] = C_Item.GetItemNameByID(part.item) or ("#" .. part.item)
			end
		end
		if #unticked > 0 then
			GameTooltip:AddLine(L.NOT_COUNTED:format(table.concat(unticked, ", ")), 0.6, 0.6, 0.6, true)
		end
		if evaluation.stale then
			GameTooltip:AddLine(L.STALE_NOTE:format(Database.Get("staleDays")), 0.6, 0.6, 0.6, true)
		elseif #evaluation.missing > 0 and not ns.Pricing.HasAuctionData() then
			GameTooltip:AddLine(L.NEEDS_AUCTIONATOR, 0.6, 0.6, 0.6, true)
		end
	end
	GameTooltip:Show()
end

local function HideTooltip(button)
	if button.row and button.labelColor then
		button.Label:SetTextColor(button.labelColor:GetRGB())
	end
	GameTooltip:Hide()
end

local function RecipeClick(button, mouseButton)
	local row = button.row
	if not row then
		return
	end
	if onRecipeClick then
		onRecipeClick(row, mouseButton, button)
	end
end

local function Factory(factory, node)
	local data = node:GetData()
	if data.categoryInfo then
		factory(Rows.CATEGORY_TEMPLATE, function(button, categoryNode)
			Rows.InitCategory(button, categoryNode)
			button:SetScript("OnClick", function(clicked)
				categoryNode:ToggleCollapsed()
				local collapsed = categoryNode:IsCollapsed()
				local categoryID = categoryNode:GetData().categoryInfo.categoryID
				if categoryID then
					Collapsed()[categoryID] = collapsed or nil
				end
				clicked:UpdateCollapsedState(collapsed)
			end)
		end)
	else
		factory("Button", function(button, recipeNode)
			Rows.InitRecipe(button, recipeNode:GetData().row, state)
			button:SetScript("OnClick", RecipeClick)
			button:SetScript("OnEnter", ShowTooltip)
			button:SetScript("OnLeave", HideTooltip)
		end)
	end
end

local function Extent(_, node)
	if node:GetData().categoryInfo then
		return Style.CategoryHeight()
	end
	return Style.RowHeight()
end

local function UpdateHeader()
	if not header then
		return
	end
	sortButton.Text:SetText(string.format(L.SORT_BUTTON, L[SORT_LABELS[Database.Get("sortMode")]]))
	caption:SetText(Database.Get("showProfit") and L.CAPTION_PROFIT or "")
end

local function OpenSortMenu(owner)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(L.SORT_TITLE)
		for _, mode in ipairs({ "category", "profit" }) do
			root:CreateRadio(L[SORT_LABELS[mode]], function()
				return Database.Get("sortMode") == mode
			end, function()
				Database.Set("sortMode", mode)
			end, mode)
		end
	end)
end

--- Creates the list over Blizzard's recipe list (once).
---@param recipeList table ProfessionsFrame.CraftingPage.RecipeList
---@param clickHandler function(row, mouseButton, button)
function RecipeList.Create(recipeList, clickHandler)
	if frame then
		return frame
	end
	native = recipeList
	onRecipeClick = clickHandler
	frame = CreateFrame("Frame", "TimmyUICraftList", recipeList)
	frame:SetPoint("TOPLEFT", recipeList.ScrollBox, "TOPLEFT", 0, 0)
	frame:SetPoint("BOTTOMRIGHT", recipeList.ScrollBar, "BOTTOMRIGHT", 0, 0)
	frame:SetFrameLevel(recipeList.ScrollBox:GetFrameLevel() + 20)
	frame:EnableMouse(true)
	frame:EnableMouseWheel(true)

	header = CreateFrame("Frame", nil, frame)
	header:SetPoint("TOPLEFT", 0, 0)
	header:SetPoint("TOPRIGHT", 0, 0)
	header:SetHeight(Style.LIST_HEADER_HEIGHT)
	sortButton = CreateFrame("Button", nil, header)
	sortButton:SetPoint("LEFT", 2, 0)
	sortButton:SetSize(130, Style.LIST_HEADER_HEIGHT)
	local sortText = sortButton:CreateFontString(nil, "OVERLAY")
	sortText:SetFontObject(Style.SmallFont())
	sortText:SetPoint("LEFT", 0, 0)
	sortText:SetJustifyH("LEFT")
	sortText:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
	sortButton.Text = sortText
	local arrow = sortButton:CreateTexture(nil, "OVERLAY")
	arrow:SetSize(10, 6)
	arrow:SetPoint("LEFT", sortText, "RIGHT", 3, 0)
	Style.SetAtlas(arrow, Style.ATLAS.dropdownArrow)
	sortButton:SetScript("OnClick", OpenSortMenu)
	sortButton:SetScript("OnEnter", function(self)
		self.Text:SetTextColor(HIGHLIGHT_FONT_COLOR:GetRGB())
	end)
	sortButton:SetScript("OnLeave", function(self)
		self.Text:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
	end)
	caption = header:CreateFontString(nil, "OVERLAY")
	caption:SetFontObject(Style.SmallFont())
	caption:SetPoint("RIGHT", -14, 0)
	caption:SetJustifyH("RIGHT")
	caption:SetTextColor(NORMAL_FONT_COLOR:GetRGB())

	scrollBox = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
	scrollBox:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
	scrollBox:SetPoint("BOTTOMRIGHT", recipeList.ScrollBox, "BOTTOMRIGHT", 0, 0)
	scrollBar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
	scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 0, 0)
	scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 0, 0)
	local view = CreateScrollBoxListTreeListView(Style.LIST_INDENT, 2, 4, 0, 4, 1)
	view:SetElementFactory(Factory)
	view:SetElementExtentCalculator(Extent)
	ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)

	emptyText = frame:CreateFontString(nil, "OVERLAY")
	emptyText:SetFontObject(GameFontNormal)
	emptyText:SetPoint("TOP", 0, -60)
	emptyText:SetWidth(200)
	emptyText:SetText(L.NO_RECIPES)
	emptyText:Hide()

	Events.On("CF_SETTINGS_CHANGED", function(key)
		if key == "showProfit" or key == "sortMode" then
			UpdateHeader()
		end
	end)
	UpdateHeader()
	return frame
end

--- Shows the list and hides the native rows (or the reverse).
---@param active boolean
function RecipeList.SetActive(active)
	if not (frame and native) then
		return
	end
	local alpha = active and 0 or 1
	native.ScrollBox:SetAlpha(alpha)
	native.ScrollBar:SetAlpha(alpha)
	if native.NoResultsText then
		native.NoResultsText:SetAlpha(alpha)
	end
	frame:SetShown(active)
end

local function BuildProvider(rows, flat)
	local provider = CreateTreeDataProvider()
	local root = provider:GetRootNode()
	local collapsed = Collapsed()
	local function Add(parent, list)
		for _, row in ipairs(list) do
			if row.kind == "category" and not flat then
				local node = parent:Insert({
					categoryInfo = { name = row.name, categoryID = row.categoryID, hasProgressBar = false },
				})
				if row.categoryID and collapsed[row.categoryID] then
					node:SetCollapsed(true)
				end
				Add(node, row.children)
			elseif row.kind == "recipe" then
				parent:Insert({ row = row })
			end
		end
	end
	Add(root, rows)
	return provider
end

--- Shows a new model. The scroll position stays unless the list's subject changed (another
--- profession, search or order).
---@param newModel CraftListModel
---@param line integer the profession's child skill line
---@param keepScroll boolean?
function RecipeList.SetModel(newModel, line, keepScroll)
	model = newModel
	if not scrollBox then
		return
	end
	childLine = line
	local provider = BuildProvider(newModel.rows, newModel.flat)
	scrollBox:SetDataProvider(
		provider,
		keepScroll and ScrollBoxConstants.RetainScrollPosition or ScrollBoxConstants.DiscardScrollPosition
	)
	emptyText:SetShown(#newModel.rows == 0)
	UpdateHeader()
end

---@return CraftListModel?
function RecipeList.Model()
	return model
end

--- Marks a recipe as selected (nil clears).
---@param spell integer?
function RecipeList.Select(spell)
	state.selectedSpell = spell
	if not scrollBox then
		return
	end
	scrollBox:ForEachFrame(function(button)
		if button.row then
			Rows.SetSelected(button, spell ~= nil and button.row.spell == spell)
		end
	end)
end

---@return integer?
function RecipeList.Selected()
	return state.selectedSpell
end

--- Scrolls the list just enough to show a recipe's row (when its category is open).
---@param spell integer
function RecipeList.ScrollTo(spell)
	if not scrollBox then
		return
	end
	scrollBox:ScrollToElementDataByPredicate(function(node)
		local row = node:GetData().row
		return row ~= nil and row.spell == spell
	end, ScrollBoxConstants.AlignNearest)
end

--- Re-fills the visible rows (craftable counts, profits) without rebuilding the list.
function RecipeList.RefreshRows()
	if not scrollBox then
		return
	end
	scrollBox:ForEachFrame(function(button)
		if button.row then
			Rows.InitRecipe(button, button.row, state)
		end
	end)
end
