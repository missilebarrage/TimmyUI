local _, timmyUI = ...
local ns = timmyUI.Craft

--- The selected recipe's reagents and what they cost, under the reagents in Blizzard's recipe
--- panel, in place of Auctionator's crafting line:
---   [x] 8 x Bolt of Silk Cloth      1g 20s
---   [ ] 3 x Small Lustrous Pearl    2g 10s   unticked: the player has it, it costs nothing
---   Total                           1g 20s
---   Profit                            +76s
--- A tick belongs to the item, not the recipe: unticking Linen Cloth leaves it out of every
--- recipe's cost, the list's profits included (Economics.SetExcluded). While the panel is on,
--- Auctionator's own crafting costs ("Show crafting costs in the crafting view") are turned off;
--- turning the panel off puts that option back as it was. If the player turns it on anyway, its
--- line is blanked under the panel. At the auction house the panel has its own Search button, as
--- Auctionator's line had: it searches the crafted item and the ticked reagents with Auctionator.
---@class CraftCosts
local Costs = ns.Costs
local Database = ns.Database
local Economics = ns.Economics
local Format = ns.Format
local Recipes = ns.Recipes
local Style = ns.Style
local Events = ns.Events
local L = ns.L

local LINE_HEIGHT = 15
local SUMMARY_GAP = 5
local WIDTH = 300
local SEARCH_BUTTON_ROOM = 30 -- above the lines while the Search button shows
local GAP = 8

local frame ---@type table?
local form ---@type table?
local lines = {}
local separator, totalLine, profitLine, searchButton
local current = {} -- recipe, evaluation
local auctionatorHooked = false
local blanked = false -- Auctionator's line is blanked by the panel

local function Money(amount)
	return amount and Format.Money(amount, { compact = true }) or Format.Unknown()
end

local function ItemName(itemID)
	local item = C_Item
	local name = item and item.GetItemNameByID and ns.Str(item.GetItemNameByID(itemID))
	if not name then
		ns.Compat.RequestItem(itemID)
	end
	return name or ("#" .. itemID)
end

-- The price's origin, for tooltips: "Auction house, 3 days old", "Vendor".
local function SourceText(price)
	if not price then
		return L.PRICE_UNKNOWN
	elseif price.source == "vendor" then
		return L.PRICE_VENDOR
	end
	local age = price.age and math.floor(price.age)
	if age and age > 0 then
		return L.PRICE_AUCTION_AGE:format(age)
	end
	return L.PRICE_AUCTION
end

local function ShowLineTooltip(owner)
	local line = owner.line or owner
	if not line.part then
		return
	end
	local part = line.part
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetItemByID(part.item)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(SourceText(part.price), 1, 1, 1)
	if part.excluded then
		GameTooltip:AddLine(L.UNTICKED, 0.6, 0.6, 0.6, true)
	else
		GameTooltip:AddLine(L.UNTICK_HINT, 0.6, 0.8, 1, true)
	end
	GameTooltip:Show()
end

local function ShowProfitTooltip(owner)
	local evaluation = current.evaluation
	if not (evaluation and current.recipe) then
		return
	end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	local product = ItemName(current.recipe.product)
	if evaluation.value then
		local source = evaluation.valueSource == "auction" and L.PRICE_AUCTION or L.PRICE_VENDOR
		GameTooltip:AddLine(L.SELLS_FOR:format(product, Money(evaluation.value), source), 1, 1, 1, true)
	else
		GameTooltip:AddLine(L.SELLS_UNKNOWN:format(product), 1, 1, 1, true)
	end
	GameTooltip:Show()
end

local function HideTooltip()
	GameTooltip:Hide()
end

