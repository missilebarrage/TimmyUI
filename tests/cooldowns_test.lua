-- Alerts > "Spell ready" and "Item ready" messages.

local EVOCATION, BLINK, FIREBALL = 12051, 1953, 10149
local MAJOR_HEALING, SUPERIOR_HEALING, TALISMAN, MANA_OIL = 13446, 3928, 18820, 20748

local function WithReady(options, spells, text)
	local w, ns = load(options)
	ns.AddRule({ event = "cooldownReady", spells = spells or { EVOCATION }, text = text or "" })
	return w, ns
end

test("cooldown ready: a message when the spell comes off cooldown", function()
	local w, ns = WithReady()
	w:Cast(EVOCATION, 480)
	same(ns.Cooldowns.Cooling(), { EVOCATION }, "watched")
	w:Advance(479)
	same(w:FeedTexts(), {}, "not before")
	w:Advance(1.2)
	same(w:FeedTexts(), { "Evocation ready" }, "the spell's name by default")
	same(ns.Cooldowns.Cooling(), {}, "no longer watched")
end)

test("cooldown ready: the global cooldown alone is no cooldown", function()
	local w, ns = WithReady(nil, { BLINK })
	w:Cast(FIREBALL) -- starts the global cooldown for every spell, Blink too
	same(ns.Cooldowns.Cooling(), {}, "not watched")
	w:Advance(3)
	same(w:FeedTexts(), {})
	w:Cast(BLINK, 15)
	w:Advance(15.2)
	same(w:FeedTexts(), { "Blink ready" })
end)

test("cooldown ready: in combat too: times are hidden, being on cooldown isn't", function()
	local w = WithReady(nil, nil, "Evo up!")
	w:EnterCombat()
	w:Cast(EVOCATION, 60)
	w:Advance(59.5)
	same(w:FeedTexts(), {}, "+Combat has long faded")
	w:Advance(0.7)
	same(w:FeedTexts(), { "Evo up!" }, "your own message")
end)

test("cooldown ready: a spell already on cooldown at login is watched", function()
	local w, ns = load({ cooldowns = { [EVOCATION] = 120 } }, {
		rules = { { event = "cooldownReady", spells = { EVOCATION }, text = "" } },
	})
	same(ns.Cooldowns.Cooling(), { EVOCATION })
	w:Advance(120.2)
	same(w:FeedTexts(), { "Evocation ready" })
end)

test("cooldown ready: a new message for a spell already on cooldown starts watching it", function()
	local w, ns = load()
	w:Cast(EVOCATION, 100)
	w:Advance(5)
	ns.AddRule({ event = "cooldownReady", spells = { EVOCATION }, text = "" })
	same(ns.Cooldowns.Cooling(), { EVOCATION })
	w:Advance(95.2)
	same(w:FeedTexts(), { "Evocation ready" })
end)

