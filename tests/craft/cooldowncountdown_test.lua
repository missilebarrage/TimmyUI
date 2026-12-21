-- Profession cooldowns' countdown in chat, as the daily reset's: 1 hour, 30, 10, 5 and 1 minute
-- before a cooldown is ready, then the ready line.

local HOUR, MINUTE = 3600, 60
local NOW = 1790000000 -- the harness's server clock at the start

-- What was printed since the last call, as a player reads it, without "Grey Tools: ".
local function Said(world)
	local out = {}
	for _, line in ipairs(world.printed) do
		out[#out + 1] = (Harness.Plain(line):gsub("^Grey Tools: ", ""))
	end
	world.printed = {}
	return out
end

-- Weaver's Mooncloth ready `left` seconds after the start; the Professions settings `settings`
-- (a test world's player has Say when cooldowns are ready on, unless `fresh`: a new install's).
local function Boot(left, settings, fresh)
	local world, ns = Harness.Boot({
		fresh = fresh,
		saved = {
			TimmyUIDB = {
				craft = {
					schema = 2,
					settings = settings,
					cooldowns = {
						["Player-1-0000CCCC"] = {
							name = "Weaver",
							realm = "Realm",
							class = "MAGE",
							ready = { mooncloth = NOW + left },
							told = {},
						},
					},
				},
			},
		},
	})
	Said(world)
	return world, ns
end

describe("Cooldown countdown", function()
	it("says 1 hour, 30, 10, 5 and 1 minute before a cooldown is ready, then that it is", function()
		local world = Boot(2 * HOUR, { cooldownCountdown = true })
		local lines = {}
		for _, step in ipairs({ HOUR - 3, 30 * MINUTE, 20 * MINUTE, 5 * MINUTE, 4 * MINUTE, MINUTE + 1 }) do
			world:Advance(step)
			for _, line in ipairs(Said(world)) do
				lines[#lines + 1] = line
			end
		end
		expect(lines).toEqual({
			"Mooncloth on Weaver ready in 1 hour.",
			"Mooncloth on Weaver ready in 30 minutes.",
			"Mooncloth on Weaver ready in 10 minutes.",
			"Mooncloth on Weaver ready in 5 minutes.",
			"Mooncloth on Weaver ready in 1 minute.",
			"Ready on Weaver: Mooncloth.",
		})
		world:Advance(4 * HOUR)
		expect(Said(world)).toEqual({}, "once")
	end)

	it("off by default; Say when cooldowns are ready alone gives the ready line only", function()
		local world = Boot(2 * HOUR, nil, true)
		world:Advance(2 * HOUR)
		expect(Said(world)).toEqual({})
		world = Boot(2 * HOUR, { cooldownAlerts = true })
		world:Advance(2 * HOUR)
		expect(Said(world)).toEqual({ "Ready on Weaver: Mooncloth." })
	end)

	it("with Say when cooldowns are ready on too, the ready line comes once", function()
		local world = Boot(2 * HOUR, { cooldownCountdown = true, cooldownAlerts = true })
		world:Advance(2 * HOUR)
		local lines = Said(world)
		expect(#lines).toBe(6)
		expect(lines[6]).toBe("Ready on Weaver: Mooncloth.")
	end)

	it("says nothing for a mark passed before login", function()
		local world = Boot(20 * MINUTE, { cooldownCountdown = true })
		expect(Said(world)).toEqual({}, "not the 1 hour or 30 minutes ones")
		world:Advance(10 * MINUTE - 3)
		expect(Said(world)).toEqual({ "Mooncloth on Weaver ready in 10 minutes." })
	end)

	it("a line due during a fight comes when it ends, with the time left then", function()
		local world = Boot(HOUR + 10, { cooldownCountdown = true })
		world.combat = true
		world:Advance(2 * MINUTE + 7)
		expect(Said(world)).toEqual({}, "not during the fight")
		world.combat = false
		world:Fire("PLAYER_REGEN_ENABLED")
		expect(Said(world)).toEqual({ "Mooncloth on Weaver ready in 58 minutes." })
	end)

	it("a reading between two marks says nothing", function()
		local world, ns = Boot(2 * HOUR, { cooldownCountdown = true })
		world:Advance(HOUR - 3)
		expect(Said(world)).toEqual({ "Mooncloth on Weaver ready in 1 hour." })
		world:Advance(10 * MINUTE)
		ns.Events.Fire("CF_COOLDOWNS_CHANGED") -- a new reading, 50 minutes before
		expect(Said(world)).toEqual({})
		world:Advance(20 * MINUTE)
		expect(Said(world)).toEqual({ "Mooncloth on Weaver ready in 30 minutes." })
	end)

	it("a fight that ends as the cooldown is ready: only the ready line", function()
		local world = Boot(HOUR + 10, { cooldownCountdown = true, cooldownAlerts = false })
		world.combat = true
		world:Advance(HOUR + 7) -- every mark during the fight
		world.combat = false
		world:Fire("PLAYER_REGEN_ENABLED")
		expect(Said(world)).toEqual({}, "no countdown line once it's ready")
		world:Advance(2)
		expect(Said(world)).toEqual({ "Ready on Weaver: Mooncloth." })
	end)

	it("switched on, it says nothing for marks already passed, then counts down", function()
		local world, ns = Boot(2 * HOUR, { cooldownAlerts = false })
		world:Advance(HOUR + 10 * MINUTE)
		ns.Database.Set("cooldownCountdown", true)
		expect(Said(world)).toEqual({})
		world:Advance(20 * MINUTE)
		expect(Said(world)).toEqual({ "Mooncloth on Weaver ready in 30 minutes." })
		ns.Database.Set("cooldownCountdown", false)
		world:Advance(30 * MINUTE)
		expect(Said(world)).toEqual({}, "switched off")
	end)
end)
