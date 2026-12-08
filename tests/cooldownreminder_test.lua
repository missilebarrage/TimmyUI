-- Professions > Reminder at login: at the first login, a window with every character's profession
-- cooldowns that are ready or will be within 8 hours.

local HOUR = 3600
-- The harness's time() at the start (its local clock: 22:29:00).
local START = os.time({ year = 2026, month = 11, day = 21, hour = 22, min = 29, sec = 0 })

local function Alt(name, class, ready)
	return { name = name, realm = "Realm", class = class, ready = ready, told = {} }
end

-- Alchy's transmute is ready in 3 hours (its Mooncloth in 20), Weaver's Salt Shaker is ready, and
-- Farmer's Essence of Innovation is 9 hours away.
local function Characters()
	return {
		["Player-1-0000BBBB"] = Alt("Alchy", "PRIEST", { transmute = START + 3 * HOUR, mooncloth = START + 20 * HOUR }),
		["Player-1-0000CCCC"] = Alt("Weaver", "MAGE", { saltShaker = START - 60 }),
		["Player-1-0000DDDD"] = Alt("Farmer", "DRUID", { innovation = START + 9 * HOUR }),
	}
end

local function Saved(settings, characters)
	return { craft = { schema = 2, settings = settings, cooldowns = characters or Characters() } }
end

local function Plain(lines)
	local out = {}
	for index, line in ipairs(lines) do
		out[index] = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	end
	return out
end

test("cooldown reminder: at login, a window with every character's cooldowns ready within 8 hours", function()
	local w, ns = load(nil, Saved({ cooldownReminder = true }))
	local Reminder = ns.Craft.CooldownReminder
	eq(Reminder.Frame(), nil, "not before this character's cooldowns are read")
	w:Advance(4.1)
	local frame = Reminder.Frame()
	ok(frame and frame:IsShown(), "shows")
	same(Plain(Reminder.Lines()), { "Alchy", "Transmute | 3 h", "Weaver", "Salt Shaker | Ready" })
	ok(not Reminder.Row(1).icon:IsShown(), "a character: no icon")
	eq(select(4, Reminder.Row(1).name:GetPoint(1)), 0)
	ok(Reminder.Row(2).icon:IsShown(), "a cooldown: its icon")
	eq(select(4, Reminder.Row(2).name:GetPoint(1)), 30, "after the icon")
	frame:Hide()
	w:EnterCombat()
	w:LeaveCombat()
	ok(not frame:IsShown(), "a fight's end doesn't bring it back")
	local escape = false
	for _, name in ipairs(w.env.UISpecialFrames) do
		escape = escape or name == "TimmyUICooldownReminder"
	end
	ok(escape, "Escape closes it")
	eq(#w.errors, 0)
end)

test("cooldown reminder: lists cooldowns less than 8 hours away", function()
	local _, ns = load(
		nil,
		Saved(nil, {
			["Player-1-0000BBBB"] = Alt("Alchy", "PRIEST", { transmute = START + 8 * HOUR + 100 }),
			["Player-1-0000CCCC"] = Alt("Weaver", "MAGE", { saltShaker = START + 8 * HOUR + 99 }),
		})
	)
	local due = ns.Craft.CooldownReminder.Due(START + 100)
	eq(#due, 1, "8 hours away isn't less than 8")
	eq(due[1].entry.name, "Weaver")
	eq(due[1].cooldowns[1].left, 8 * HOUR - 1)
end)

test("cooldown reminder: shown again, it lists what is due then; nothing due, no window", function()
	local w, ns = load(nil, Saved({ cooldownReminder = true }))
	w:Advance(4.1)
	local Reminder = ns.Craft.CooldownReminder
	same(Plain(Reminder.Lines()), { "Alchy", "Transmute | 3 h", "Weaver", "Salt Shaker | Ready" })
	ns.Craft.Cooldowns.Forget("Alchy")
	ok(Reminder.Show())
	same(Plain(Reminder.Lines()), { "Weaver", "Salt Shaker | Ready" })
	ok(not Reminder.Row(3).name:IsShown(), "the lines left over hide")
	ok(not Reminder.Row(4).left:IsShown())
	ns.Craft.Cooldowns.Forget("Weaver")
	eq(Reminder.Show(), false)
end)

test("cooldown reminder: nothing within 8 hours, switched off, or a /reload: no window", function()
	local w, ns = load(
		nil,
		Saved({ cooldownReminder = true }, {
			["Player-1-0000DDDD"] = Alt("Farmer", "DRUID", { innovation = START + 9 * HOUR }),
		})
	)
	w:Advance(5)
	eq(ns.Craft.CooldownReminder.Frame(), nil, "nothing that close")
	w, ns = load(nil, Saved(nil))
	w:Advance(5)
	eq(ns.Craft.CooldownReminder.Frame(), nil, "off until switched on")
	w, ns = load({ reload = true }, Saved({ cooldownReminder = true }))
	w:Advance(5)
	eq(ns.Craft.CooldownReminder.Frame(), nil, "a /reload isn't a login")
end)

test("cooldown reminder: in a fight at login, it waits for the end", function()
	local w, ns = load(nil, Saved({ cooldownReminder = true }))
	w:EnterCombat()
	w:Advance(5)
	eq(ns.Craft.CooldownReminder.Frame(), nil, "not during the fight")
	w:LeaveCombat()
	local frame = ns.Craft.CooldownReminder.Frame()
	ok(frame:IsShown())
	frame:Hide()
	w:EnterCombat()
	w:LeaveCombat()
	ok(not frame:IsShown(), "once: the next fight's end doesn't bring it back")
end)

test("cooldown reminder: Countdown in chat and Reminder at login are on the Professions page, off", function()
	local w = load()
	local countdown = Option(w, "professions", "cooldownCountdown")
	local reminder = Option(w, "professions", "cooldownReminder")
	eq(countdown:GetValue(), false)
	eq(reminder:GetValue(), false)
	reminder:SetValue(true)
	eq(w.ns.Craft.Database.Get("cooldownReminder"), true)
end)
