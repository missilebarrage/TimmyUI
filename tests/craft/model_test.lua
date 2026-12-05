-- Models: prices, recipes as the game describes them, and economics.

local Addons = dofile(HARNESS_DIR .. "/addons.lua")

-- Items used below: 2320 Coarse Thread and 2321 Fine Thread (vendor-sold, 10c and 100c in
-- Data/Vendors.lua), 2589 Linen Cloth (no vendor), 2996 Bolt of Linen Cloth (crafted),
-- 4343 Brown Linen Pants (sells for 60c, bind on equip), 253885 Novice Arcanist's Sash
-- (bind on pickup, sells for 174c).
local function Boot(options)
	options = options or {}
	local configure = options.configure
	options.configure = function(world, env)
		world.items[2589] = { name = "Linen Cloth", sellPrice = 1 }
		world.items[2996] = { name = "Bolt of Linen Cloth", sellPrice = 40 }
		world.items[2320] = { name = "Coarse Thread", sellPrice = 2 }
		world.items[4343] = { name = "Brown Linen Pants", sellPrice = 60, bindType = 2 }
		world.items[253885] = { name = "Novice Arcanist's Sash", sellPrice = 174, bindType = 1 }
		world.recipes[3914] = {
			name = "Brown Linen Pants",
			product = 4343,
			reagents = { { 2996, 2 }, { 2320, 1 } },
		}
		world.recipes[2963] = { name = "Bolt of Linen Cloth", product = 2996, reagents = { { 2589, 2 } } }
		world.recipes[7418] = { name = "Enchant Bracer - Minor Health", product = nil, reagents = { { 10940, 1 } } }
		if configure then
			configure(world, env)
		end
	end
	return Harness.Boot(options)
end

describe("Pricing", function()
	it("uses the vendor price when no auction price exists (fresh launch)", function()
		local _, ns = Boot()
		local price = ns.Pricing.Buy(2320)
		expect(price.unit).toBe(10)
		expect(price.source).toBe("vendor")
	end)

	it("takes the cheaper of vendor and auction", function()
		local world, ns = Boot()
		world.auction[2320] = 6
		expect(ns.Pricing.Buy(2320).source).toBe("auction")
		expect(ns.Pricing.Buy(2320).unit).toBe(6)
		world.auction[2321] = 250
		expect(ns.Pricing.Buy(2321).source).toBe("vendor")
		expect(ns.Pricing.Buy(2321).unit).toBe(100)
	end)

	it("knows nothing about items without vendors or auctions", function()
		local world, ns = Boot()
		expect(ns.Pricing.Buy(2589)).toBeNil()
		world.auction[2589] = 37.6
		ns.Pricing.Invalidate()
		expect(ns.Pricing.Buy(2589).unit).toBe(37)
	end)

	it("ignores vendor prices of the other faction", function()
		local world, ns = Boot()
		ns.VENDOR_FACTIONS[2320] = "A"
		world.player.faction = "Horde"
		expect(ns.Pricing.VendorPrice(2320)).toBeNil()
		expect(ns.Pricing.Buy(2320)).toBeNil()
		world.player.faction = "Alliance"
		ns.Pricing.Invalidate()
		expect(ns.Pricing.Buy(2320).unit).toBe(10)
		ns.VENDOR_FACTIONS[2320] = nil
	end)

	it("uses Auctionator's merchant prices and its proof that a vendor sells an item", function()
		local world, ns = Boot()
		world.vendorCache[2320] = 9
		expect(ns.Pricing.Buy(2320).unit).toBe(9)
		world.vendorCache[2589] = 50
		expect(ns.Pricing.Buy(2589).unit).toBe(50)
		expect(ns.Pricing.Buy(2589).source).toBe("vendor")
	end)

	it("sells for the better of vendor and auction after the cut", function()
		local world, ns = Boot()
		expect(ns.Pricing.Sell(4343).unit).toBe(60)
		expect(ns.Pricing.Sell(4343).source).toBe("vendor")
		world.auction[4343] = 1000
		ns.Pricing.Invalidate()
		expect(ns.Pricing.Sell(4343).unit).toBe(950)
		expect(ns.Pricing.Sell(4343).source).toBe("auction")
		world.auction[4343] = 62
		ns.Pricing.Invalidate()
		expect(ns.Pricing.Sell(4343).source).toBe("vendor")
	end)

	it("only sells soulbound items to vendors", function()
		local world, ns = Boot()
		world.auction[253885] = 50000
		local price = ns.Pricing.Sell(253885)
		expect(price.source).toBe("vendor")
		expect(price.unit).toBe(174)
	end)

	it("waits for item data the client hasn't loaded, and asks for it once", function()
		local world, ns = Boot()
		world.items[777001] = { name = "New Thing", sellPrice = 300, bindType = 2, loading = true }
		expect(ns.Pricing.Sell(777001)).toBeNil()
		expect(ns.Pricing.Sell(777001)).toBeNil()
		local asked = 0
		for _, item in ipairs(world.itemRequests) do
			asked = asked + (item == 777001 and 1 or 0)
		end
		expect(asked).toBe(1)
		world:Advance(1)
		expect(ns.Pricing.Sell(777001).unit).toBe(300)
	end)

	it("marks and optionally ignores stale auction prices", function()
		local world, ns = Boot()
		world.auction[2589] = 40
		world.auctionAge[2589] = 9
		local price = ns.Pricing.Buy(2589)
		expect(price.stale).toBe(true)
		expect(price.age).toBe(9)
		ns.Database.Set("ignoreStale", true)
		expect(ns.Pricing.Buy(2589)).toBeNil()
		ns.Database.Set("staleDays", 10)
		expect(ns.Pricing.Buy(2589).stale).toBe(false)
	end)

	it("refreshes after an Auctionator scan", function()
		local world, ns = Boot()
		expect(ns.Pricing.Buy(2589)).toBeNil()
		world.auction[2589] = 45
		Addons.ScanFinished(world)
		expect(ns.Pricing.Buy(2589)).toBeNil()
		world:Advance(2.5)
		expect(ns.Pricing.Buy(2589).unit).toBe(45)
	end)

	it("works without Auctionator", function()
		local _, ns = Boot({ auctionator = false })
		expect(ns.Pricing.HasAuctionData()).toBe(false)
		expect(ns.Pricing.Buy(2320).unit).toBe(10)
		expect(ns.Pricing.Buy(2589)).toBeNil()
		expect(ns.Pricing.Sell(4343).unit).toBe(60)
	end)
end)

