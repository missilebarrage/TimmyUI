-- The settings panel, and regressions found in reviews.

local Professions = Harness.Professions

local function Open(options)
	options = options or {}
	local configure = options.configure
	options.configure = function(world, env)
		world.recipes[3914] = {
			name = "Brown Linen Pants",
			categoryID = 2587,
			product = 4343,
			reagents = { { 2996, 2 }, { 2320, 1 } },
			relativeDifficulty = 1,
		}
		world.recipes[8776] = {
			name = "Linen Belt",
			categoryID = 2586,
			product = 7026,
			reagents = { { 2996, 1 }, { 2320, 1 } },
			relativeDifficulty = 0,
		}
		world.knownSpells[3914] = true
		world.knownSpells[8776] = true
		world.categories =
			{ [2586] = { name = "Belts", uiOrder = 1100 }, [2587] = { name = "Leggings", uiOrder = 1200 } }
		if configure then
			configure(world, env)
		end
	end
	local world, ns = Harness.Boot(options)
	if options.beforeOpen then
		options.beforeOpen(world, ns)
	end
	local frame = Professions.Open(world)
	return world, ns, frame
end

describe("Options", function()
	-- The settings window's Professions page: its rows by setting.
	local function Rows(ns)
		local byKey = {}
		for _, row in ipairs(ns.Options.Rows()) do
			if row.key then
				byKey[row.key] = row
			end
		end
		return byKey
	end

	it("has every setting on the settings window's Professions page", function()
		local _, ns = Harness.Boot()
		local rows = Rows(ns)
		for key in pairs(ns.Database.DEFAULTS) do
			expect(rows[key] ~= nil).toBe(true)
		end
		expect(rows.listOverlay.type).toBe("toggle")
		expect(rows.sortMode.type).toBe("dropdown")
		expect(rows.rowHeight.choices).toEqual({ { 16, "Compact" }, { 20, "Normal" } })
		expect(rows.staleDays.type).toBe("slider")
		expect(rows.staleDays.min).toBe(1)
		expect(rows.staleDays.max).toBe(60)
		expect(rows.staleDays.format(7)).toBe("7 days")
	end)

	it("reads and writes the settings", function()
		local _, ns = Harness.Boot()
		local row = Rows(ns).sortMode
		row.set("profit")
		expect(ns.Database.Get("sortMode")).toBe("profit")
		ns.Database.Set("sortMode", "category")
		expect(row.get()).toBe("category")
	end)

	it("announces changes made on the page and refuses invalid ones", function()
		local _, ns = Harness.Boot()
		local seen = {}
		ns.Events.On("CF_SETTINGS_CHANGED", function(key, value)
			seen[#seen + 1] = key .. "=" .. tostring(value)
		end)
		local revision = ns.Pricing.Revision()
		Rows(ns).ignoreStale.set(true)
		expect(seen).toEqual({ "ignoreStale=true" })
		expect(ns.Pricing.Revision()).toBe(revision + 1)
		Rows(ns).rowHeight.set(18)
		expect(ns.Database.Get("rowHeight")).toBe(16)
	end)

	it("starts with its features off on a new install; the rest keep their defaults", function()
		local world, ns = Harness.Boot({ fresh = true })
		for _, key in ipairs(Harness.FEATURES) do
			expect(ns.Database.Get(key)).toBe(false)
		end
		expect(ns.Database.Get("showProfit")).toBe(true)
		expect(ns.Database.Get("sortMode")).toBe("category")
		expect(world.env.TimmyUIDB.craft.settings.listOverlay).toBe(false)
	end)

	it("keeps an install's saved features as they are", function()
		local world, ns = Harness.Boot({
			fresh = true,
			saved = { TimmyUIDB = { craft = { schema = 2, settings = { listOverlay = true, pricesTab = false } } } },
		})
		expect(ns.Database.Get("listOverlay")).toBe(true)
		expect(ns.Database.Get("pricesTab")).toBe(false)
		expect(world.env.TimmyUIDB.craft.settings.cooldownsTab).toBe(false)
	end)
end)

describe("Auctionator's crafting costs", function()
	it("are turned off while the cost panel is on, and back on when it's turned off", function()
		local world, ns = Harness.Boot()
		expect(world.auctionatorConfig.crafting_info_show).toBe(false)
		ns.Database.Set("showCosts", false)
		expect(world.auctionatorConfig.crafting_info_show).toBe(true)
		ns.Database.Set("showCosts", true)
		expect(world.auctionatorConfig.crafting_info_show).toBe(false)
		-- Turned back on in Auctionator by hand: off again at the next login.
		world.auctionatorConfig.crafting_info_show = true
		local reloaded = Harness.Restart(world)
		expect(reloaded.auctionatorConfig.crafting_info_show).toBe(false)
	end)

	it("stay off when they were off before", function()
		local world, ns = Harness.Boot({
			configure = function(world)
				world.auctionatorConfig.crafting_info_show = false
			end,
		})
		expect(world.auctionatorConfig.crafting_info_show).toBe(false)
		ns.Database.Set("showCosts", false)
		expect(world.auctionatorConfig.crafting_info_show).toBe(false)
	end)

	it("don't matter without Auctionator", function()
		local world = Harness.Boot({ auctionator = false })
		expect(#world.errors).toBe(0)
	end)
end)

describe("Regressions", function()
	it("keeps the list working when the cost panel fails (it stopped everything once)", function()
		local world, ns = Open({
			beforeOpen = function(_, ns)
				ns.Costs.Create = function()
					error("cost panel failed")
				end
			end,
		})
		expect(ns.Integration.Current() ~= nil).toBe(true)
		expect(world.env.TimmyUICraftList:IsShown()).toBe(true)
		expect(#ns.RecipeList.Model().rows).toBe(2)
		-- The error is still reported (BugSack shows it).
		expect(#world.errors).toBe(1)
		expect(tostring(world.errors[1])).toContain("cost panel failed")
		world.errors = {}
	end)

	it("doesn't rebuild forever when an item can't load", function()
		local world, ns = Open({
			configure = function(world)
				world.recipes[999002] = { name = "Unloadable", categoryID = 2587, product = 777777 }
				world.knownSpells[999002] = true
				world.items[777777] = { name = "Ghost", loading = true, fails = true }
			end,
		})
		world:Advance(3)
		local builds = world.pageInits
		local revision = ns.Pricing.Revision()
		world:Advance(10)
		expect(ns.Pricing.Revision()).toBe(revision)
		expect(world.pageInits).toBe(builds)
		local requests = 0
		for _, item in ipairs(world.itemRequests) do
			if item == 777777 then
				requests = requests + 1
			end
		end
		expect(requests).toBe(1)
	end)

	it("shows profits once item data arrives on a fresh launch", function()
		local world, ns = Open({
			configure = function(world)
				world.items[4343] = { name = "Brown Linen Pants", sellPrice = 60, bindType = 2, loading = true }
			end,
		})
		world.auction[2996] = 200
		ns.Pricing.Invalidate()
		world:Advance(0.1)
		local row = ns.RecipeList.Model().rows[2].children[1]
		expect(row.spell).toBe(3914)
		world:Advance(1)
		row = ns.RecipeList.Model().rows[2].children[1]
		expect(row.evaluation.profit).toBe(-350)
	end)

	it("never drives Blizzard's selection in combat and skips what's already shown", function()
		local world, ns = Open()
		world.env.C_TradeSkillUI.OpenRecipe(3914)
		local inits = world.formInits
		expect(ns.Integration.SelectNative(3914)).toBe(true)
		expect(world.formInits).toBe(inits)
		world.combat = true
		expect(ns.Integration.SelectNative(8776)).toBe(false)
		expect(world.formInits).toBe(inits)
		expect(world:Output()).toContain("during combat")
	end)

	it("resets the scroll position only when the list's subject changes", function()
		local world, ns = Open()
		local box
		for _, child in ipairs(world.env.TimmyUICraftList.children) do
			if child.template == "WowScrollBoxList" then
				box = child
			end
		end
		ns.Database.Set("colorByDifficulty", false)
		world:Advance(0.1)
		expect(box.retainedScroll).toBe(true)
		Professions.Search(world, "linen")
		expect(box.retainedScroll).toBe(false)
	end)
end)