local function CreateLine(index)
	local line = CreateFrame("Frame", nil, frame)
	line:SetHeight(LINE_HEIGHT)
	line:SetPoint("TOPLEFT", 0, -(index - 1) * LINE_HEIGHT)
	line:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
	line:EnableMouse(true)
	-- The art-only checkbox template: UICheckButtonTemplate's label would take a global name.
	local check = CreateFrame("CheckButton", nil, line, "UICheckButtonArtTemplate")
	check:SetSize(LINE_HEIGHT + 3, LINE_HEIGHT + 3)
	check:SetPoint("LEFT", -3, 0)
	check.line = line
	check:SetScript("OnClick", function(button)
		if line.part then
			-- Ticked = count its price; unticked = the player has it.
			Economics.SetExcluded(line.part.item, not button:GetChecked())
		end
	end)
	check:SetScript("OnEnter", ShowLineTooltip)
	check:SetScript("OnLeave", HideTooltip)
	-- A FontString takes text only once it has a font (the game raises an error otherwise).
	local name = line:CreateFontString(nil, "OVERLAY")
	name:SetFontObject(Style.RowFont())
	name:SetPoint("LEFT", check, "RIGHT", 1, 0)
	name:SetPoint("RIGHT", line, "RIGHT", -72, 0)
	name:SetJustifyH("LEFT")
	name:SetWordWrap(false)
	local price = line:CreateFontString(nil, "OVERLAY")
	price:SetFontObject(Style.RowFont())
	price:SetPoint("RIGHT", 0, 0)
	price:SetJustifyH("RIGHT")
	line.Check, line.Name, line.Price = check, name, price
	line:SetScript("OnEnter", ShowLineTooltip)
	line:SetScript("OnLeave", HideTooltip)
	lines[index] = line
	return line
end

local function CreateSummaryLine(label, onEnter)
	local line = CreateFrame("Frame", nil, frame)
	line:SetHeight(LINE_HEIGHT)
	line:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
	line:EnableMouse(onEnter ~= nil)
	if onEnter then
		line:SetScript("OnEnter", onEnter)
		line:SetScript("OnLeave", HideTooltip)
	end
	line.Label = line:CreateFontString(nil, "OVERLAY")
	line.Label:SetFontObject(Style.RowFont())
	line.Label:SetPoint("LEFT", 0, 0)
	line.Label:SetText(label)
	line.Value = line:CreateFontString(nil, "OVERLAY")
	line.Value:SetFontObject(Style.RowFont())
	line.Value:SetPoint("RIGHT", 0, 0)
	line.Value:SetJustifyH("RIGHT")
	return line
end

local function AuctionHouseOpen()
	return AuctionHouseFrame ~= nil and AuctionHouseFrame:IsShown()
end

local function SearchAPI()
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	return type(api) == "table" and type(api.MultiSearchAdvanced) == "function" and api or nil
end

