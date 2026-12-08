-- Core: loading, saved variables, settings, events, formatting, compatibility wrappers.

describe("Loading", function()
	it("loads every TOC file without errors or leaked globals", function()
		local world = Harness.Boot()
		expect(#world.errors).toBe(0)
		expect(Harness.LeakedGlobals(world)).toEqual({})
	end)

	it("lists exactly the files that exist", function()
		local files = Harness.TocFiles()
		for _, file in ipairs(files) do
			local handle = io.open(ROOT_DIR .. "/TimmyUI/" .. file, "r")
			expect(handle ~= nil).toBe(true)
			if handle then
				handle:close()
			end
		end
	end)

	it("declares the metadata the client and the packager need", function()
		local main = Harness.TocMetadata()
		expect(main.Interface).toBe("16001")
		expect(main.Author).toBe("Tim")
		expect(main.SavedVariables).toBe("TimmyUIDB")
		expect(main["X-License"]).toBe("GPL-3.0")
	end)

	it("opens the settings with /cf, out of combat only", function()
		local world = Harness.Boot()
		expect(world.env.SLASH_TIMMYUICRAFT1).toBe("/cf")
		world.env.SlashCmdList.TIMMYUICRAFT("")
		expect(world.openedPages).toEqual({ "professions" })
		world.combat = true
		world.env.SlashCmdList.TIMMYUICRAFT("")
		expect(#world.openedPages).toBe(1)
		expect(world:Output()).toContain("combat")
	end)
end)

describe("Database", function()
	it("creates the saved variables with defaults", function()
		local world, ns = Harness.Boot()
		local db = world.env.TimmyUIDB.craft
		expect(db.schema).toBe(ns.SCHEMA)
		expect(db.settings.showProfit).toBe(true)
		expect(db.settings.rowHeight).toBe(16)
		expect(type(db.ui)).toBe("table")
	end)

	it("drops what the first development version recorded", function()
		local world = Harness.Boot({
			saved = {
				TimmyUIDB = {
					craft = {
						schema = 1,
						settings = { valueColumn = "off", showUnlearned = true, sortMode = "leveling", rowHeight = 20 },
						ui = { collapsed = { [2948] = { [2583] = true } } },
						observed = { merchants = {} },
						names = { npc = {} },
						probe = { t = 1 },
						verify = { t = 1 },
					},
				},
			},
		})
		local db = world.env.TimmyUIDB.craft
		expect(db.schema).toBe(2)
		expect(db.observed).toBeNil()
		expect(db.names).toBeNil()
		expect(db.probe).toBeNil()
		expect(db.verify).toBeNil()
		expect(db.settings).toEqual({
			listOverlay = true,
			sortMode = "category",
			rowHeight = 20,
			showProfit = false,
			colorByDifficulty = true,
			skillUpIcons = false,
			showCosts = true,
			staleDays = 7,
			ignoreStale = false,
			pricesTab = true,
			cooldownAlerts = true,
			cooldownCountdown = false,
			cooldownReminder = false,
			cooldownsTab = true,
		})
		expect(db.ui.collapsed[2948][2583]).toBe(true)
	end)

	it("repairs invalid settings and drops unknown ones", function()
		local world = Harness.Boot({
			saved = {
				TimmyUIDB = {
					craft = {
						schema = 2,
						settings = { rowHeight = 17, sortMode = "profit", staleDays = 0, removedSetting = true },
					},
				},
			},
		})
		local settings = world.env.TimmyUIDB.craft.settings
		expect(settings.rowHeight).toBe(16)
		expect(settings.sortMode).toBe("profit")
		expect(settings.staleDays).toBe(7)
		expect(settings.removedSetting).toBeNil()
	end)

	it("keeps data from a newer version untouched", function()
		local saved = { schema = 99, settings = { rowHeight = 20 }, future = { kept = true } }
		local world, ns = Harness.Boot({ saved = { TimmyUIDB = { craft = saved } } })
		expect(ns.Database.IsReadOnly()).toBe(true)
		expect(world.env.TimmyUIDB.craft.schema).toBe(99)
		expect(world.env.TimmyUIDB.craft.future.kept).toBe(true)
		expect(world:Output()).toContain("newer version")
		expect(ns.Database.Set("rowHeight", 16)).toBe(true)
		expect(world.env.TimmyUIDB.craft.settings.rowHeight).toBe(20)
	end)

	it("refuses invalid values and signals changes", function()
		local _, ns = Harness.Boot()
		local seen = {}
		ns.Events.On("CF_SETTINGS_CHANGED", function(key, value)
			seen[#seen + 1] = key .. "=" .. tostring(value)
		end)
		expect(ns.Database.Set("rowHeight", 18)).toBe(false)
		expect(ns.Database.Set("rowHeight", 20)).toBe(true)
		expect(ns.Database.Set("rowHeight", 20)).toBe(true)
		expect(seen).toEqual({ "rowHeight=20" })
	end)

	it("keeps TimmyUI's other saved settings alongside", function()
		local world = Harness.Boot({ saved = { TimmyUIDB = { muteErrors = true } } })
		expect(world.env.TimmyUIDB.muteErrors).toBe(true)
		expect(world.env.TimmyUIDB.craft.schema).toBe(2)
	end)

	it("survives a save and reload", function()
		local world, ns = Harness.Boot()
		ns.Database.Set("sortMode", "profit")
		ns.Database.Section("ui").collapsed = { [2948] = { [2583] = true } }
		local reloaded = Harness.Restart(world)
		local db = reloaded.env.TimmyUIDB.craft
		expect(db.settings.sortMode).toBe("profit")
		expect(db.ui.collapsed[2948][2583]).toBe(true)
	end)
end)

describe("Events", function()
	it("debounces bursts into one call", function()
		local world, ns = Harness.Boot()
		local calls = 0
		for _ = 1, 5 do
			ns.Events.Debounce("test", 0.5, function()
				calls = calls + 1
			end)
		end
		world:Advance(0.4)
		expect(calls).toBe(0)
		world:Advance(0.2)
		expect(calls).toBe(1)
	end)

	it("isolates a failing handler", function()
		local world, ns = Harness.Boot()
		local reached = false
		ns.Events.On("CF_TEST", function()
			error("boom")
		end)
		ns.Events.On("CF_TEST", function()
			reached = true
		end)
		ns.Events.Fire("CF_TEST")
		expect(reached).toBe(true)
		expect(#world.errors).toBe(1)
		world.errors = {}
	end)
end)

describe("Format", function()
	it("formats money in full and compactly", function()
		local _, ns = Harness.Boot()
		local Format = ns.Format
		local Plain = Harness.Plain
		expect(Plain(Format.Money(12345))).toBe("1g 23s 45c")
		expect(Plain(Format.Money(12345, { compact = true }))).toBe("1g 23s")
		expect(Plain(Format.Money(3510, { compact = true }))).toBe("35s 10c")
		expect(Plain(Format.Money(48, { compact = true }))).toBe("48c")
		expect(Plain(Format.Money(0))).toBe("0c")
		expect(Plain(Format.Money(10005, { compact = true }))).toBe("1g")
		expect(Plain(Format.Money(-250))).toBe("-2s 50c")
		expect(Plain(Format.Money(250, { signed = true }))).toBe("+2s 50c")
	end)

	it("draws the game's coin icons, or letters in colorblind mode", function()
		local world, ns = Harness.Boot()
		expect(ns.Format.Money(12345)).toBe(
			"1|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t 23|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t "
				.. "45|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
		)
		world.cvars.colorblindMode = "1"
		expect(ns.Format.Money(12345)).toBe("1g 23s 45c")
	end)

	it("colors profit by sign", function()
		local _, ns = Harness.Boot()
		expect(ns.Format.Profit(100)).toContain(ns.Format.COLOR.gain)
		expect(ns.Format.Profit(-100)).toContain(ns.Format.COLOR.loss)
		expect(Harness.Plain(ns.Format.Profit(0))).toBe("0c")
	end)
end)

describe("Compat", function()
	it("reads an item's sale facts once the client has the item", function()
		local world, ns = Harness.Boot()
		world.items[4343] = { name = "Brown Linen Pants", sellPrice = 75, bindType = 2 }
		local sell, bind = ns.Compat.ItemSale(4343)
		expect(sell).toBe(75)
		expect(bind).toBe(2)
		world.items[4343].loading = true
		expect(ns.Compat.ItemSale(4343)).toBeNil()
	end)

	it("knows the player's faction", function()
		local world, ns = Harness.Boot()
		world.player.faction = "Horde"
		expect(ns.Compat.PlayerFaction()).toBe("H")
		world.player.faction = "Alliance"
		expect(ns.Compat.PlayerFaction()).toBe("A")
	end)
end)

describe("Moving over from the Craft Forever addon", function()
	local OLD = {
		schema = 2,
		settings = { sortMode = "profit", showProfit = false },
		ui = { auctionatorCraftingWasOn = true, collapsed = { [2948] = { [2583] = true } } },
		excluded = { [2996] = true },
	}

	it("copies the Craft Forever addon's saved variables the first time", function()
		local world, ns = Harness.Boot({ saved = { CraftForeverDB = OLD } })
		local db = world.env.TimmyUIDB.craft
		expect(ns.Database.Imported()).toBe(true)
		expect(db.settings.sortMode).toBe("profit")
		expect(db.settings.showProfit).toBe(false)
		expect(db.ui.auctionatorCraftingWasOn).toBe(true)
		expect(db.ui.collapsed[2948][2583]).toBe(true)
		expect(db.excluded[2996]).toBe(true)
		world.env.CraftForeverDB.settings.sortMode = "category"
		expect(db.settings.sortMode).toBe("profit") -- a copy, not the same tables
	end)

	it("doesn't copy again once TimmyUI has its own", function()
		local world, ns = Harness.Boot({
			saved = {
				TimmyUIDB = { craft = { schema = 2, settings = { sortMode = "category" } } },
				CraftForeverDB = OLD,
			},
		})
		expect(ns.Database.Imported()).toBe(false)
		expect(world.env.TimmyUIDB.craft.settings.sortMode).toBe("category")
	end)

	it("stays off, and says so, while the Craft Forever addon is still loaded", function()
		local world, ns = Harness.Boot({
			saved = { CraftForeverDB = OLD },
			configure = function(world)
				world.loadedAddons.CraftForever = true
			end,
		})
		expect(world:Output()).toContain("your Craft Forever settings were copied over")
		Harness.Professions.Open(world)
		expect(ns.Integration.Current()).toBeNil()
		expect(world.env.TimmyUICraftList).toBeNil()
	end)
end)