describe("Recipes", function()
	it("reads reagents, product and yield from the game's schematic, once", function()
		local world, ns = Boot()
		world.recipes[3914].quantity = 2
		local recipe = ns.Recipes.Get(3914)
		expect(recipe.product).toBe(4343)
		expect(recipe.qmin).toBe(2)
		expect(recipe.qmax).toBe(2)
		expect(recipe.reagents).toEqual({ { item = 2996, count = 2 }, { item = 2320, count = 1 } })
		world.recipes[3914].reagents = {}
		expect(ns.Recipes.Get(3914)).toBe(recipe)
		expect(ns.Recipes.Get(424242)).toBeNil()
	end)

	it("finds the learned recipe of the open profession that makes an item", function()
		local world, ns = Boot()
		world.recipes[2963].learned = false
		expect(ns.Recipes.MadeBy(2996)).toBeNil()
		world.recipes[2963].learned = true
		ns.Recipes.Reset()
		expect(ns.Recipes.MadeBy(2996)).toBe(2963)
		expect(ns.Recipes.MadeBy(2320)).toBeNil()
		-- Another profession opened: its own recipes.
		world.recipes[2963] = nil
		world.profession.child.professionID = 2950
		expect(ns.Recipes.MadeBy(2996)).toBeNil()
	end)
end)

describe("Economics", function()
	it("costs a recipe from vendor and auction prices", function()
		local world, ns = Boot()
		world.auction[2996] = 200
		local result = ns.Economics.Evaluate(ns.Recipes.Get(3914)) -- 2 Bolt of Linen Cloth + 1 Coarse Thread
		expect(result.cost).toBe(410)
		expect(result.value).toBe(60)
		expect(result.valueSource).toBe("vendor")
		expect(result.profit).toBe(-350)
		expect(result.parts[2].price.source).toBe("vendor")
	end)

	it("reports missing reagent prices instead of guessing", function()
		local _, ns = Boot()
		local result = ns.Economics.Evaluate(ns.Recipes.Get(3914))
		expect(result.cost).toBeNil()
		expect(result.missing).toEqual({ 2996 })
		expect(result.profit).toBeNil()
	end)

	it("leaves reagents the player unticked out of the cost", function()
		local _, ns = Boot()
		local recipe = ns.Recipes.Get(3914) -- 2 Bolt of Linen Cloth (no price yet) + 1 Coarse Thread
		expect(ns.Economics.Evaluate(recipe).cost).toBeNil()
		ns.Economics.SetExcluded(2996, true)
		local result = ns.Economics.Evaluate(recipe)
		expect(result.cost).toBe(10)
		expect(result.missing).toEqual({})
		expect(result.parts[1].excluded).toBe(true)
		expect(result.profit).toBe(50)
		ns.Economics.SetExcluded(2996, false)
		expect(ns.Economics.Evaluate(recipe).cost).toBeNil()
	end)

	it("multiplies the value by the average yield", function()
		local world, ns = Boot()
		world.recipes[2963].quantity = 3
		world.auction[2589] = 10
		local result = ns.Economics.Evaluate(ns.Recipes.Get(2963))
		expect(result.yield).toBe(3)
		expect(result.value).toBe(120)
		expect(result.profit).toBe(100)
	end)

	it("counts enchantments' reagents as a loss (there's no item to sell)", function()
		local world, ns = Boot()
		local recipe = ns.Recipes.Get(7418)
		expect(ns.Economics.Evaluate(recipe).profit).toBeNil() -- reagent price unknown
		world.auction[10940] = 30
		ns.Pricing.Invalidate()
		local result = ns.Economics.Evaluate(recipe)
		expect(result.enchant).toBe(true)
		expect(result.cost).toBe(30)
		expect(result.value).toBe(0)
		expect(result.profit).toBe(-30)
	end)

	it("dims profits that use old auction prices", function()
		local world, ns = Boot()
		world.auction[2996] = 200
		world.auctionAge[2996] = 30
		expect(ns.Economics.Evaluate(ns.Recipes.Get(3914)).stale).toBe(true)
	end)

	it("caches until prices change", function()
		local world, ns = Boot()
		local recipe = ns.Recipes.Get(3914)
		local first = ns.Economics.Evaluate(recipe)
		expect(ns.Economics.Evaluate(recipe)).toBe(first)
		world.auction[2996] = 200
		ns.Pricing.Invalidate()
		expect(ns.Economics.Evaluate(recipe).cost).toBe(410)
	end)
end)
