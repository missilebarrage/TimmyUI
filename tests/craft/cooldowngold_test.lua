-- The Cooldowns tab's gold per day: each cooldown's craft profit over the days between two, a
-- transmute cooldown's best transmute, and all of it together under the list.

local Professions = Harness.Professions

local MOONCLOTH, ARCANITE, AIR_TO_FIRE, FIRE_TO_EARTH = 18560, 17187, 17559, 17560
local SALT_SHAKER = 15846
local FELCLOTH, MOONCLOTH_BAR = 14256, 14342
local THORIUM, ARCANE_CRYSTAL, ARCANITE_BAR = 12359, 12363, 12360
local AIR, FIRE = 7082, 7078
local DEEPROCK, REFINED = 8150, 15409
local ME = "Player-1-0000AAAA" -- the logged-in Tester
local HOUR = 3600
local NOW = 1790000000 -- the harness's server clock at the start

-- Auction prices (copper). Selling loses the auction house's 5%:
--   Mooncloth: 300,000 x 0.95 - 2 x 50,000 = 185,000 every 4 days: 46,250 a day
--   Arcanite: 600,000 x 0.95 - (10,000 + 400,000) = 160,000 every 2 days: 80,000 a day
--   Air to Fire: 60,000 x 0.95 - 20,000 = 37,000 every day
local PRICES = {
	[FELCLOTH] = 50000,
	[MOONCLOTH_BAR] = 300000,
	[THORIUM] = 10000,
	[ARCANE_CRYSTAL] = 400000,
	[ARCANITE_BAR] = 600000,
	[AIR] = 20000,
	[FIRE] = 60000,
	[DEEPROCK] = 5000,
}

local function Alt(name, class, ready, spells)
	return { name = name, realm = "Realm", class = class, ready = ready, told = {}, spells = spells }
end

-- The Professions window open on the Cooldowns tab. options.characters: the saved characters;
-- options.mine (default true): the logged-in Tester's Mooncloth runs; options.configure(world).
local function Open(options)
	options = options or {}
	local world, ns = Harness.Boot({
		auctionator = options.auctionator,
		saved = { TimmyUIDB = { craft = { schema = 2, cooldowns = options.characters or {} } } },
		configure = function(world)
			for item, price in pairs(PRICES) do
				world.items[item] = { name = "Item " .. item, sellPrice = 100 }
				world.auction[item] = price
			end
			world.spellNames[MOONCLOTH] = "Mooncloth"
			world.spellNames[ARCANITE] = "Transmute: Arcanite"
			world.spellNames[AIR_TO_FIRE] = "Transmute: Air to Fire"
			if options.mine ~= false then
				world.knownSpells[MOONCLOTH] = true
				world.cooldowns[MOONCLOTH] = { start = world.clock.uptime - HOUR, duration = 95 * HOUR }
			end
			if options.configure then
				options.configure(world)
			end
		end,
	})
	world:Advance(3) -- the logged-in character's cooldowns are read
	Professions.Open(world)
	local tab = ns.CooldownTab.Frames().tab
	tab:GetScript("OnMouseUp")(tab, "LeftButton", true)
	return world, ns
end