test("cooldown ready: switched off, or a spell the game doesn't know, says nothing", function()
	local w, ns = WithReady(nil, { EVOCATION, 99999 })
	ns.UpdateRule(#ns.Rules(), { enabled = false })
	w:Cast(EVOCATION, 10)
	w:Advance(11)
	same(w:FeedTexts(), {})
	ns.UpdateRule(#ns.Rules(), { enabled = true })
	w:Cast(EVOCATION, 10)
	same(ns.Cooldowns.Cooling(), { EVOCATION }, "unknown IDs aren't watched")
end)

test("cooldown ready: on the Messages page and with /grey add ready", function()
	local w, ns = load()
	w:Slash("add ready 12051 Evo up!")
	local rule = ns.Rules()[#ns.Rules()]
	eq(rule.event, "cooldownReady")
	same(rule.spells, { EVOCATION })
	eq(rule.text, "Evo up!")
	local message = ns.MessageFor({ event = "cooldownReady", spells = { EVOCATION }, text = "", enabled = true })
	eq(message.text, "Evocation ready")
	eq(message.icon, 136075, "the spell's icon")
	eq(ns.RuleColorHex(rule), "5ad8ff")
	local found = false
	for _, event in ipairs(ns.EVENTS) do
		found = found or event == "cooldownReady"
	end
	ok(found, "in the editor's list")
end)

------------------------------------------------------------------------------
-- Item ready

local function WithItem(options, items, text)
	local w, ns = load(options)
	ns.AddRule({ event = "itemReady", spells = items or { MAJOR_HEALING }, text = text or "" })
	return w, ns
end

local function Page(w)
	OpenTab(w, "alerts", "messages")
	return w.ns.MessagesPage.Page()
end

test("item ready: a message when the item comes off cooldown", function()
	local w, ns = WithItem()
	w:UseItem(MAJOR_HEALING, 120)
	same(ns.Cooldowns.Cooling("item"), { MAJOR_HEALING }, "watched")
	same(ns.Cooldowns.Cooling("spell"), {}, "apart from spells")
	w:Advance(119.5)
	same(w:FeedTexts(), {}, "not before")
	w:Advance(0.7)
	same(w:FeedTexts(), { "Major Healing Potion ready" }, "the item's name by default")
	same(ns.Cooldowns.Cooling("item"), {}, "no longer watched")
end)

test("item ready: in combat too: item cooldown times stay readable", function()
	local w = WithItem(nil, nil, "Pot up!")
	w:EnterCombat()
	w:UseItem(MAJOR_HEALING, 60)
	w:Advance(59.5)
	same(w:FeedTexts(), {})
	w:Advance(0.7)
	same(w:FeedTexts(), { "Pot up!" }, "your own message")
end)

test("item ready: a cooldown on hold counts once it has run", function()
	local w, ns = WithItem()
	w:UseItem(MAJOR_HEALING, 120, true)
	w:Advance(300)
	same(w:FeedTexts(), {}, "on hold: not ready")
	same(ns.Cooldowns.Cooling("item"), { MAJOR_HEALING })
	w:ReleaseItem(MAJOR_HEALING)
	w:Advance(119.5)
	same(w:FeedTexts(), {})
	w:Advance(0.7)
	same(w:FeedTexts(), { "Major Healing Potion ready" })
end)

test("item ready: a shared cooldown counts, one message for a row of several items", function()
	local w, ns = WithItem(nil, { MAJOR_HEALING, SUPERIOR_HEALING })
	w:UseItem(SUPERIOR_HEALING, 120) -- the potions' cooldown: Major Healing Potion's too
	same(ns.Cooldowns.Cooling("item"), { SUPERIOR_HEALING, MAJOR_HEALING })
	w:Advance(120.2)
	same(w:FeedTexts(), { "Major Healing Potion ready" }, "once, named after the first item")
end)

test("item ready: the global cooldown alone is no cooldown", function()
	local w, ns = WithItem(nil, { TALISMAN })
	w:Cast(FIREBALL) -- the talisman reads as on the global cooldown
	same(ns.Cooldowns.Cooling("item"), {}, "not watched")
	w:Advance(3)
	same(w:FeedTexts(), {})
	w:UseItem(TALISMAN, 90)
	w:Advance(90.2)
	same(w:FeedTexts(), { "Talisman of Ephemeral Power ready" })
end)

test("item ready: an item already on cooldown at login is watched", function()
	local w, ns = load({ itemCooldowns = { [MAJOR_HEALING] = 60 } }, {
		rules = { { event = "itemReady", spells = { MAJOR_HEALING }, text = "" } },
	})
	same(ns.Cooldowns.Cooling("item"), { MAJOR_HEALING })
	w:Advance(60.2)
	same(w:FeedTexts(), { "Major Healing Potion ready" })
end)

test("item ready: if the game hid item cooldowns, it waits instead of guessing", function()
	local w = WithItem()
	w:UseItem(MAJOR_HEALING, 30)
	w.itemCooldownsSecret = true
	w:Advance(40)
	same(w:FeedTexts(), {}, "can't tell: nothing")
	w.itemCooldownsSecret = false
	w:Advance(0.2)
	same(w:FeedTexts(), { "Major Healing Potion ready" })
end)

test("item ready: a name the game hasn't loaded yet is asked for once, then shown", function()
	local w, ns = WithItem(nil, { MANA_OIL })
	Page(w)
	local row = ns.MessagesPage.Rows()[3]
	eq(row.text.Instructions.text, "Default: Item 20748 ready", "until the name comes")
	same(w.itemRequests, { MANA_OIL }, "asked for")
	w:Advance(0.5)
	eq(row.text.Instructions.text, "Default: Brilliant Mana Oil ready", "the row follows")
	ns.MessagesPage.Refresh()
	same(w.itemRequests, { MANA_OIL }, "asked once")
	eq(ns.MessageFor(ns.Rules()[3]).text, "Brilliant Mana Oil ready")
end)

test("item ready: the editor: item names and icon, unknown IDs in red", function()
	local w, ns = WithItem(nil, { MAJOR_HEALING, 99999 })
	Page(w)
	local row = ns.MessagesPage.Rows()[3]
	eq(row.event:GetText(), "Item ready")
	ok(row.spells:IsShown(), "an ID box")
	eq(row.icon.texture, 100000 + MAJOR_HEALING, "the item's icon")
	eq(row.spells.textColor[2], 0.35, "99999: no such item")
	w.tooltip = {}
	row.spells.scripts.OnEnter(row.spells)
	same(w.tooltip[2], { "SetText", "Item IDs" })
	same(w.tooltip[3], { "AddDoubleLine", "13446", "Major Healing Potion", 1, 1, 1, 1, 0.82, 0 })
	same(w.tooltip[4], { "AddLine", "Unknown item ID: 99999", 1, 0.35, 0.35 })
	ns.UpdateRule(3, { spells = { MAJOR_HEALING } })
	eq(row.spells.textColor[2], 1, "all known")
	w:UseItem(MAJOR_HEALING, 5)
	same(ns.Cooldowns.Cooling("item"), { MAJOR_HEALING })
	ns.UpdateRule(3, { spells = { 99999 } })
	same(ns.Cooldowns.Cooling("item"), { MAJOR_HEALING }, "the old one runs out quietly")
	w:Advance(5.2)
	same(w:FeedTexts(), {}, "no message has it now")
end)

test("item ready: /grey add item, the event list, colour and the test preview", function()
	local w, ns = load()
	w:Slash("add item 13446 Pot up!")
	local rule = ns.Rules()[#ns.Rules()]
	eq(rule.event, "itemReady")
	same(rule.spells, { MAJOR_HEALING })
	eq(rule.text, "Pot up!")
	local message = ns.MessageFor({ event = "itemReady", spells = { MAJOR_HEALING }, text = "", enabled = true })
	eq(message.text, "Major Healing Potion ready")
	eq(message.icon, 100000 + MAJOR_HEALING, "the item's icon")
	eq(ns.RuleColorHex(rule), "c896ff")
	eq(ns.L.EVENT_itemReady, "Item ready")
	eq(ns.L.EVENT_cooldownReady, "Spell ready", "the spell one is called that now")
	local found = false
	for _, event in ipairs(ns.EVENTS) do
		found = found or event == "itemReady"
	end
	ok(found, "in the editor's list")
	ns.Feed.Test()
	local shown = false
	for _, text in ipairs(w:FeedTexts()) do
		shown = shown or text == "Pot up!"
	end
	ok(shown, "previewed by Test")
end)
