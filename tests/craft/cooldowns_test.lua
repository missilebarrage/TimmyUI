-- Profession cooldowns of every character: Mooncloth, transmutes (one shared cooldown), the
-- Salt Shaker and Essence of Innovation; chat lines when they're ready, /cf cd for the list.

local Professions = Harness.Professions

local MOONCLOTH, ARCANITE, AIR_TO_FIRE, INNOVATION = 18560, 17187, 17559, 1225470
local SALT_SHAKER = 15846
local HOUR = 3600
local NOW = 1790000000 -- the harness's server clock at the start

-- Everything printed, as a player reads it, without "Grey Tools: ".
local function Said(world)
	local out = {}
	for _, line in ipairs(world.printed) do
		out[#out + 1] = (Harness.Plain(line):gsub("^Grey Tools: ", ""))
	end
	return out
end

local function Slash(world, text)
	world.env.SlashCmdList.TIMMYUICRAFT(text)
end

-- Another character's saved cooldowns.
local function Alt(name, class, ready, told)
	return { name = name, realm = "Realm", class = class, ready = ready, told = told or {} }
end

local function Saved(characters, settings)
	return { TimmyUIDB = { craft = { schema = 2, settings = settings, cooldowns = characters } } }
end

describe("Cooldowns", function()
	it("lists the logged-in character's cooldowns, read at login", function()
		local world = Harness.Boot({
			configure = function(world)
				world.knownSpells[MOONCLOTH] = true
				world.knownSpells[INNOVATION] = true
				world.cooldowns[MOONCLOTH] = { start = world.clock.uptime - HOUR, duration = 95 * HOUR }
			end,
		})
		expect(Said(world)).toEqual({ "Ready on Tester: Essence of Innovation." })
		world.printed = {}
		Slash(world, "cd")
		expect(Said(world)).toEqual({
			"Profession cooldowns:",
			"    Tester: Mooncloth 3 d 22 h, Essence of Innovation ready",
		})
	end)

	it("says once when a cooldown is ready, and waits for the next", function()
		local world = Harness.Boot({
			configure = function(world)
				world.knownSpells[ARCANITE] = true
				world.cooldowns[ARCANITE] = { start = world.clock.uptime, duration = 47 * HOUR }
			end,
		})
		expect(Said(world)).toEqual({})
		world:Advance(47 * HOUR - 10)
		expect(Said(world)).toEqual({}, "not yet")
		world:Advance(20)
		expect(Said(world)).toEqual({ "Ready on Tester: Transmute." })
		world:Advance(30 * HOUR)
		expect(#Said(world)).toBe(1)
	end)

	it("at login, says what came ready on other characters while you were away; once", function()
		local world = Harness.Boot({
			saved = Saved({
				["Player-1-0000BBBB"] = Alt("Alchy", "PRIEST", { transmute = NOW - 60, mooncloth = NOW + 2 * HOUR }),
				["Player-1-0000CCCC"] = Alt("Hidey", "ROGUE", { saltShaker = NOW - HOUR }, { saltShaker = NOW - HOUR }),
			}),
		})
		expect(Said(world)).toEqual({ "Ready on Alchy: Transmute." }, "Hidey's was said before")
		world:Advance(2 * HOUR)
		expect(Said(world)).toEqual({ "Ready on Alchy: Transmute.", "Ready on Alchy: Mooncloth." })
		local again = Harness.Restart(world, { gap = 60 })
		expect(Said(again)).toEqual({}, "said already")
		Slash(again, "cd")
		expect(Said(again)).toEqual({
			"Profession cooldowns:",
			"    Alchy: Mooncloth ready, Transmute ready",
			"    Hidey: Salt Shaker ready",
		})
		expect(again.env.TimmyUIDB.craft.cooldowns["Player-1-0000AAAA"]).toBeNil()
	end)

	it("saves a craft's cooldown when it's made; transmutes are one cooldown", function()
		local world = Harness.Boot()
		expect(Said(world)).toEqual({}, "no crafts known")
		world.cooldowns[AIR_TO_FIRE] = { start = world.clock.uptime, duration = 23 * HOUR }
		world.cooldowns[ARCANITE] = { start = world.clock.uptime, duration = 23 * HOUR }
		world:Cast(AIR_TO_FIRE)
		world:Advance(3)
		Slash(world, "cd")
		expect(Said(world)).toEqual({ "Profession cooldowns:", "    Tester: Transmute 23 h" })
		expect(world.env.TimmyUIDB.craft.cooldowns["Player-1-0000AAAA"].name).toBe("Tester")
	end)

	it("tracks the Salt Shaker of a character carrying one", function()
		local world = Harness.Boot({
			configure = function(world)
				world.itemCounts[SALT_SHAKER] = 1
				world.itemCooldowns[SALT_SHAKER] = { start = world.clock.uptime, duration = 71 * HOUR }
			end,
		})
		Slash(world, "cd")
		expect(Said(world)).toEqual({ "Profession cooldowns:", "    Tester: Salt Shaker 2 d 23 h" })
	end)

	it("a profession window listing Mooncloth as learned is enough", function()
		local world = Harness.Boot({
			configure = function(world)
				world.recipes[MOONCLOTH] = {
					name = "Mooncloth",
					categoryID = 2586,
					product = 14342,
					reagents = { { 14256, 2 } },
					relativeDifficulty = 0,
				}
				world.categories = { [2586] = { name = "Materials", uiOrder = 1 } }
			end,
		})
		expect(Said(world)).toEqual({}, "not a known spell: unknown until the window opens")
		Professions.Open(world)
		world:Advance(3)
		expect(Said(world)).toEqual({ "Ready on Tester: Mooncloth." })
	end)

	it("reads a cooldown that began before the computer started", function()
		local world = Harness.Boot({
			configure = function(world)
				world.knownSpells[MOONCLOTH] = true
				-- The game reports such a start 2^32 milliseconds too late.
				world.cooldowns[MOONCLOTH] = {
					start = world.clock.uptime - 10 * HOUR + 2 ^ 32 / 1000,
					duration = 95 * HOUR,
				}
			end,
		})
		Slash(world, "cd")
		expect(Said(world)).toEqual({ "Profession cooldowns:", "    Tester: Mooncloth 3 d 13 h" })
	end)

	it("during a fight reads and says nothing; after it, it catches up", function()
		local world = Harness.Boot({
			configure = function(world)
				world.knownSpells[ARCANITE] = true
				world.cooldowns[ARCANITE] = { start = world.clock.uptime, duration = 2 * HOUR }
			end,
		})
		world.combat = true
		world:Fire("PLAYER_REGEN_DISABLED")
		world:Advance(2 * HOUR + 5)
		Slash(world, "cd")
		world.cooldowns[INNOVATION] = { start = world.clock.uptime, duration = 23 * HOUR }
		world:Cast(INNOVATION)
		world:Advance(3)
		expect(Said(world)).toEqual({}, "nothing during the fight")
		world.combat = false
		world:Fire("PLAYER_REGEN_ENABLED")
		world:Advance(3)
		expect(Said(world)).toEqual({
			"Ready on Tester: Transmute.",
			"Profession cooldowns:",
			"    Tester: Transmute ready",
		})
		world.printed = {}
		Slash(world, "cd")
		expect(Said(world)).toEqual({
			"Profession cooldowns:",
			"    Tester: Transmute ready, Essence of Innovation 23 h",
		}, "the craft made during the fight, read after it")
	end)

	it("with the chat lines off says nothing; the list still works", function()
		local world = Harness.Boot({
			saved = Saved({}, { cooldownAlerts = false }),
			configure = function(world)
				world.knownSpells[MOONCLOTH] = true
			end,
		})
		expect(Said(world)).toEqual({})
		Slash(world, "cd")
		expect(Said(world)).toEqual({ "Profession cooldowns:", "    Tester: Mooncloth ready" })
		world.printed = {}
		world.ns.Database.Set("cooldownAlerts", true)
		expect(Said(world)).toEqual({ "Ready on Tester: Mooncloth." }, "switched on: what is ready")
	end)

	it("names characters with their surname where the game gives one (WoW Forever); forget takes it", function()
		local world = Harness.Boot({
			player = { surname = "Ashvale" },
			saved = Saved({
				["Player-1-0000BBBB"] = Alt("Alchy Stone", "PRIEST", { transmute = NOW + HOUR }),
				["Player-1-0000CCCC"] = Alt("Alchy Reed", "PRIEST", { mooncloth = NOW + HOUR }),
				["Player-1-0000DDDD"] = Alt("Alchy Fern", "PRIEST", { mooncloth = NOW + HOUR }),
			}),
		})
		world.cooldowns[AIR_TO_FIRE] = { start = world.clock.uptime, duration = 23 * HOUR }
		world:Cast(AIR_TO_FIRE)
		world:Advance(3)
		expect(world.env.TimmyUIDB.craft.cooldowns["Player-1-0000AAAA"].name).toBe("Tester Ashvale")
		Slash(world, "cd forget alchy stone")
		Slash(world, "cd")
		local said = Said(world)
		expect(said[1]).toBe("Forgot alchy stone's cooldowns.")
		local names = {}
		for _, line in ipairs(said) do
			names[#names + 1] = line:match("^    ([^:]+):")
		end
		expect(names).toEqual({ "Alchy Fern", "Alchy Reed", "Tester Ashvale" }, "the one named, only")
		world.printed = {}
		Slash(world, "cd forget alchy") -- a first name alone: everyone who has it
		local cooldowns = world.env.TimmyUIDB.craft.cooldowns
		expect(cooldowns["Player-1-0000CCCC"] == nil and cooldowns["Player-1-0000DDDD"] == nil).toBe(true)
		expect(cooldowns["Player-1-0000AAAA"] ~= nil).toBe(true)
	end)

	it("/cf cd forget drops a character; with none saved the list says how to fill it", function()
		local world = Harness.Boot({
			saved = Saved({
				["Player-1-0000BBBB"] = Alt("Alchy", "PRIEST", { transmute = NOW - 60 }, { transmute = NOW - 60 }),
			}),
		})
		Slash(world, "cd forget Nobody")
		Slash(world, "cd forget alchy")
		Slash(world, "cd")
		local said = Said(world)
		expect(said[1]).toBe("No character named Nobody has cooldowns saved.")
		expect(said[2]).toBe("Forgot alchy's cooldowns.")
		expect(said[3]:find("No profession cooldowns known yet", 1, true) ~= nil).toBe(true)
		expect(world.env.TimmyUIDB.craft.cooldowns["Player-1-0000BBBB"]).toBeNil()
	end)

	it("has its switch and a Show button on the Professions page; /cf alone opens the page", function()
		local world, ns = Harness.Boot({
			saved = Saved({ ["Player-1-0000BBBB"] = Alt("Alchy", "PRIEST", { transmute = NOW + HOUR }) }),
		})
		local alerts, show
		for _, row in ipairs(ns.Options.Rows()) do
			if row.key == "cooldownAlerts" then
				alerts = row
			elseif row.type == "button" and row.text == "Show" then
				show = row
			end
		end
		expect(alerts ~= nil).toBe(true)
		expect(show ~= nil).toBe(true)
		show.onClick()
		expect(Said(world)).toEqual({ "Profession cooldowns:", "    Alchy: Transmute 1 h" })
		Slash(world, "")
		expect(world.openedPages).toEqual({ "professions" })
	end)

	it("drops broken saved entries", function()
		local world = Harness.Boot({
			saved = Saved({
				["Player-1-0000BBBB"] = Alt(
					"Alchy",
					"PRIEST",
					{ transmute = "soon", bogus = 5, mooncloth = NOW + HOUR }
				),
				["Player-1-0000CCCC"] = "junk",
				[7] = Alt("Seven", "MAGE", { transmute = NOW }),
			}),
		})
		Slash(world, "cd")
		expect(Said(world)).toEqual({ "Profession cooldowns:", "    Alchy: Mooncloth 1 h" })
		local saved = world.env.TimmyUIDB.craft.cooldowns
		expect(saved["Player-1-0000CCCC"]).toBeNil()
		expect(saved[7]).toBeNil()
		expect(saved["Player-1-0000BBBB"].ready).toEqual({ mooncloth = NOW + HOUR })
	end)
	it("counts only your own crafts, not a party member's", function()
		local world = Harness.Boot()
		world.cooldowns[MOONCLOTH] = { start = world.clock.uptime, duration = 95 * HOUR }
		world:Fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-3-1-1-1-18560-0000000002", MOONCLOTH)
		world.cooldowns[MOONCLOTH] = nil
		world:Advance(3)
		Slash(world, "cd")
		expect(Said(world)[1]:find("No profession cooldowns known yet", 1, true) ~= nil).toBe(true)
	end)

	it("keeps a saved cooldown the game hasn't sent yet at login (no false ready)", function()
		local world = Harness.Boot({
			saved = Saved({ ["Player-1-0000AAAA"] = Alt("Tester", "MAGE", { mooncloth = NOW + 10 * HOUR }) }),
			configure = function(world)
				world.knownSpells[MOONCLOTH] = true
			end,
		})
		expect(Said(world)).toEqual({})
		Slash(world, "cd")
		expect(Said(world)).toEqual({ "Profession cooldowns:", "    Tester: Mooncloth 10 h" })
	end)
end)