-- The rows as a player reads them: "Name | Gold".
local function Lines(ns)
	local out = {}
	for _, row in ipairs(ns.CooldownTab.Frames().box.rows or {}) do
		local gold = Harness.Plain(row.Gold:GetText() or "")
		out[#out + 1] = Harness.Plain(row.Name:GetText() or "") .. (gold ~= "" and " | " .. gold or "")
	end
	return out
end

local function Total(ns)
	return Harness.Plain(ns.CooldownTab.Frames().total:GetText() or "")
end

-- Points at the row named `name` (the `nth` of them): the tooltip's title and lines.
local function Hover(world, ns, name, nth)
	local seen = 0
	for _, row in ipairs(ns.CooldownTab.Frames().box.rows or {}) do
		if Harness.Plain(row.Name:GetText() or "") == name then
			seen = seen + 1
			if seen == (nth or 1) then
				row:GetScript("OnEnter")(row)
				local tooltip = world.env.GameTooltip
				local lines = { Harness.Plain(tooltip:GetText() or "") }
				for _, line in ipairs(tooltip.lines or {}) do
					lines[#lines + 1] = Harness.Plain(line[1])
				end
				return lines
			end
		end
	end
	error("no row " .. name)
end

local function Saved(world, guid)
	return world.env.TimmyUIDB.craft.cooldowns[guid]
end

describe("Cooldowns gold per day", function()
	it("shows each cooldown's craft profit a day, and all of it together under the list", function()
		local _, ns = Open({
			characters = {
				["Player-1-0000BBBB"] = Alt(
					"Alchy",
					"PRIEST",
					{ transmute = NOW + 2 * HOUR },
					{ [ARCANITE] = true, [AIR_TO_FIRE] = true }
				),
				["Player-1-0000CCCC"] = Alt("Weaver", "MAGE", { mooncloth = NOW - 60 }),
			},
		})
		expect(Lines(ns)).toEqual({
			"Alchy",
			"Transmute | +8g/day", -- Arcanite (80,000 a day) beats Air to Fire (37,000)
			"Tester",
			"Mooncloth | +4g 62s/day",
			"Weaver",
			"Mooncloth | +4g 62s/day",
		})
		local frames = ns.CooldownTab.Frames()
		expect(frames.box.rows[2].Gold:GetText():find("|cff8c8c8c/day|r", 1, true) ~= nil).toBe(true, "muted")
		expect(frames.total:IsShown()).toBe(true)
		expect(Total(ns)).toBe("+17g 25s/day") -- 80,000 + 46,250 + 46,250
	end)

	it("points at a cooldown for its craft, what it costs and sells for, and the profit", function()
		local world, ns = Open({
			characters = {
				["Player-1-0000BBBB"] = Alt("Alchy", "PRIEST", { transmute = NOW }, { [ARCANITE] = true }),
			},
		})
		local lines = Hover(world, ns, "Transmute")
		expect(lines[1]).toBe("Transmute: Arcanite")
		expect(lines[2]).toBe("Cost 41g  ·  Sells 57g (AH)")
		expect(lines[3]).toBe("+16g profit every 2 days")
		lines = Hover(world, ns, "Mooncloth")
		expect(lines[3]).toBe("+18g 50s profit every 4 days")
		-- A character's row has nothing to say.
		local tooltip, character = world.env.GameTooltip, ns.CooldownTab.Frames().box.rows[1]
		tooltip:Hide()
		expect(character:IsMouseEnabled()).toBe(true)
		character:GetScript("OnEnter")(character)
		expect(tooltip:IsShown()).toBe(false)
	end)

	it("says when an auction price is old, or when there are none without Auctionator", function()
		local world, ns = Open({
			configure = function(world)
				world.auctionAge[MOONCLOTH_BAR] = 9
			end,
		})
		expect(Hover(world, ns, "Mooncloth")[4]).toBe("Some auction prices are older than 7 days.")
		world, ns = Open({ auctionator = false })
		expect(Lines(ns)).toEqual({ "Tester", "Mooncloth | ?" })
		expect(Hover(world, ns, "Mooncloth")).toEqual({
			"Mooncloth",
			"Cost ?  ·  Sells 1s (vendor)",
			"Install Auctionator and scan the auction house to price these reagents.",
		})
	end)

	it("counts the best transmute a character knows; ? until its transmutes are seen", function()
		local world, ns = Open({
			mine = false,
			characters = {
				["Player-1-0000BBBB"] = Alt("Alchy", "PRIEST", { transmute = NOW }, { [AIR_TO_FIRE] = true }),
				["Player-1-0000DDDD"] = Alt("Brewer", "DRUID", { transmute = NOW }),
			},
		})
		expect(Lines(ns)).toEqual({ "Alchy", "Transmute | +3g 70s/day", "Brewer", "Transmute | ?" })
		expect(Total(ns)).toBe("+3g 70s/day", "the known ones")
		expect(Hover(world, ns, "Transmute", 1)[3]).toBe("+3g 70s profit every day")
		expect(Hover(world, ns, "Transmute", 2)).toEqual({
			"Transmute",
			"Log in on this character to see its transmutes.",
		})
	end)

	it("saves the crafts the logged-in character knows: the game's word, a craft made, its window", function()
		local world = Open({
			mine = false,
			configure = function(world)
				world.knownSpells[ARCANITE] = true
				world.cooldowns[ARCANITE] = { start = world.clock.uptime, duration = 47 * HOUR }
				world.recipes[FIRE_TO_EARTH] = {
					name = "Transmute: Fire to Earth",
					categoryID = 2586,
					product = 7076,
					reagents = { { FIRE, 1 } },
					relativeDifficulty = 0,
				}
				world.categories = { [2586] = { name = "Transmutes", uiOrder = 1 } }
			end,
		})
		world:Advance(3) -- the profession window's recipes are read
		local spells = Saved(world, ME).spells
		expect(spells[ARCANITE]).toBe(true)
		expect(spells[FIRE_TO_EARTH]).toBe(true, "learned, as its profession window lists it")
		expect(spells[AIR_TO_FIRE]).toBeNil()
		world:Cast(AIR_TO_FIRE)
		world:Advance(3)
		expect(Saved(world, ME).spells[AIR_TO_FIRE]).toBe(true, "made")
	end)

	it("a cooldown without a price shows ?; the total is the rest", function()
		local world, ns = Open({
			configure = function(world)
				world.itemCounts[SALT_SHAKER] = 1
				world.itemCooldowns[SALT_SHAKER] = { start = world.clock.uptime, duration = 71 * HOUR }
				-- Refined Deeprock Salt: the client knows no price for it.
				world.items[REFINED] = { name = "Refined Deeprock Salt", loading = true, fails = true }
			end,
		})
		world:Advance(1)
		expect(Lines(ns)).toEqual({ "Tester", "Mooncloth | +4g 62s/day", "Salt Shaker | ?" })
		expect(Total(ns)).toBe("+4g 62s/day")
		local lines = Hover(world, ns, "Salt Shaker")
		expect(lines[2]).toBe("Cost 50s  ·  Sells ?")
		expect(lines[3]).toBeNil()
	end)

	it("a loss shows in red, with a minus", function()
		local _, ns = Open({
			configure = function(world)
				world.auction[FELCLOTH] = 200000 -- 2 x 200,000 > 285,000
			end,
		})
		expect(Lines(ns)).toEqual({ "Tester", "Mooncloth | -2g 87s/day" }) -- -115,000 over 4 days
		local row = ns.CooldownTab.Frames().box.rows[2]
		expect(row.Gold:GetText():find("ff4c4c", 1, true) ~= nil).toBe(true)
		expect(Total(ns)).toBe("-2g 87s/day")
	end)

	it("follows new prices while it shows", function()
		local world, ns = Open()
		expect(Lines(ns)).toEqual({ "Tester", "Mooncloth | +4g 62s/day" })
		world.auction[MOONCLOTH_BAR] = 400000 -- 380,000 - 100,000 = 280,000: 70,000 a day
		Harness.Addons.ScanFinished(world)
		world:Advance(2.1)
		expect(Lines(ns)).toEqual({ "Tester", "Mooncloth | +7g/day" })
		expect(Total(ns)).toBe("+7g/day")
	end)

	it("checks the saved crafts as they load", function()
		local world = Open({
			mine = false,
			characters = {
				["Player-1-0000BBBB"] = Alt("Alchy", "PRIEST", { transmute = NOW }, {
					[ARCANITE] = true,
					[99999] = true,
					[AIR_TO_FIRE] = "yes",
				}),
				["Player-1-0000DDDD"] = Alt("Brewer", "DRUID", { transmute = NOW }, "junk"),
			},
		})
		expect(Saved(world, "Player-1-0000BBBB").spells).toEqual({ [ARCANITE] = true })
		expect(Saved(world, "Player-1-0000DDDD").spells).toBeNil()
	end)

	it("no cooldowns: no total", function()
		local _, ns = Open({ mine = false })
		local frames = ns.CooldownTab.Frames()
		expect(frames.empty:IsShown()).toBe(true)
		expect(frames.total:IsShown()).toBe(false)
	end)
end)
