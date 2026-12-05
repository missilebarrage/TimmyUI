-- Performance: building the list for a big profession must stay well under a frame's budget.

local Professions = Harness.Professions

-- A profession with 600 learned recipes, each making an item.
local function BigProfession(world)
	for index = 1, 600 do
		local spell = 500000 + index
		local product = 600000 + index
		world.recipes[spell] = {
			name = "Recipe " .. index,
			categoryID = 2576 + (index % 20),
			product = product,
			reagents = { { 2320, 1 }, { 2996, 2 } },
			relativeDifficulty = index % 4,
		}
		world.knownSpells[spell] = true
		world.items[product] = { name = "Item " .. index, sellPrice = 100, bindType = 2 }
	end
	for index = 0, 19 do
		world.categories[2576 + index] = { name = "Category " .. index, uiOrder = index }
	end
end

describe("Performance", function()
	it("builds a 600-recipe list quickly and reuses it when nothing changed", function()
		local world, ns = Harness.Boot({ configure = BigProfession })
		world.auction[2996] = 200
		local start = os.clock()
		Professions.Open(world)
		local first = os.clock() - start
		io.write(string.format("    (600-recipe list built in %.1f ms)\n", first * 1000))
		local model = ns.RecipeList.Model()
		expect(model.learned).toBe(600)
		-- Lua 5.1 outside the game is slower than the client; keep a wide margin.
		expect(first < 0.5).toBe(true)
		-- A rebuild with nothing changed only refreshes the visible rows.
		start = os.clock()
		ns.Integration.Refresh()
		local again = os.clock() - start
		expect(again < first).toBe(true)
		expect(ns.RecipeList.Model()).toBe(model)
		-- Sorting everything by profit stays cheap too.
		start = os.clock()
		ns.Database.Set("sortMode", "profit")
		world:Advance(0.1)
		expect(#ns.RecipeList.Model().rows).toBe(600)
		expect(os.clock() - start < 0.5).toBe(true)
	end)
end)
