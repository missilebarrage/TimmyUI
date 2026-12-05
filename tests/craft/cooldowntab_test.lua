-- The Cooldowns tab, under the Prices tab down the Professions window's right side: a page with
-- every character's profession cooldowns, the time left and when each is ready.

local Professions = Harness.Professions

local MOONCLOTH = 18560
local HOUR = 3600
local NOW = 1790000000 -- the harness's server clock at the start: Mon 14:13 UTC

local function Alt(name, class, ready)
	return { name = name, realm = "Realm", class = class, ready = ready, told = {} }
end

-- Alchy's transmute is ready in 2 hours, Weaver's Mooncloth is ready, and the logged-in Tester's
-- Mooncloth has 94 hours to go.
local function Open(options)
	options = options or {}
	local world, ns = Harness.Boot({
		saved = {
			TimmyUIDB = {
				craft = {
					schema = 2,
					settings = options.settings,
					cooldowns = options.characters or {
						["Player-1-0000BBBB"] = Alt("Alchy", "PRIEST", { transmute = NOW + 2 * HOUR }),
						["Player-1-0000CCCC"] = Alt("Weaver", "MAGE", { mooncloth = NOW - 60 }),
					},
				},
			},
		},
		configure = function(world)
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
	local frame = Professions.Open(world)
	return world, ns, frame
end

local function Page(ns)
	return ns.CooldownTab.Frames()
end

local function Click(tab, button, upInside)
	tab:GetScript("OnMouseUp")(tab, button or "LeftButton", upInside ~= false)
end

local function Checked(tab)
	return tab.SelectedTexture:IsShown()
end

local function Alphas(frame)
	return { frame.CraftingPage:GetAlpha(), frame.BookPage:GetAlpha() }
end

-- The rows as a player reads them: "Name | Left | At".
local function Lines(ns)
	local out = {}
	for _, row in ipairs(Page(ns).box.rows or {}) do
		local parts = { Harness.Plain(row.Name:GetText() or "") }
		local left, at = Harness.Plain(row.Left:GetText() or ""), row.At:GetText() or ""
		if left ~= "" then
			parts[#parts + 1] = left
		end
		if at ~= "" then
			parts[#parts + 1] = at
		end
		out[#out + 1] = table.concat(parts, " | ")
	end
	return out
end

describe("Cooldowns tab", function()
	it("adds a pocket watch tab under the Prices tab, or in its place with it off", function()
		local world, ns, frame = Open()
		local tab, prices = Page(ns).tab, ns.Prices.Frames().tab
		expect(tab:IsShown()).toBe(true)
		expect(tab.tooltipText).toBe("Cooldowns")
		expect(tab.Icon:GetTexture()).toBe("Interface/Icons/INV_Misc_PocketWatch_02")
		expect(tab.fillToInterior).toBe(true)
		expect(Checked(tab)).toBe(false)
		local point, relativeTo, relativePoint, x, y = tab:GetPoint(1)
		expect({ point, relativeTo, relativePoint, x, y }).toEqual({ "TOPLEFT", prices, "BOTTOMLEFT", 0, -2 })
		expect(tab:GetNumPoints()).toBe(1)
		ns.Database.Set("pricesTab", false)
		expect(select(2, tab:GetPoint(1))).toBe(frame.rightProfessionTabs[2])
		world.professionTabs = {}
		frame:RefreshRightTabs()
		expect(select(2, tab:GetPoint(1))).toBe(frame.ProfessionsOverviewTab)
		expect(tab:GetNumPoints()).toBe(1)
	end)

	it("lists every character's cooldowns: the time left and when, or Ready", function()
		local _, ns, frame = Open()
		Click(Page(ns).tab)
		local page = Page(ns).page
		expect(page:IsShown()).toBe(true)
		expect(page:GetFrameLevel()).toBeGreaterThan(frame.CraftingPage:GetFrameLevel())
		expect(Alphas(frame)).toEqual({ 0, 0 })
		expect(Lines(ns)).toEqual({
			"Alchy",
			"Transmute | 2 h | Mon 4:13 PM",
			"Tester",
			"Mooncloth | 3 d 22 h | Fri 12:13 PM",
			"Weaver",
			"Mooncloth | Ready",
		})
		local rows = Page(ns).box.rows
		expect(rows[1].Icon:IsShown()).toBe(false)
		expect(rows[2].Icon:IsShown()).toBe(true)
		expect(Page(ns).caption:GetText()).toBe("Next: Transmute on Alchy in 2 h")
		expect(Page(ns).empty:IsShown()).toBe(false)
	end)

	it("uses the 24-hour clock when the game's clock does", function()
		local _, ns = Open({
			configure = function(world)
				world.cvars.timeMgrUseMilitaryTime = "1"
			end,
		})
		Click(Page(ns).tab)
		expect(Lines(ns)[2]).toBe("Transmute | 2 h | Mon 16:13")
	end)

	it("follows the clock and new readings while it shows", function()
		local world, ns = Open()
		Click(Page(ns).tab)
		-- Steps of 30 seconds: the page refreshes on each.
		world:Advance(HOUR)
		expect(Lines(ns)[2]).toBe("Transmute | 1 h | Mon 4:13 PM")
		world:Advance(HOUR - 60)
		expect(Lines(ns)[2]).toBe("Transmute | 1 min | Mon 4:13 PM") -- 57 seconds to go
		world:Advance(120)
		expect(Lines(ns)[2]).toBe("Transmute | Ready")
		expect(Page(ns).caption:GetText()).toBe("Next: Mooncloth on Tester in 3 d 19 h")
		world.env.SlashCmdList.TIMMYUICRAFT("cd forget Weaver")
		expect(Lines(ns)).toEqual({
			"Alchy",
			"Transmute | Ready",
			"Tester",
			"Mooncloth | 3 d 19 h | Fri 12:13 PM",
		})
	end)

	it("the caption names the cooldown that's ready first, whoever has it", function()
		local _, ns = Open({
			mine = false,
			characters = {
				["Player-1-0000AAAA"] = Alt("Aaron", "WARRIOR", { mooncloth = NOW + 10 * HOUR }),
				["Player-1-0000ZZZZ"] = Alt("Zed", "ROGUE", { transmute = NOW + HOUR }),
			},
		})
		Click(Page(ns).tab)
		expect(Page(ns).caption:GetText()).toBe("Next: Transmute on Zed in 1 h")
	end)

	it("says when no cooldowns are known yet, and when everything is ready", function()
		local _, ns = Open({ characters = {}, mine = false })
		Click(Page(ns).tab)
		expect(Lines(ns)).toEqual({})
		expect(Page(ns).empty:IsShown()).toBe(true)
		expect(Page(ns).empty:GetText()).toBe(ns.L.CD_NONE)
		expect(Page(ns).caption:GetText()).toBe("")
		local _, ready = Open({ characters = { ["Player-1-0000CCCC"] = Alt("Weaver", "MAGE", { mooncloth = 0 }) }, mine = false })
		Click(Page(ready).tab)
		expect(Page(ready).caption:GetText()).toBe("Everything is ready")
	end)

	it("takes the Prices page's place and back; Blizzard's pages come back as they were", function()
		local _, ns, frame = Open()
		local tab, prices = Page(ns).tab, ns.Prices.Frames()
		frame.BookPage:SetAlpha(0.8)
		Click(prices.tab)
		Click(tab)
		expect(prices.page:IsShown()).toBe(false)
		expect(Page(ns).page:IsShown()).toBe(true)
		expect(Alphas(frame)).toEqual({ 0, 0 })
		expect(Checked(tab)).toBe(true)
		expect(Checked(prices.tab)).toBe(false)
		expect(Checked(frame.rightProfessionTabs[1])).toBe(false)
		Click(prices.tab)
		expect(Page(ns).page:IsShown()).toBe(false)
		expect(prices.page:IsShown()).toBe(true)
		expect(Checked(tab)).toBe(false)
		Click(tab)
		Click(frame.rightProfessionTabs[1])
		expect(Page(ns).page:IsShown()).toBe(false)
		expect(prices.page:IsShown()).toBe(false)
		expect(Alphas(frame)).toEqual({ 1, 0.8 })
		expect(Checked(frame.rightProfessionTabs[1])).toBe(true)
	end)

	it("closes as a profession opens or the window closes, and its timer stops", function()
		local world, ns, frame = Open()
		local refreshes = 0
		local refresh = ns.CooldownTab.Refresh
		ns.CooldownTab.Refresh = function(...)
			refreshes = refreshes + 1
			return refresh(...)
		end
		Click(Page(ns).tab)
		refreshes = 0
		world:Advance(60)
		expect(refreshes).toBe(2) -- every 30 seconds while it shows
		Professions.Open(world)
		expect(Page(ns).page:IsShown()).toBe(false)
		expect(Checked(frame.rightProfessionTabs[1])).toBe(true)
		Click(Page(ns).tab)
		frame:Hide()
		expect(Page(ns).page:IsShown()).toBe(false)
		expect(Alphas(frame)).toEqual({ 1, 1 })
		refreshes = 0
		world:Advance(5 * 60)
		expect(refreshes).toBe(0)
	end)

	it("hides the tab with its setting off, and in the gamepad UI", function()
		local world, ns, frame = Open()
		Click(Page(ns).tab)
		ns.Database.Set("cooldownsTab", false)
		expect(Page(ns).tab:IsShown()).toBe(false)
		expect(Page(ns).page:IsShown()).toBe(false)
		expect(Alphas(frame)).toEqual({ 1, 1 })
		expect(Checked(frame.rightProfessionTabs[1])).toBe(true)
		ns.Database.Set("cooldownsTab", true)
		expect(Page(ns).tab:IsShown()).toBe(true)
		frame:Hide()
		world.gamepad = true
		Professions.Open(world)
		expect(Page(ns).tab:IsShown()).toBe(false)
	end)
end)
