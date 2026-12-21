-- Loot > Remember bind confirmations.

local EYE = World.ItemLink(7686, "Ironspine's Eye")
local RIBCAGE = World.ItemLink(7688, "Ironspine's Ribcage")
local STONE = World.ItemLink(12843, "Corruptor's Scourgestone")

-- The line /grey status printed about bind confirmations.
local function StatusLine(w)
	for i = #w.printed, 1, -1 do
		if w.printed[i]:find("bind confirmations:", 1, true) then
			return w.printed[i]
		end
	end
	return ""
end

-- Okay on the first prompt for `item`, then the loot window closes.
local function ConfirmOnce(w, item, slot)
	w:Answer(w:LootBind(slot or 1, item), true)
	w:CloseLoot()
end

test("bind memory: on by default; Okay on the game's prompt is remembered, and chat says so", function()
	local w, ns = load()
	eq(ns.db.rememberBinds, true)
	local prompt = w:LootBind(1, EYE)
	ok(prompt.shown, "the first time, the game asks")
	same(w.confirmed, {}, "and waits for you")
	w:Answer(prompt, true)
	same(w.confirmed, { 1 }, "Okay loots it, as always")
	eq(ns.db.bindItems[7686], "Ironspine's Eye", "remembered")
	ok(w.printed[#w.printed]:find(EYE .. " won't ask again", 1, true), "chat says so")
	eq(ns.BindConfirm.Count(), 1)
end)

test("bind memory: the same item later: confirmed for you, the prompt closing as it opens", function()
	local w = load()
	ConfirmOnce(w, STONE)
	w.confirmed = {}
	local prompt = w:LootBind(3, STONE)
	ok(not prompt.shown, "no prompt on screen")
	same(w.confirmed, { 3 }, "looted")
	prompt = w:LootBind(2, RIBCAGE)
	ok(prompt.shown, "another item still asks")
	same(w.confirmed, { 3 })
end)

test("bind memory: works whether the prompt opens before or after addons hear the event", function()
	local w = load({ promptFirst = true })
	ConfirmOnce(w, STONE)
	w.confirmed = {}
	local prompt = w:LootBind(2, STONE)
	ok(not prompt.shown, "closed")
	same(w.confirmed, { 2 }, "looted once")
	w:Advance(0.1)
	same(w.confirmed, { 2 })
end)

test("bind memory: works when the prompt opens out of sight of addon hooks", function()
	local w, ns = load({ unhookedPrompt = true })
	ConfirmOnce(w, STONE)
	eq(ns.db.bindItems[12843], "Corruptor's Scourgestone", "the event alone is enough to remember")
	w.confirmed = {}
	local prompt = w:LootBind(2, STONE)
	w:Advance(0.05) -- closed on the next frame
	ok(not prompt.shown, "closed")
	same(w.confirmed, { 2 })
end)

test("bind memory: an item the game gives no link for is remembered by name", function()
	local w, ns = load()
	ConfirmOnce(w, { name = "Corruptor's Scourgestone" })
	eq(ns.db.bindItems["Corruptor's Scourgestone"], true)
	w.confirmed = {}
	ok(not w:LootBind(1, STONE).shown, "a later loot with a link matches the name too")
	same(w.confirmed, { 1 })
end)

test("bind memory: Cancel keeps asking", function()
	local w, ns = load()
	w:Answer(w:LootBind(1, EYE), false)
	w:CloseLoot()
	eq(ns.BindConfirm.Count(), 0)
	local prompt = w:LootBind(1, EYE)
	ok(prompt.shown, "asks again")
	same(w.confirmed, {})
end)

test("bind memory: when the game refuses to confirm for an addon, the prompt stays for you", function()
	local w = load()
	ConfirmOnce(w, STONE)
	w.confirmed = {}
	w.confirmRefused = true
	local prompt = w:LootBind(1, STONE)
	same(w.confirmed, {})
	ok(prompt.shown, "the prompt stays")
	ok(w.printed[#w.printed]:find("didn't let Grey Tools confirm", 1, true), "you are told")
	w:Slash("status")
	ok(StatusLine(w):find("confirming failed", 1, true), "/grey status tells")
	w:Answer(prompt, true)
	same(w.confirmed, { 1 }, "your own Okay still loots it")
	w:CloseLoot()
	local count = #w.printed
	ok(w:LootBind(1, STONE).shown, "for the rest of the session, items ask")
	eq(#w.printed, count, "without trying (or saying it) again")
end)

test("bind memory: switched off, every item asks and nothing is remembered", function()
	local w, ns = load(nil, { rememberBinds = false, bindItems = { [7686] = "Ironspine's Eye" } })
	ok(w:LootBind(1, EYE).shown, "a remembered item asks too")
	w:Answer(w:LootBind(2, RIBCAGE), true)
	eq(ns.db.bindItems[7688], nil, "not remembered")
	same(w.confirmed, { 2 })
	w:CloseLoot()
	ns.Set("rememberBinds", true)
	ok(not w:LootBind(1, EYE).shown, "what was remembered counts again once on")
end)

test("bind memory: other prompts and slots without an item are left alone", function()
	local w, ns = load(nil, { bindItems = { [7686] = true } })
	w.env.StaticPopupDialogs.OTHER = { OnAccept = function() end }
	w.lootSlots[1] = EYE
	local other = w.env.StaticPopup_Show("OTHER", nil, nil, 1)
	ok(other.shown, "not a bind prompt")
	same(w.confirmed, {})
	w.lootSlots[1] = nil
	local money = w:LootBind(4, nil)
	ok(money.shown)
	w:Answer(money, true)
	eq(ns.BindConfirm.Count(), 1, "nothing to remember")
	eq(#w.errors, 0)
end)

test("bind memory: the Loot page has the switch and Forget all; /grey status reports", function()
	local w, ns = load(nil, { bindItems = { [7686] = "Ironspine's Eye", [7688] = "Ironspine's Ribcage" } })
	w:Slash("status")
	ok(StatusLine(w):find("2 items remembered; last prompt: none yet", 1, true), StatusLine(w))
	eq(Option(w, "loot", "rememberBinds").kind, "toggle")
	PageButton(w, "loot", "Forget all"):Click()
	ok(w.printed[#w.printed]:find("Forgot 2 remembered items", 1, true), "says how many")
	eq(ns.BindConfirm.Count(), 0)
	ok(w:LootBind(1, EYE).shown, "asks again")
end)

test("bind memory: saved items are checked as the addon loads", function()
	local _, ns = load(nil, {
		bindItems = {
			[7686] = "Ironspine's Eye",
			[7688] = true,
			["Corruptor's Scourgestone"] = true,
			[0] = true,
			x = 5,
			[12.5] = true,
			[99] = "",
		},
	})
	local keys = {}
	for key in pairs(ns.db.bindItems) do
		keys[#keys + 1] = tostring(key)
	end
	table.sort(keys)
	same(keys, { "7686", "7688", "Corruptor's Scourgestone" })
end)

-- Group loot: the prompt when you roll Need or Greed on a bind-on-pickup item.

local NEED, GREED, DISENCHANT = 1, 2, 3

test("bind memory (rolls): Okay on the roll prompt is remembered; the next roll on it doesn't ask", function()
	local w, ns = load()
	local prompt = w:RollBind(41, NEED, STONE)
	ok(prompt.shown, "the first time, the game asks")
	same(w.rollsConfirmed, {}, "and waits for you")
	w:Answer(prompt, true)
	same(w.rollsConfirmed, { "41:1" }, "Okay rolls Need, as always")
	eq(ns.db.bindItems[12843], "Corruptor's Scourgestone", "remembered")
	ok(w.printed[#w.printed]:find(STONE .. " won't ask again", 1, true), "chat says so")
	w.rollsConfirmed = {}
	prompt = w:RollBind(42, GREED, STONE)
	ok(not prompt.shown, "no prompt on screen")
	same(w.rollsConfirmed, { "42:2" }, "your Greed goes through")
	ok(w:RollBind(43, NEED, EYE).shown, "another item still asks")
end)

test("bind memory (rolls): works whether the prompt opens before or after addons hear the event", function()
	local w = load({ promptFirst = true }, { bindItems = { [12843] = "Corruptor's Scourgestone" } })
	local prompt = w:RollBind(7, NEED, STONE)
	ok(not prompt.shown, "closed")
	same(w.rollsConfirmed, { "7:1" }, "confirmed once")
	w:Advance(0.1)
	same(w.rollsConfirmed, { "7:1" })
end)

test("bind memory (rolls): a Disenchant roll always asks and is never remembered", function()
	local w, ns = load(nil, { bindItems = { [12843] = "Corruptor's Scourgestone" } })
	local prompt = w:RollBind(9, DISENCHANT, STONE)
	ok(prompt.shown, "winning it destroys the item: your call")
	same(w.rollsConfirmed, {})
	w:Answer(w:RollBind(10, DISENCHANT, EYE), true)
	eq(ns.db.bindItems[7686], nil, "Okay on a Disenchant roll isn't remembered")
end)

test("bind memory: one memory for looting and rolling", function()
	local w = load()
	w:Answer(w:RollBind(5, GREED, STONE), true)
	ok(not w:LootBind(1, STONE).shown, "remembered from a roll: looting it yourself doesn't ask")
	same(w.confirmed, { 1 })
	ConfirmOnce(w, EYE, 2)
	ok(not w:RollBind(6, NEED, EYE).shown, "remembered from looting: rolling on it doesn't ask")
end)

test("bind memory: a trace left by an earlier test build is cleared", function()
	local _, ns = load(nil, { bindLog = { "12:25:21 init" } })
	eq(ns.db.bindLog, nil)
end)
