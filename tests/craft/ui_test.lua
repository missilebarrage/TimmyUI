-- The UI inside Blizzard's Professions window: the list overlay, profits, sorting, clicks and
-- reagent clicks.

local Professions = Harness.Professions

-- A tailor who knows four recipes. Auction prices: Linen Cloth 50c, Bolt of Linen Cloth 200c;
-- Coarse Thread is vendor-sold (10c). Profits: Bolt +90c (sells for 190c on the AH after the
-- cut), Linen Cloak -180c, Brown Linen Pants -350c, Linen Belt unknown (its item hasn't loaded).
local LEARNED = {
	[2963] = { name = "Bolt of Linen Cloth", categoryID = 2576, product = 2996, reagents = { { 2589, 2 } } },
	[2387] = { name = "Linen Cloak", categoryID = 2580, product = 2570, reagents = { { 2996, 1 }, { 2320, 1 } } },
	[3914] = { name = "Brown Linen Pants", categoryID = 2587, product = 4343, reagents = { { 2996, 2 }, { 2320, 1 } } },
	[8776] = { name = "Linen Belt", categoryID = 2586, product = 7026, reagents = { { 2996, 1 }, { 2320, 1 } } },
}
local DIFFICULTY = { [2963] = 3, [2387] = 2, [3914] = 1, [8776] = 0 }
local CATEGORIES = {
	[2435] = { name = "Tailoring", uiOrder = 0 },
	[2576] = { name = "Reagents", uiOrder = 100, parent = 2435 },
	[2580] = { name = "Cloaks", uiOrder = 500, parent = 2435 },
	[2586] = { name = "Belts", uiOrder = 1100, parent = 2435 },
	[2587] = { name = "Leggings", uiOrder = 1200, parent = 2435 },
}

local function Tailor(options)
	options = options or {}
	local configure = options.configure
	options.configure = function(world, env)
		for spell, recipe in pairs(LEARNED) do
			local copy = {}
			for key, value in pairs(recipe) do
				copy[key] = value
			end
			copy.relativeDifficulty = DIFFICULTY[spell]
			world.recipes[spell] = copy
			world.knownSpells[spell] = true
			world.spellNames[spell] = recipe.name
		end
		world.categories = CATEGORIES
		world.items[2589] = { name = "Linen Cloth", classID = 7, sellPrice = 1 }
		world.items[2996] = { name = "Bolt of Linen Cloth", classID = 7, sellPrice = 40 }
		world.items[2320] = { name = "Coarse Thread", classID = 7, sellPrice = 2 }
		world.items[2570] = { name = "Linen Cloak", classID = 4, sellPrice = 30, bindType = 2 }
		world.items[4343] = { name = "Brown Linen Pants", classID = 4, sellPrice = 60, bindType = 2 }
		if configure then
			configure(world, env)
		end
	end
	local world, ns = Harness.Boot(options)
	world.auction[2589] = 50
	world.auction[2996] = 200
	return world, ns
end

local function OpenTailoring(options)
	local world, ns = Tailor(options)
	local frame = Professions.Open(world)
	return world, ns, frame
end

local function ListRows(world)
	local list = world.env.TimmyUICraftList
	local box
	for _, child in ipairs(list.children or {}) do
		if child.template == "WowScrollBoxList" then
			box = child
		end
	end
	return box.rows or {}, box
end

local function FindRow(world, spell)
	for _, frame in ipairs(ListRows(world)) do
		if frame.row and frame.row.spell == spell and not frame.row.favorite then
			return frame
		end
	end
end

local function Spells(model)
	local list = {}
	for _, row in ipairs(model.rows) do
		list[#list + 1] = row.spell
	end
	return list
end

describe("List overlay", function()
	it("replaces the native rows for a supported profession", function()
		local world, ns, frame = OpenTailoring()
		local list = frame.CraftingPage.RecipeList
		expect(ns.Integration.Current().profession).toBe(197)
		expect(world.env.TimmyUICraftList:IsShown()).toBe(true)
		expect(list.ScrollBox:GetAlpha()).toBe(0)
		expect(list.ScrollBar:GetAlpha()).toBe(0)
		expect(list.NoResultsText:GetAlpha()).toBe(0)
		expect(FindRow(world, 3914) ~= nil).toBe(true)
		expect(Harness.LeakedGlobals(world)).toEqual({})
	end)

	it("works for every profession", function()
		local world, ns = OpenTailoring({
			configure = function(world)
				world.profession = {
					base = { professionID = 171, skillLevel = 10, maxSkillLevel = 75, skillModifier = 0 },
					child = {
						professionID = 2937,
						parentProfessionID = 171,
						skillLevel = 10,
						maxSkillLevel = 75,
						skillModifier = 0,
					},
				}
			end,
		})
		expect(ns.Integration.Current().profession).toBe(171)
		expect(ns.Integration.Current().child).toBe(2937)
		expect(world.env.TimmyUICraftList:IsShown()).toBe(true)
	end)

	it("stays native for another player's recipes", function()
		local world, ns, frame = OpenTailoring({
			configure = function(world)
				world.linkedTradeSkill = true
			end,
		})
		expect(ns.Integration.Current()).toBeNil()
		expect(world.env.TimmyUICraftList:IsShown()).toBe(false)
		expect(frame.CraftingPage.RecipeList.ScrollBox:GetAlpha()).toBe(1)
	end)

	it("shows an enchantment's reagent cost as its loss", function()
		local world = OpenTailoring({
			configure = function(world)
				world.recipes[7418] = {
					name = "Enchant Bracer - Minor Health",
					categoryID = 2576,
					reagents = { { 10940, 1 } },
					relativeDifficulty = 1,
				}
				world.knownSpells[7418] = true
			end,
		})
		world.auction[10940] = 30
		Harness.Addons.ScanFinished(world)
		world:Advance(2.5)
		expect(Harness.Plain(FindRow(world, 7418).Value:GetText())).toBe("-30c")
	end)

	it("stays native with the gamepad UI and when the setting is off", function()
		local world, ns, frame = OpenTailoring({
			configure = function(world)
				world.gamepad = true
			end,
		})
		expect(ns.Integration.Current()).toBeNil()
		world.gamepad = false
		ns.Integration.Refresh()
		expect(ns.Integration.Current() ~= nil).toBe(true)
		ns.Database.Set("listOverlay", false)
		world:Advance(0.1)
		expect(world.env.TimmyUICraftList:IsShown()).toBe(false)
		expect(frame.CraftingPage.RecipeList.ScrollBox:GetAlpha()).toBe(1)
	end)

	it("keeps Blizzard's categories and order", function()
		local _, ns = OpenTailoring()
		local model = ns.RecipeList.Model()
		local names = {}
		for _, row in ipairs(model.rows) do
			names[#names + 1] = row.name
		end
		expect(names).toEqual({ "Reagents", "Cloaks", "Belts", "Leggings" })
		expect(model.rows[4].children[1].spell).toBe(3914)
		expect(model.learned).toBe(4)
	end)

	it("shows each recipe's profit, and ? while a price is unknown", function()
		local world = OpenTailoring()
		expect(Harness.Plain(FindRow(world, 2963).Value:GetText())).toBe("+90c")
		expect(Harness.Plain(FindRow(world, 3914).Value:GetText())).toBe("-3s 50c")
		expect(FindRow(world, 3914).Value:GetText()).toContain("UI-SilverIcon")
		expect(Harness.Plain(FindRow(world, 8776).Value:GetText())).toBe("?")
	end)

	it("hides profits on request", function()
		local world, ns = OpenTailoring()
		ns.Database.Set("showProfit", false)
		world:Advance(0.1)
		expect(FindRow(world, 2963).Value:GetText()).toBe("")
	end)

	it("colors recipes by the difficulty the game reports", function()
		local world = OpenTailoring()
		local belt = FindRow(world, 8776)
		expect(belt.Label.textColor[1]).toBe(world.env.DIFFICULT_DIFFICULTY_COLOR.r)
		expect(belt.Label.textColor[2]).toBe(world.env.DIFFICULT_DIFFICULTY_COLOR.g)
		-- Gray in Classic (no skill-up): plain white.
		local bolt = FindRow(world, 2963)
		expect(bolt.Label.textColor).toEqual({ 1, 1, 1 })
	end)

	it("shows Blizzard's skill-up icons instead, only where a skill-up is possible", function()
		local world, ns = OpenTailoring()
		ns.Database.Set("skillUpIcons", true)
		world:Advance(0.1)
		expect(FindRow(world, 8776).SkillIcon:IsShown()).toBe(true)
		expect(FindRow(world, 2963).SkillIcon:IsShown()).toBe(false)
		expect(FindRow(world, 8776).Label.textColor[1]).toBe(world.env.PROFESSION_RECIPE_COLOR.r)
	end)

	it("sorts by profit into one ranked list, unknown profits last", function()
		local world, ns = OpenTailoring()
		ns.Database.Set("sortMode", "profit")
		world:Advance(0.1)
		local model = ns.RecipeList.Model()
		expect(model.flat).toBe(true)
		expect(Spells(model)).toEqual({ 2963, 2387, 3914, 8776 })
	end)

	it("updates profits in place when prices change", function()
		local world, ns = OpenTailoring()
		local _, box = ListRows(world)
		local provider = box:GetDataProvider()
		world.auction[2589] = 80
		Harness.Addons.ScanFinished(world)
		world:Advance(2.5)
		expect(Harness.Plain(FindRow(world, 2963).Value:GetText())).toBe("+30c")
		-- Same rows (a rebuild would drop a click in progress)...
		expect(box:GetDataProvider()).toBe(provider)
		-- ...unless the order depends on the profits.
		ns.Database.Set("sortMode", "profit")
		world:Advance(0.1)
		provider = box:GetDataProvider()
		world.auction[2589] = 20
		Harness.Addons.ScanFinished(world)
		world:Advance(2.5)
		expect(box:GetDataProvider() ~= provider).toBe(true)
		expect(ns.RecipeList.Model().rows[1].spell).toBe(2963)
	end)

	it("explains the profit in the recipe's tooltip", function()
		local world = OpenTailoring()
		local row = FindRow(world, 3914)
		row:GetScript("OnEnter")(row)
		local tooltip = world.env.GameTooltip
		local text = Harness.Plain(tooltip.lines[#tooltip.lines][1])
		expect(text).toContain("Cost")
		expect(text).toContain("4s 10c")
		expect(text).toContain("Sells")
		expect(text).toContain("vendor")
	end)

	it("draws Blizzard's category headers smaller, to suit the rows", function()
		local world, ns = OpenTailoring()
		local header
		for _, frame in ipairs(ListRows(world)) do
			if frame.headerText == "Leggings" then
				header = frame
			end
		end
		expect(header.normalFont).toBe(world.env.TimmyUICraftFontHeader)
		expect(header.highlightFont).toBe(world.env.TimmyUICraftFontHeader)
		expect(header.CollapseButton:GetScale()).toBe(0.7)
		expect(ns.Style.CategoryHeight()).toBe(18)
		ns.Database.Set("rowHeight", 20)
		world:Advance(0.1)
		for _, frame in ipairs(ListRows(world)) do
			if frame.headerText == "Leggings" then
				header = frame
			end
		end
		expect(header.normalFont).toBe(world.env.TimmyUICraftFontHeaderNormal)
		expect(ns.Style.CategoryHeight()).toBe(22)
	end)

	it("remembers collapsed categories", function()
		local world, ns = OpenTailoring()
		local header
		for _, frame in ipairs(ListRows(world)) do
			if frame.headerText == "Leggings" then
				header = frame
			end
		end
		header:GetScript("OnClick")(header, "LeftButton")
		expect(world.env.TimmyUIDB.craft.ui.collapsed[2948][2587]).toBe(true)
		ns.Integration.Refresh()
		ns.Database.Set("rowHeight", 20)
		world:Advance(0.1)
		expect(FindRow(world, 3914)).toBeNil()
	end)

	it("follows the search box", function()
		local world, ns = OpenTailoring()
		Professions.Search(world, "linen b")
		expect(ns.RecipeList.Model().learned).toBe(1)
		expect(FindRow(world, 8776) ~= nil).toBe(true)
	end)
end)

describe("List clicks", function()
	it("selects a recipe the way Blizzard's own list does", function()
		local world, ns, frame = OpenTailoring()
		local row = FindRow(world, 3914)
		row:GetScript("OnClick")(row, "LeftButton")
		expect(frame.CraftingPage.SchematicForm:GetRecipeInfo().recipeID).toBe(3914)
		expect(world.pageSelects[#world.pageSelects]).toBe(3914)
		-- Not through C_TradeSkillUI.OpenRecipe, whose answer the game can defer.
		expect(world.openedRecipes).toEqual({})
		expect(ns.RecipeList.Selected()).toBe(3914)
		world:Advance(0.1)
		expect(FindRow(world, 3914).SelectedOverlay:IsShown()).toBe(true)
	end)

	it("selects at once even while the game updates the recipe list", function()
		local world, _, frame = OpenTailoring()
		world.dataSourceChanging = true
		local row = FindRow(world, 8776)
		row:GetScript("OnClick")(row, "LeftButton")
		expect(frame.CraftingPage.SchematicForm:GetRecipeInfo().recipeID).toBe(8776)
	end)

	it("keeps the highlight on the recipe Blizzard's panel shows", function()
		local world, ns, frame = OpenTailoring()
		local page = frame.CraftingPage
		-- Blizzard selects something itself (the tracker, a link): the list follows.
		page:SelectRecipe(world.env.C_TradeSkillUI.GetRecipeInfo(2387))
		expect(ns.RecipeList.Selected()).toBe(2387)
		-- A click that can't select (combat) doesn't move the highlight either.
		world.combat = true
		local row = FindRow(world, 3914)
		row:GetScript("OnClick")(row, "LeftButton")
		row:GetScript("OnClick")(row, "LeftButton")
		expect(page.SchematicForm:GetRecipeInfo().recipeID).toBe(2387)
		expect(ns.RecipeList.Selected()).toBe(2387)
		expect(ns.Integration.toldCombat).toBe(true)
	end)

	it("links with shift-click and tracks with ctrl-click", function()
		local world = OpenTailoring()
		world.modifiers.shift = true
		world.chatOpen = true
		local row = FindRow(world, 3914)
		row:GetScript("OnClick")(row, "LeftButton")
		expect(#world.linksInserted).toBe(1)
		expect(world.openedRecipes).toEqual({})
		world.modifiers.shift = false
		world.modifiers.ctrl = true
		row:GetScript("OnClick")(row, "LeftButton")
		expect(world.tracked[3914]).toBe(true)
	end)

	it("offers favorites on right-click", function()
		local world = OpenTailoring()
		local row = FindRow(world, 3914)
		row:GetScript("OnClick")(row, "RightButton")
		local menu = world.menus[#world.menus]
		menu.entries[1].callback()
		expect(world.recipes[3914].favorite).toBe(true)
	end)

	it("offers the sort order in the list's header", function()
		local world, ns = OpenTailoring()
		local list = world.env.TimmyUICraftList
		local header = list.children[1]
		local sortButton = header.children[1]
		expect(sortButton.Text:GetText()).toBe("Sort: Category")
		sortButton:GetScript("OnClick")(sortButton)
		local menu = world.menus[#world.menus]
		for _, entry in ipairs(menu.entries) do
			if entry.text == "Profit" then
				entry.setSelected()
			end
		end
		expect(ns.Database.Get("sortMode")).toBe("profit")
		expect(sortButton.Text:GetText()).toBe("Sort: Profit")
	end)
end)

describe("Reagent clicks", function()
	local function Click(button)
		button.mouseOver = true
		button:GetScript("OnMouseUp")(button, "LeftButton")
	end

	it("goes to the recipe that makes a reagent", function()
		local world, ns, frame = OpenTailoring()
		local form = frame.CraftingPage.SchematicForm
		world.env.C_TradeSkillUI.OpenRecipe(3914)
		Click(form.slots[1].Button) -- Bolt of Linen Cloth
		expect(form:GetRecipeInfo().recipeID).toBe(2963)
		expect(ns.RecipeList.Selected()).toBe(2963)
		local _, box = ListRows(world)
		expect(box.scrolledTo:GetData().row.spell).toBe(2963)
	end)

	it("does nothing for reagents the player can't craft", function()
		local world, _, frame = OpenTailoring()
		local form = frame.CraftingPage.SchematicForm
		world.env.C_TradeSkillUI.OpenRecipe(3914)
		local opened = #world.openedRecipes
		Click(form.slots[2].Button) -- Coarse Thread
		expect(#world.openedRecipes).toBe(opened)
		expect(form:GetRecipeInfo().recipeID).toBe(3914)
	end)

	it("keeps working after Blizzard re-initializes the slots, and leaves modified clicks alone", function()
		local world, _, frame = OpenTailoring()
		local form = frame.CraftingPage.SchematicForm
		world.env.C_TradeSkillUI.OpenRecipe(3914)
		world.env.C_TradeSkillUI.OpenRecipe(8776)
		local button = form.slots[1].Button
		world.modifiers.shift = true
		Click(button)
		expect(form:GetRecipeInfo().recipeID).toBe(8776)
		world.modifiers.shift = false
		Click(button)
		expect(form:GetRecipeInfo().recipeID).toBe(2963)
	end)

	it("only when the Professions part is active", function()
		local world, ns, frame = OpenTailoring()
		local form = frame.CraftingPage.SchematicForm
		world.env.C_TradeSkillUI.OpenRecipe(3914)
		ns.Database.Set("listOverlay", false)
		world:Advance(0.1)
		Click(form.slots[1].Button)
		expect(form:GetRecipeInfo().recipeID).toBe(3914)
	end)

	it("adds a hint to the tooltip of craftable reagents", function()
		local world, _, frame = OpenTailoring()
		world.env.C_TradeSkillUI.OpenRecipe(3914)
		local slots = frame.CraftingPage.SchematicForm.slots
		local tooltip = world.env.GameTooltip
		local function Hint(button)
			tooltip:SetOwner(button, "ANCHOR_RIGHT")
			for _, entry in ipairs(world.tooltipPostCalls) do
				entry.fn(tooltip, {})
			end
			local last = tooltip.lines[#tooltip.lines]
			return last and last[1] or nil
		end
		expect(Hint(slots[1].Button)).toBe("Click to go to its recipe.")
		expect(Hint(slots[2].Button)).toBeNil()
	end)
end)

describe("Reagent costs", function()
	local function Panel(world)
		return world.env.TimmyUICraftCosts
	end

	-- The panel's reagent lines, in order.
	local function Lines(world)
		local found = {}
		for _, child in ipairs(Panel(world).children or {}) do
			if rawget(child, "Check") and child:IsShown() then
				found[#found + 1] = child
			end
		end
		return found
	end

	-- A summary line's amount, as a player reads it ("Total", "Profit").
	local function Summary(world, label)
		for _, child in ipairs(Panel(world).children or {}) do
			if rawget(child, "Label") and child.Label:GetText() == label then
				return child:IsShown() and Harness.Plain(child.Value:GetText()) or nil
			end
		end
	end

	local function Untick(line)
		line.Check:SetChecked(false)
		line.Check:GetScript("OnClick")(line.Check, "LeftButton")
	end

	-- The panel's Search button (the one Button child that isn't a reagent line).
	local function SearchButton(world)
		for _, child in ipairs(Panel(world).children or {}) do
			if child.objectType == "Button" then
				return child
			end
		end
	end

	local function OpenAuctionHouse(world)
		world.env.AuctionHouseFrame = world.env.CreateFrame("Frame", "AuctionHouseFrame", world.env.UIParent)
		world.auctionHouseOpen = true
		world:Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", world.env.Enum.PlayerInteractionType.Auctioneer)
		world:Advance(0.1)
	end

	local function CloseAuctionHouse(world)
		world.env.AuctionHouseFrame:Hide()
		world.auctionHouseOpen = false
		world:Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", world.env.Enum.PlayerInteractionType.Auctioneer)
		world:Advance(0.1)
	end

	it("lists each reagent with its price, the total and the profit", function()
		local world = OpenTailoring()
		world.env.C_TradeSkillUI.OpenRecipe(3914) -- Brown Linen Pants
		expect(Panel(world):IsShown()).toBe(true)
		local lines = Lines(world)
		expect(#lines).toBe(2)
		expect(lines[1].Name:GetText()).toBe("2 x Bolt of Linen Cloth")
		expect(Harness.Plain(lines[1].Price:GetText())).toBe("4s")
		expect(lines[1].Check:GetChecked()).toBe(true)
		expect(lines[2].Name:GetText()).toBe("1 x Coarse Thread")
		expect(Harness.Plain(lines[2].Price:GetText())).toBe("10c")
		expect(Summary(world, "Total")).toBe("4s 10c")
		expect(Summary(world, "Profit")).toBe("-3s 50c")
	end)

	it("leaves an unticked reagent out of every recipe, the list included, and remembers it", function()
		local world, ns = OpenTailoring()
		world.env.C_TradeSkillUI.OpenRecipe(3914)
		Untick(Lines(world)[1]) -- "I have the bolts already"
		world:Advance(0.1)
		expect(ns.Economics.IsExcluded(2996)).toBe(true)
		expect(Summary(world, "Total")).toBe("10c")
		expect(Summary(world, "Profit")).toBe("+50c")
		expect(Harness.Plain(FindRow(world, 3914).Value:GetText())).toBe("+50c")
		expect(Harness.Plain(FindRow(world, 2387).Value:GetText())).toBe("+20c") -- Linen Cloak uses bolts too
		local row = FindRow(world, 3914)
		row:GetScript("OnEnter")(row)
		local tooltip = world.env.GameTooltip
		expect(tooltip.lines[#tooltip.lines][1]).toContain("Bolt of Linen Cloth")
		-- After a reload the bolts are still left out.
		local reloaded = Harness.Restart(world)
		expect(reloaded.env.TimmyUIDB.craft.excluded[2996]).toBe(true)
		Professions.Open(reloaded)
		reloaded.env.C_TradeSkillUI.OpenRecipe(3914)
		expect(Lines(reloaded)[1].Check:GetChecked()).toBe(false)
	end)

	it("shows ? until a reagent without a price is unticked", function()
		local world = OpenTailoring()
		world.auction[2996] = nil
		Harness.Addons.ScanFinished(world)
		world:Advance(2.5)
		world.env.C_TradeSkillUI.OpenRecipe(3914)
		expect(Summary(world, "Total")).toBe("?")
		expect(Summary(world, "Profit")).toBe("?")
		Untick(Lines(world)[1])
		expect(Summary(world, "Total")).toBe("10c")
		expect(Summary(world, "Profit")).toBe("+50c")
	end)

	it("shows only the total for enchantments", function()
		local world = OpenTailoring({
			configure = function(world)
				world.recipes[7418] =
					{ name = "Enchant Bracer - Minor Health", categoryID = 2576, reagents = { { 10940, 1 } } }
				world.knownSpells[7418] = true
				world.items[10940] = { name = "Strange Dust", classID = 7 }
			end,
		})
		world.auction[10940] = 30
		Harness.Addons.ScanFinished(world)
		world:Advance(2.5)
		world.env.C_TradeSkillUI.OpenRecipe(7418)
		expect(Summary(world, "Total")).toBe("30c")
		expect(Summary(world, "Profit")).toBeNil()
	end)

	it("replaces Auctionator's crafting line and keeps room for its Search button", function()
		local world, ns = OpenTailoring({
			configure = function(world, env)
				local frame = env.CreateFrame("Frame", "AuctionatorCraftingInfoProfessionsFrame", env.UIParent)
				frame.Total = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
				frame.SearchButton = env.CreateFrame("Button", nil, frame)
				frame.SearchButton.shown = false
				function frame:UpdateTotal()
					self.Total:SetText("To Craft: 1g")
					self:SetHeight(16)
				end
				function frame:UpdateSearchButton()
					self.SearchButton:SetShown(world.auctionHouseOpen == true)
				end
			end,
		})
		local auctionator = world.env.AuctionatorCraftingInfoProfessionsFrame
		local panel = Panel(world)
		local frame = world.env.ProfessionsFrame
		world.env.C_TradeSkillUI.OpenRecipe(3914)
		auctionator:UpdateTotal()
		expect(auctionator.Total:GetText()).toBe("")
		expect(auctionator:GetHeight()).toBe(1)
		local top = panel.points[#panel.points]
		expect(top[1]).toBe("TOPLEFT")
		expect(top[2]).toBe(frame.CraftingPage.SchematicForm.Reagents)
		expect(top[5]).toBe(-8)
		-- At the auction house: the panel's own Search button shows (room above the lines) and
		-- Auctionator's stays hidden.
		OpenAuctionHouse(world)
		auctionator:UpdateSearchButton()
		expect(auctionator.SearchButton:IsShown()).toBe(false)
		expect(auctionator:GetHeight()).toBe(1)
		expect(SearchButton(world):IsShown()).toBe(true)
		top = panel.points[#panel.points]
		expect(top[5]).toBe(-30)
		-- Turned off: Auctionator's line is back.
		ns.Database.Set("showCosts", false)
		expect(panel:IsShown()).toBe(false)
		expect(auctionator.Total:GetText()).toBe("To Craft: 1g")
	end)

	it("searches the crafted item and the ticked reagents at the auction house", function()
		local world = OpenTailoring()
		world.env.C_TradeSkillUI.OpenRecipe(3914) -- Brown Linen Pants
		local button = SearchButton(world)
		expect(button:IsShown()).toBe(false)
		OpenAuctionHouse(world)
		expect(button:IsShown()).toBe(true)
		Untick(Lines(world)[2]) -- has the thread
		button:GetScript("OnClick")(button, "LeftButton")
		expect(world.ahSearches).toEqual({
			{
				{ searchString = "Brown Linen Pants", isExact = true, quantity = 0 },
				{ searchString = "Bolt of Linen Cloth", isExact = true, quantity = 2 },
			},
		})
		CloseAuctionHouse(world)
		expect(button:IsShown()).toBe(false)
	end)

	it("has no Search button without Auctionator", function()
		local world = OpenTailoring({ auctionator = false })
		OpenAuctionHouse(world)
		world.env.C_TradeSkillUI.OpenRecipe(3914)
		expect(Panel(world):IsShown()).toBe(true)
		expect(SearchButton(world):IsShown()).toBe(false)
	end)

	it("blanks Auctionator's line on the very first recipe after opening the window", function()
		local world, ns = Tailor()
		ns.Database.Set("showCosts", true)
		world.auctionatorConfig.crafting_info_show = true -- turned back on by hand
		local window = Professions.Load(world)
		local frame =
			world.env.CreateFrame("Frame", "AuctionatorCraftingInfoProfessionsFrame", window.CraftingPage.SchematicForm)
		frame.Total = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		function frame:UpdateTotal()
			self.Total:SetText("To Craft: 1g")
			self:SetHeight(16)
		end
		-- Like Auctionator: its line is drawn after every recipe the form shows.
		world.env.hooksecurefunc(window.CraftingPage.SchematicForm, "Init", function()
			frame:UpdateTotal()
		end)
		Professions.Open(world)
		expect(Panel(world):IsShown()).toBe(true)
		expect(frame.Total:GetText()).toBe("")
	end)

	it("stays out of the way where the Professions part isn't active", function()
		local world = OpenTailoring({
			configure = function(world)
				world.linkedTradeSkill = true
			end,
		})
		world.env.C_TradeSkillUI.OpenRecipe(3914)
		expect(Panel(world):IsShown()).toBe(false)
	end)
end)

describe("TimmyUI's font", function()
	-- A stand-in for TimmyUI's core: its font (General > Font) and its setting changes.
	local function Core(path)
		local core = { listeners = {}, path = path }
		core.Fonts = {
			Set = function(font, size, flags)
				font:SetFont(core.path, size, flags or "")
				return core.path
			end,
		}
		core.On = function(name, fn)
			core.listeners[#core.listeners + 1] = { name, fn }
		end
		function core.Change(newPath)
			core.path = newPath
			for _, listener in ipairs(core.listeners) do
				if listener[1] == "SETTING_CHANGED" then
					listener[2]("font", newPath)
				end
			end
		end
		return core
	end

	it("gives the list's fonts TimmyUI's font at the game's sizes, and follows it", function()
		local core = Core("Fonts\\MORPHEUS.TTF")
		local _, ns = Harness.Boot({ parent = core })
		local row, header, small = ns.Style.RowFont(), ns.Style.HeaderFont(), ns.Style.SmallFont()
		expect((row:GetFont())).toBe("Fonts\\MORPHEUS.TTF")
		expect(select(2, row:GetFont())).toBe(11) -- compact rows: one point under the game's 12
		expect((header:GetFont())).toBe("Fonts\\MORPHEUS.TTF")
		expect(select(2, header:GetFont())).toBe(12)
		expect((small:GetFont())).toBe("Fonts\\MORPHEUS.TTF")
		core.Change("Fonts\\SKURRI.TTF")
		expect((row:GetFont())).toBe("Fonts\\SKURRI.TTF")
		expect(select(2, row:GetFont())).toBe(11)
		expect((small:GetFont())).toBe("Fonts\\SKURRI.TTF")
	end)
end)
