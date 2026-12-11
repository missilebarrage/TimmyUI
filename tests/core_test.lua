-- Saved settings, messages and their defaults.

test("first load: defaults and the two combat messages, in the Default profile", function()
	local w, ns = load()
	local saved = w.env.TimmyUIDB
	eq(saved.schema, 4, "schema")
	eq(saved.defaultProfile, "Default")
	local db = saved.profiles.Default
	eq(db.hold, 3, "hold")
	eq(db.fade, 0.8, "fade")
	eq(db.fontSize, 20, "font size")
	eq(db.grow, "UP", "grow")
	eq(#db.rules, 2, "rules")
	eq(db.rules[1].event, "combatStart")
	eq(db.rules[1].text, "+Combat")
	eq(db.rules[2].event, "combatEnd")
	eq(db.rules[2].text, "-Combat")
	eq(saved.hold, nil, "the account keeps no settings of its own")
	eq(saved.rules, nil)
	eq(ns.db.hold, 3, "ns.db reads the profile's")
	eq(ns.db.rules, db.rules)
	eq(ns.db.bindItems, saved.bindItems, "and the account's data")
	ns.db.bindLog = 5
	eq(saved.bindLog, 5, "written to the account")
end)

test("saved values are checked: bad ones fall back, ranges clamp, steps round", function()
	local _, ns = load(nil, {
		hold = 99,
		fade = "slow",
		fontSize = 13.4,
		outline = "SHADOW",
		icons = false,
		grow = "DOWN",
		x = 12.6,
		y = 0 / 0,
		rules = {
			{ event = "buffGained", spells = { 10060, "x", 10060, -5, 1.5 }, text = "PI\nnow", color = "FFD200" },
			{ event = "nonsense" },
			"junk",
			{ event = "combatEnd", spells = { 1 }, enabled = false, color = "red" },
		},
	})
	local db = ns.db
	eq(db.hold, 10, "hold clamped")
	eq(db.fade, 0.8, "fade default")
	eq(db.fontSize, 13, "font size rounded")
	eq(db.outline, "OUTLINE", "outline default")
	eq(db.icons, false, "icons kept off")
	eq(db.grow, "DOWN", "grow kept")
	eq(db.x, 13, "x rounded")
	eq(db.y, -120, "y default")
	eq(#db.rules, 2, "bad rules dropped")
	same(db.rules[1].spells, { 10060 }, "spell IDs cleaned")
	eq(db.rules[1].text, "PI now", "line breaks removed")
	eq(db.rules[1].color, "ffd200", "colour lowercased")
	eq(db.rules[2].spells, nil, "combat messages have no spells")
	eq(db.rules[2].enabled, false, "enabled kept")
	eq(db.rules[2].color, nil, "bad colour dropped")
end)

test("settings: Set validates and announces changes once", function()
	local _, ns = load()
	local seen = {}
	ns.On("SETTING_CHANGED", function(key, value)
		seen[#seen + 1] = key .. "=" .. tostring(value)
	end)
	ok(ns.Set("hold", 2.26), "hold accepted")
	eq(ns.db.hold, 2.5, "rounded to the step")
	ok(not ns.Set("grow", "SIDEWAYS"), "bad choice refused")
	ok(ns.Set("hold", 2.5), "same value accepted")
	ok(ns.Set("icons", false), "false accepted")
	same(seen, { "hold=2.5", "icons=false" }, "notifications")
end)

test("spell ID lists parse from text and tables", function()
	local _, ns = load()
	same(ns.ParseSpellIDs("10060, 1459 1459;23028"), { 10060, 1459, 23028 })
	same(ns.ParseSpellIDs({ 5, "7", 0, 5 }), { 5, 7 })
	same(ns.ParseSpellIDs(nil), {})
	local many = {}
	for i = 1, 30 do
		many[i] = i
	end
	eq(#ns.ParseSpellIDs(many), 20, "capped")
end)

test("messages: add, update in place, remove", function()
	local _, ns = load()
	local changes = 0
	ns.On("RULES_CHANGED", function()
		changes = changes + 1
	end)
	local i = ns.AddRule({ event = "buffGained", spells = "10060", text = "PI'd!" })
	eq(i, 3, "index")
	local rule = ns.Rules()[3]
	ok(ns.UpdateRule(3, { text = "Power!", color = "00ff00" }), "updated")
	eq(ns.Rules()[3], rule, "same table kept")
	eq(rule.text, "Power!")
	eq(rule.color, "00ff00")
	ok(ns.UpdateRule(3, { color = false }), "colour cleared")
	eq(rule.color, nil)
	ok(not ns.UpdateRule(3, { event = "bogus" }), "bad event refused")
	eq(rule.event, "buffGained", "unchanged after a refused update")
	ok(ns.RemoveRule(1), "removed")
	eq(#ns.Rules(), 2)
	ok(not ns.RemoveRule(9), "missing index")
	eq(changes, 4, "change notifications")
	eq(ns.AddRule({ event = "bogus" }), nil, "invalid message not added")
end)

test("message text: own text, else +Spell / -Spell, colours by event", function()
	local _, ns = load()
	local gained = { event = "buffGained", spells = { 10060 }, text = "" }
	local expired = { event = "buffExpired", spells = { 1459, 10157 }, text = "" }
	local unknown = { event = "buffExpired", spells = { 999999 }, text = "" }
	eq(ns.RuleText(gained), "+Power Infusion")
	eq(ns.RuleText(expired), "-Arcane Intellect")
	eq(ns.RuleText(unknown), "-Spell 999999")
	eq(ns.RuleText({ event = "combatStart", text = "" }), "+Combat")
	local m = ns.MessageFor({ event = "buffGained", spells = { 10060 }, text = "PI", color = "ff0000" })
	eq(m.text, "PI")
	eq(m.r, 1)
	eq(m.g, 0)
	eq(m.icon, 135939, "icon of the first spell")
	eq(ns.MessageFor({ event = "combatStart", text = "x" }).icon, nil, "combat messages have no icon")
	eq(ns.RGBToHex(1, 0.5, 0), "ff8000")
end)

test("ActiveRules skips disabled messages and buff messages without spells", function()
	local _, ns = load()
	ns.AddRule({ event = "buffGained", spells = { 10060 } })
	ns.AddRule({ event = "buffGained", spells = {} })
	ns.AddRule({ event = "buffGained", spells = { 1126 }, enabled = false })
	eq(#ns.ActiveRules("buffGained"), 1)
	eq(#ns.ActiveRules("combatStart"), 1)
end)

test("events this client doesn't know are skipped quietly", function()
	local w = load({ unknownEvents = { "ADDON_RESTRICTION_STATE_CHANGED" } })
	eq(#w.errors, 0, "no errors")
end)

test("long messages are cut on a character boundary", function()
	local _, ns = load()
	eq(ns.Truncate("abcdef", 4), "abcd")
	eq(ns.Truncate("ab\195\169cd", 3), "ab", "é (2 bytes) not split")
	eq(ns.Truncate("ab\195\169cd", 4), "ab\195\169")
	eq(ns.Truncate("\226\130\172\226\130\172", 4), "\226\130\172", "€ (3 bytes) not split")
	local long = string.rep("\195\169", 300) -- 600 bytes
	ns.AddRule({ event = "combatStart", text = long })
	local saved = ns.Rules()[3].text
	eq(#saved, 400)
	eq(saved, string.rep("\195\169", 200))
end)

test("the removed instance log's saved runs and setting are cleared", function()
	local _, ns = load(nil, {
		instanceRuns = { { id = 1, name = "The Deadmines", started = 100 } },
		instanceRunNext = 5,
		keepInstanceLog = true,
		announceReset = false,
	})
	eq(ns.db.instanceRuns, nil)
	eq(ns.db.instanceRunNext, nil)
	eq(ns.db.keepInstanceLog, nil)
	eq(ns.db.announceReset, false, "other settings stay")
end)

test("the removed shop and flight map automation settings are cleared; quest automation stays", function()
	local _, ns = load(nil, {
		autoVendor = true,
		autoTaxi = false,
		questAccept = true,
		questComplete = false,
		questShare = true,
	})
	eq(ns.db.autoVendor, nil)
	eq(ns.db.autoTaxi, nil)
	eq(ns.db.questAccept, true, "auto accept is back")
	eq(ns.db.questComplete, false)
	eq(ns.db.questShare, true, "other settings stay")
end)

test("removed features: their settings and the loot filter's list leave the saved variables", function()
	local w, ns = load(nil, {
		lootFilter = true,
		lootFilterRolls = true,
		guildInvite = true,
		lootToast = true,
		lootFilterItems = { [248685] = "Waylaid Crate: Apprentice Curiosities" },
		lootFilterWords = { "Waylaid Crate" },
	})
	local db = w.env.TimmyUIDB
	for _, key in ipairs({ "lootFilter", "lootFilterRolls", "guildInvite", "lootToast" }) do
		eq(ns.db[key], nil, key)
		for name, profile in pairs(db.profiles) do
			eq(profile[key], nil, name .. " " .. key)
		end
	end
	eq(db.lootFilterItems, nil)
	eq(db.lootFilterWords, nil)
	ok(ns.LootFilter == nil and ns.GuildInvite == nil, "the parts are gone")
end)

test("removed auction sales on the minimap: its setting and the saved sales leave the saved variables", function()
	local w, ns = load(nil, {
		schema = 4,
		setupDone = true,
		profiles = { Default = { ahSales = true, mailSkipPlayers = true }, Alt = { ahSales = false } },
		auctionSales = {
			["Player-4372-00000001"] = { sales = { { at = 1, name = "Arcanist Boots", price = 90000 } }, auctions = {} },
		},
	})
	local db = w.env.TimmyUIDB
	eq(db.auctionSales, nil, "the sales")
	for name, profile in pairs(db.profiles) do
		eq(profile.ahSales, nil, name)
	end
	eq(ns.db.mailSkipPlayers, true, "the Mail page's other setting stays")
	ok(ns.AuctionSales == nil and ns.SalesIcon == nil, "the parts are gone")
end)

test("removed loot filter: a game auto loot key it never gave back comes back at login, once", function()
	-- The filter had set the key to none and remembered Shift (and Auto Loot on) when the game shut down.
	local w, ns = load({ autoLootKey = "NONE" }, { lootFilterYours = { key = "SHIFT", auto = true } })
	eq(w.modifiedClicks.AUTOLOOTTOGGLE, "SHIFT", "yours again")
	eq(w.cvars.autoLootDefault, true, "Auto Loot on again")
	eq(w.env.TimmyUIDB.lootFilterYours, nil, "forgotten")
	-- Nothing left over: your key stays as it is, even none.
	w = load({ autoLootKey = "NONE" })
	eq(w.modifiedClicks.AUTOLOOTTOGGLE, "NONE")
	eq(ns.leftoverAutoLoot, nil)
end)