--- What the Search button looks for: the crafted item (to compare its price) and the ticked
--- reagents, with the counts one craft needs; items that can't be on the auction house are
--- left out, as Auctionator's own button does.
---@return table[] Auctionator's advanced search terms
function Costs.SearchTerms()
	local terms = {}
	local function Add(itemID, quantity)
		local item = C_Item
		local name = item and item.GetItemNameByID and ns.Str(item.GetItemNameByID(itemID))
		local _, bind = ns.Compat.ItemSale(itemID)
		if name and bind ~= 1 and bind ~= 4 then -- bind on pickup, quest item
			terms[#terms + 1] = { searchString = name, isExact = true, quantity = quantity }
		end
	end
	local recipe, evaluation = current.recipe, current.evaluation
	if not (recipe and evaluation) then
		return terms
	end
	if recipe.product > 0 then
		Add(recipe.product, 0)
	end
	for _, part in ipairs(evaluation.parts) do
		if not part.excluded then
			Add(part.item, part.count)
		end
	end
	return terms
end

local function Search()
	local api = SearchAPI()
	local terms = Costs.SearchTerms()
	if not (api and AuctionHouseOpen()) or #terms == 0 then
		return
	end
	local ok, problem = pcall(api.MultiSearchAdvanced, ns.ADDON_TITLE, terms)
	if not ok then
		ns.Print(L.SEARCH_FAILED:format(tostring(problem)))
	end
end

--- Creates the panel inside Blizzard's recipe form (once).
---@param schematicForm table
function Costs.Create(schematicForm)
	if frame then
		return frame
	end
	form = schematicForm
	frame = CreateFrame("Frame", "TimmyUICraftCosts", schematicForm)
	frame:SetWidth(WIDTH)
	separator = frame:CreateTexture(nil, "ARTWORK")
	separator:SetHeight(1)
	separator:SetColorTexture(1, 1, 1, 0.15)
	totalLine = CreateSummaryLine(L.TOTAL)
	profitLine = CreateSummaryLine(L.PROFIT, ShowProfitTooltip)
	-- At the auction house: above the lines, on the right, where Auctionator kept its own.
	searchButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	searchButton:SetSize(80, 22)
	searchButton:SetText(L.SEARCH)
	searchButton:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 0, 4)
	searchButton:SetScript("OnClick", Search)
	searchButton:SetScript("OnEnter", function(button)
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
		GameTooltip:AddLine(L.SEARCH_TOOLTIP, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	searchButton:SetScript("OnLeave", HideTooltip)
	searchButton:Hide()
	frame:Hide()
	Events.On("CF_PRICES_CHANGED", function()
		if frame:IsShown() then
			Costs.Update()
		end
	end)
	Events.On("CF_SETTINGS_CHANGED", function(key)
		if key == "showCosts" or key == "rowHeight" then
			Costs.Update()
		end
	end)
	Events.On("ITEM_DATA_LOAD_RESULT", function()
		if frame:IsShown() then
			Events.Debounce("costsItemNames", 0.2, Costs.Update)
		end
	end)
	-- The auction house opening or closing shows or hides the Search button (next frame: its
	-- window shows in response to the same event).
	local function InteractionChanged(paneType)
		local types = Enum and Enum.PlayerInteractionType
		if types and paneType == types.Auctioneer and frame:IsShown() then
			Events.Debounce("costsAuctionHouse", 0, Costs.Update)
		end
	end
	Events.On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", InteractionChanged)
	Events.On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", InteractionChanged)
	return frame
end

-- The lowest reagent container in the form (Auctionator puts its line under the same one): the
-- reagents, or under them the slot for the item an enchantment goes on. All are left-aligned.
local function LowestReagentFrame()
	local lowest = form.Reagents
	local candidates = { rawget(form, "OptionalReagents") }
	for _, extra in ipairs(rawget(form, "extraSlotFrames") or {}) do
		candidates[#candidates + 1] = extra
	end
	for _, candidate in ipairs(candidates) do
		if candidate and candidate:IsShown() and (candidate:GetBottom() or 0) < (lowest:GetBottom() or 0) then
			lowest = candidate
		end
	end
	return lowest
end

local function Anchor()
	frame:ClearAllPoints()
	local gap = searchButton:IsShown() and SEARCH_BUTTON_ROOM or GAP
	frame:SetPoint("TOPLEFT", LowestReagentFrame(), "BOTTOMLEFT", 0, -gap)
end

--- Whether the panel replaces Auctionator's line right now.
---@return boolean
function Costs.Active()
	return Database.Get("showCosts") and ns.Integration.Current() ~= nil
end

-- Auctionator's line, blanked, and its Search button hidden: the panel has its own.
local function ShrinkAuctionator(auctionator)
	if not Costs.Active() then
		return
	end
	auctionator.Total:SetText("")
	local search = rawget(auctionator, "SearchButton")
	if search then
		search:Hide()
	end
	auctionator:SetHeight(1)
	blanked = true
	if frame and frame:IsShown() then
		Anchor()
	end
end

local function HookAuctionator()
	local auctionator = AuctionatorCraftingInfoProfessionsFrame
	if
		auctionatorHooked or not (auctionator and rawget(auctionator, "UpdateTotal") and rawget(auctionator, "Total"))
	then
		return
	end
	auctionatorHooked = true
	hooksecurefunc(auctionator, "UpdateTotal", ShrinkAuctionator)
	if rawget(auctionator, "UpdateSearchButton") then -- Auctionator's mixin method
		hooksecurefunc(auctionator, "UpdateSearchButton", ShrinkAuctionator)
	end
	ShrinkAuctionator(auctionator)
end

-- Gives Auctionator its line back once the panel no longer replaces it.
local function RestoreAuctionator()
	if not blanked or Costs.Active() then
		return
	end
	blanked = false
	local auctionator = AuctionatorCraftingInfoProfessionsFrame
	if rawget(auctionator, "ShowIfRelevant") then
		auctionator:ShowIfRelevant() -- its option may have just come back on
	end
	if auctionator:IsShown() then
		auctionator:UpdateTotal()
	end
end

-- Auctionator's "Show crafting costs in the crafting view" option, when its config can be read.
local function AuctionatorOption()
	local config = Auctionator and Auctionator.Config
	local options = type(config) == "table" and config.Options
	if not (options and options.CRAFTING_INFO_SHOW and config.Get and config.Set) then
		return nil
	end
	return config, options.CRAFTING_INFO_SHOW
end

--- Turns Auctionator's own crafting costs off while the panel is on, and back on (only if it was
--- on before) when the panel is turned off.
function Costs.SyncAuctionatorOption()
	local config, option = AuctionatorOption()
	if not config then
		return
	end
	local ok, shown = pcall(config.Get, option)
	if not ok then
		return
	end
	local ui = Database.Section("ui")
	if Database.Get("showCosts") then
		if shown then
			ui.auctionatorCraftingWasOn = true
			pcall(config.Set, option, false)
		end
	elseif ui.auctionatorCraftingWasOn then
		ui.auctionatorCraftingWasOn = nil
		pcall(config.Set, option, true)
	end
end

--- Connects to Auctionator's option. Called at PLAYER_LOGIN (Auctionator loads its settings
--- before that, at its ADDON_LOADED).
function Costs.Init()
	Costs.SyncAuctionatorOption()
	Events.On("CF_SETTINGS_CHANGED", function(key)
		if key == "showCosts" then
			Costs.SyncAuctionatorOption()
		end
	end)
end

local function Hide()
	current = {}
	frame:Hide()
	RestoreAuctionator()
end

--- Shows the costs of the recipe Blizzard's form shows (or hides the panel).
function Costs.Update()
	if not frame then
		return
	end
	HookAuctionator()
	local info = form:GetRecipeInfo()
	local spell = type(info) == "table" and ns.Num(info.recipeID)
	local recipe = spell and Recipes.Get(spell)
	if not (Costs.Active() and recipe and #recipe.reagents > 0 and form.Reagents:IsShown()) then
		Hide()
		return
	end
	local evaluation = Economics.Evaluate(recipe)
	current = { recipe = recipe, evaluation = evaluation }
	local font = Style.RowFont()
	for index, part in ipairs(evaluation.parts) do
		local line = lines[index] or CreateLine(index)
		line.part = part
		line.Check:SetChecked(not part.excluded)
		line.Name:SetFontObject(font)
		line.Price:SetFontObject(font)
		line.Name:SetText(part.count .. " x " .. ItemName(part.item))
		line.Price:SetText(part.price and Money(part.price.unit * part.count) or Format.Unknown())
		local r, g, b = 1, 1, 1
		if part.excluded then
			r, g, b = 0.5, 0.5, 0.5
		end
		line.Name:SetTextColor(r, g, b)
		line.Price:SetTextColor(r, g, b)
		line:Show()
	end
	for index = #evaluation.parts + 1, #lines do
		lines[index].part = nil
		lines[index]:Hide()
	end
	local y = -#evaluation.parts * LINE_HEIGHT - SUMMARY_GAP
	separator:ClearAllPoints()
	separator:SetPoint("TOPLEFT", 0, y + 2)
	separator:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
	totalLine:SetPoint("TOPLEFT", 0, y)
	totalLine.Label:SetFontObject(font)
	totalLine.Value:SetFontObject(font)
	totalLine.Label:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
	totalLine.Value:SetText(Money(evaluation.cost))
	local height = -y + LINE_HEIGHT
	-- Enchantments make no item: their profit would only repeat the total.
	profitLine:SetShown(not evaluation.enchant)
	if not evaluation.enchant then
		profitLine:SetPoint("TOPLEFT", 0, y - LINE_HEIGHT)
		profitLine.Label:SetFontObject(font)
		profitLine.Value:SetFontObject(font)
		profitLine.Label:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
		local profit = evaluation.profit
		profitLine.Value:SetText(profit and Format.Profit(profit, true) or Format.Unknown())
		height = height + LINE_HEIGHT
	end
	frame:SetHeight(height)
	searchButton:SetShown(SearchAPI() ~= nil and AuctionHouseOpen())
	Anchor()
	frame:Show()
	-- Auctionator may have drawn its line before this part became active (the first recipe
	-- after opening the window): blank it now rather than at its next update.
	if auctionatorHooked then
		ShrinkAuctionator(AuctionatorCraftingInfoProfessionsFrame)
	end
end

---@return table?
function Costs.Frame()
	return frame
end
