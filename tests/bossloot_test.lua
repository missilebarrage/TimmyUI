-- Loot > Boss loot reminder (Loot/BossLoot.lua): the bosses with something left for you, named on screen.
local STRATHOLME = { name = "Stratholme", type = "party", map = 329 }
local HYJAL = { name = "Hyjal Summit", type = "raid", map = 2981 }
local BARROW = { name = "The Barrow Deeps", type = "raid", map = 3052 }
local DEPTHS = { name = "Blackrock Depths", type = "party", map = 230 }
local BARON, KATHRIS, MAVE, SONYA = 10440, 250077, 250085, 259912
local GHOUL = 10405 -- trash
local CACHE = 651023 -- Sonya Darkhallow's chest
local SIGNET, STAFF, HELM = 278981, 278229, 11623 -- Sonya's, Kathris', any
local PING = 567416
local PREFIX = "|cff4fb3ffGrey Tools|r: "

-- A GUID as the game writes it: creature (or `kind`) `id` in copy `copy` (7) of the instance.
local function Guid(id, spawn, kind, copy)
	return ("%s-0-3726-2981-%s-%d-%s"):format(kind or "Creature", copy or "7", id, spawn or "00004B1F7E")
end

local BODY = Guid(BARON)

-- Through a loading screen into `instance`, or (none) out into the world.
local function Go(w, instance)
	w:Fire("PLAYER_LEAVING_WORLD")
	w:Zone(instance)
end

-- The reminder on, in `instance` (Stratholme unless given; false: outside). The world before it had no errors (the
-- runner looks at a test's last one only).
local before
local function On(instance, options, sv)
	eq(before and before.errors[1], nil, "an addon error")
	local w, ns = load(options, sv)
	before = w
	ns.Set("bossLoot", true)
	if instance ~= false then
		Go(w, instance or STRATHOLME)
	end
	w.soundFiles, w.printed = {}, {}
	return w, ns
end

-- The lines on screen, without colours.
local function Lines(w)
	local out = {}
	for index, text in ipairs((w.ns.BossLoot.Shown())) do
		out[index] = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	end
	return out
end

-- You loot everything on `guid`, but for the last `left` items.
local function Loot(w, guid, left)
	w:OpenLoot({ { HELM, source = guid }, { STAFF, source = guid }, { SIGNET, source = guid } })
	for slot = 1, 3 - (left or 0) do
		w:TakeLoot(slot)
	end
	w:CloseLoot()
end

test("boss loot: off by default; a wizard feature and a switch on the Loot page", function()
	local w, ns = load()
	eq(ns.db.bossLoot, false)
	Go(w, STRATHOLME)
	w:Corpse(BODY, true)
	w:EndFight(484, "Baron Rivendare", { { BARON, "Baron Rivendare" } })
	w:Advance(40)
	same(Lines(w), {})
	Option(w, "loot", "bossLoot"):SetValue(true)
	eq(ns.db.bossLoot, true)
	-- Switched on inside: from the next boss on.
	w:Corpse(BODY, true)
	same(Lines(w), { "Loot: Baron Rivendare" })
	Option(w, "loot", "bossLoot"):SetValue(false)
	same(Lines(w), {})
end)

test("boss loot: a boss with something for you is named from its death until you have looted it", function()
	local w = On()
	w:EnterCombat()
	w:Corpse(BODY, true)
	same(Lines(w), { "Loot: Baron Rivendare" }, "in combat too")
	w:EndFight(484, "Baron Rivendare", { { BARON, "Baron Rivendare" } })
	w:LeaveCombat()
	w:Advance(10)
	same(Lines(w), { "Loot: Baron Rivendare" }, "once")
	Loot(w, BODY)
	same(Lines(w), {})
	w:Corpse(BODY, false)
	w:Advance(60)
	same(Lines(w), {})
	eq(#w.soundFiles, 0)
end)

test("boss loot: nothing for you, trash, a lost fight, a battleground, outside: nobody is named", function()
	local w = On()
	w:Corpse(BODY, false)
	w:Corpse(Guid(GHOUL), true)
	w:Corpse(Guid(3864), true) -- a Fel Steed: trash with a drop of its own
	w:Fire("UNIT_LOOT", nil, true)
	w:Fire("UNIT_LOOT", World.SECRET, true)
	w:Fire("UNIT_LOOT", BODY, World.SECRET)
	w.secretValues = { [BODY] = true }
	w:Corpse(BODY, true)
	same(Lines(w), {}, "what the game hides")
	w.secretValues = nil
	w:Corpse(BODY, false)
	w:Corpse(Guid(BARON, "9", "Pet"), true)
	w:EndFight(484, "Baron Rivendare", { { BARON, "Baron Rivendare" } })
	w:Advance(6)
	same(Lines(w), {}, "the Baron has nothing for you")
	w:EndFight(476, "Malor the Zealous", { { 11032, "Malor the Zealous" } }, true)
	w:Corpse(Guid(GHOUL, "1"), true)
	w:Advance(6)
	same(Lines(w), {}, "lost")
	for _, place in ipairs({ { name = "Alterac Valley", type = "pvp", map = 30 }, false }) do
		Go(w, place or nil)
		w:Corpse(BODY, true)
		same(Lines(w), {})
	end
	w = On(false)
	w:Corpse(BODY, true)
	w:EndFight(484, "Baron Rivendare", {})
	Loot(w, BODY)
	same(Lines(w), {}, "in no instance since logging in")
	-- A boss that is a vehicle is one all the same.
	w = On()
	w:Corpse(Guid(BARON, "9", "Vehicle"), true)
	eq(#Lines(w), 1)
end)

test("boss loot: someone else took it, or the rolls did: the game says nothing is left for you", function()
	local w = On()
	w:Corpse(BODY, true)
	w:Corpse(BODY, false)
	same(Lines(w), {})
	w:Corpse(BODY, true)
	same(Lines(w), { "Loot: Baron Rivendare" }, "everyone passed on an item: it is there for anyone")
	-- The game has only lost sight of the corpse: you ran off.
	w.corpses[BODY] = nil
	w:Fire("UNIT_LOOT", BODY, false)
	same(Lines(w), { "Loot: Baron Rivendare" })
	-- A client that can't be asked: its word is all there is.
	w = On(nil, { noCorpses = true })
	w:Corpse(BODY, true)
	same(Lines(w), { "Loot: Baron Rivendare" })
	w:Corpse(BODY, false)
	same(Lines(w), {})
end)

test("boss loot: what you left on it is counted, until it is gone", function()
	local w = On()
	w:Corpse(BODY, true)
	Loot(w, BODY, 2)
	same(Lines(w), { "Loot: Baron Rivendare (2 left)" }, "your bags were full")
	w:Advance(3)
	same(Lines(w), { "Loot: Baron Rivendare (2 left)" })
	Loot(w, BODY, 1)
	same(Lines(w), { "Loot: Baron Rivendare (1 left)" })
	w.corpses[BODY] = false
	w:Advance(3)
	same(Lines(w), {}, "asked a moment later: nothing there any more")
	w:Corpse(BODY, true)
	w:OpenLoot({ { HELM, source = BODY } })
	w:CloseLoot()
	same(Lines(w), { "Loot: Baron Rivendare (1 left)" }, "opened and shut again")
	Loot(w, Guid(GHOUL))
	same(Lines(w), { "Loot: Baron Rivendare (1 left)" }, "something else looted")
	-- A lockbox's window isn't a corpse's.
	w:OpenLoot({ { HELM, source = BODY } })
	w:Fire("LOOT_OPENED", false, true)
	w:TakeLoot(1)
	w:CloseLoot()
	same(Lines(w), { "Loot: Baron Rivendare (1 left)" })
end)

test("boss loot: an addon that loots before the window shows counts as you", function()
	local w = On()
	w:Corpse(BODY, true)
	w:Corpse(Guid(BARON, "2"), true)
	eq(#Lines(w), 2)
	w.lootSlots, w.lootSources = { w:ItemLinkOf(HELM) }, { BODY }
	w:Fire("LOOT_READY", true)
	w:TakeLoot(1)
	w:Fire("LOOT_OPENED", true, false)
	w:CloseLoot()
	same(Lines(w), { "Loot: Baron Rivendare" }, "the other one is still there")
end)

test(
	"boss loot: what others roll for or the master looter gives out isn't left for you; for the master looter it is",
	function()
		local w, ns = On(HYJAL)
		local body = Guid(KATHRIS)
		local function Open()
			w:OpenLoot({ { HELM, source = body }, { STAFF, source = body, locked = true } })
			w:TakeLoot(1)
			w:CloseLoot()
		end
		w:Corpse(body, true)
		same(Lines(w), { "Loot: Kathris the Haunted" })
		Open()
		same(Lines(w), {}, "the staff isn't yours to take")
		w:Corpse(body, true)
		same(Lines(w), {}, "the game goes on about the staff")
		w:Corpse(body, false)
		w:Corpse(body, true)
		same(Lines(w), { "Loot: Kathris the Haunted" }, "something new")
		-- As the master looter.
		w:SetGroup("raid", { { name = "Wren" } })
		w:SetMasterLoot(w.playerGUID)
		ok(ns.LootSession.IsMasterLooter())
		Open()
		same(Lines(w), { "Loot: Kathris the Haunted (1 left)" })
	end
)

test("boss loot: a fight's creatures, whatever the data knows, by their names", function()
	local w = On(HYJAL)
	local mave, starsong = Guid(MAVE), Guid(250082, "2")
	w:Corpse(Guid(250083, "3"), true)
	w:Advance(1)
	w:Corpse(mave, true)
	same(Lines(w), {}, "no one knows her yet")
	w:EndFight(3347, "Council of Thorns", { { MAVE, "Mave Whisperwind" }, { 250082, "Lady Starsong" }, { 250083 } })
	same(Lines(w), { "Loot: Council of Thorns", "Loot: Mave Whisperwind" }, "as they fell")
	w.corpseNames[starsong] = "Dame Etoile"
	w:Corpse(starsong, true)
	eq(Lines(w)[3], "Loot: Dame Etoile", "in the game's own words when it tells")
	w:Advance(10)
	eq(#Lines(w), 3)
	-- A fight whose name the game keeps to itself.
	w = On()
	w:Corpse(Guid(GHOUL), true)
	w:EndFight(999, World.SECRET, { { GHOUL } })
	same(Lines(w), { "Loot: a boss" })
end)

test("boss loot: a corpse neither the fight nor the data knows is the boss's when it came with its end", function()
	local w = On()
	w:Corpse(Guid(GHOUL, "1"), true)
	w:Advance(10)
	w:Corpse(Guid(GHOUL, "2"), true)
	w:Advance(1)
	w:EndFight(999, "Some Boss", {})
	w:Advance(2)
	w:Corpse(Guid(GHOUL, "3"), true)
	w:Corpse(Guid(GHOUL, "4"), true)
	w:Corpse(Guid(GHOUL, "4"), false)
	same(Lines(w), {}, "not yet: its own may still come")
	w:Advance(4)
	same(Lines(w), { "Loot: Some Boss", "Loot: Some Boss" }, "2 and 3")
	w:Corpse(Guid(GHOUL, "5"), true)
	eq(#Lines(w), 2, "too late to be its")
	-- The boss's own corpse told of: the others aren't.
	w = On()
	w:Corpse(BODY, true)
	w:Corpse(Guid(GHOUL), true)
	w:EndFight(484, "Baron Rivendare", {})
	w:Advance(6)
	same(Lines(w), { "Loot: Baron Rivendare" })
	-- Left within those seconds: nothing in the next instance.
	w = On()
	w:Corpse(Guid(GHOUL), true)
	w:EndFight(999, "Some Boss", {})
	Go(w, DEPTHS)
	w:Advance(6)
	same(Lines(w), {})
end)

test("boss loot: loot in a chest: named until it is opened", function()
	local w = On(BARROW)
	w:EndFight(3490, "Sonya Darkhallow", { { SONYA, "Sonya Darkhallow" } })
	same(Lines(w), { "Loot: Cache of the Warden" })
	w:Advance(6)
	Loot(w, Guid(665113, nil, "GameObject"))
	Loot(w, Guid(CACHE)) -- a creature with the chest's number
	same(Lines(w), { "Loot: Cache of the Warden" }, "another chest")
	local chest = Guid(CACHE, nil, "GameObject")
	Loot(w, chest, 1)
	same(Lines(w), { "Loot: Cache of the Warden (1 left)" })
	w:Fire("CHAT_MSG_LOOT", "You receive loot: " .. w:ItemLinkOf(SIGNET) .. ".")
	same(Lines(w), { "Loot: Cache of the Warden (1 left)" }, "your own loot from it")
	Loot(w, chest)
	same(Lines(w), {})
end)

test("boss loot: a chest someone else opened: an item of its goes to someone, or up for rolls", function()
	local w = On(BARROW)
	local signet, staff = w:ItemLinkOf(SIGNET), w:ItemLinkOf(STAFF)
	w:EndFight(3490, "Sonya Darkhallow", {})
	w:Fire("CHAT_MSG_LOOT", "Wren receives loot: " .. staff .. ".")
	w:Fire("CHAT_MSG_LOOT", World.SECRET)
	w:Fire("CHAT_MSG_LOOT", "Wren creates something.")
	eq(#Lines(w), 1, "Kathris' staff")
	-- While you have it open, the lines are about what you take.
	w:OpenLoot({
		{ SIGNET, source = Guid(CACHE, nil, "GameObject") },
		{ STAFF, source = Guid(CACHE, nil, "GameObject") },
	})
	w:Fire("CHAT_MSG_LOOT", "You receive loot: " .. signet .. ".")
	eq(#Lines(w), 1)
	w:TakeLoot(1)
	w:CloseLoot()
	same(Lines(w), { "Loot: Cache of the Warden (1 left)" })
	w = On(BARROW)
	w:EndFight(3490, "Sonya Darkhallow", {})
	w:Fire("CHAT_MSG_LOOT", "Wren receives loot: " .. signet .. ".")
	same(Lines(w), {})
	-- The Seven's: its items are under the chest itself in the data. A roll.
	w = On(DEPTHS)
	w:EndFight(243, "The Seven", {})
	same(Lines(w), { "Loot: Chest of The Seven" })
	w.rolls = { [5] = "|cff0070dd|Hitem:11923::::::::60:::::|h[The Hammer of Grace]|h|r" }
	w:Fire("START_LOOT_ROLL", 5, 60000)
	same(Lines(w), {})
end)

test("boss loot: every chest fight has a chest, and its items are known", function()
	local _, ns = load()
	-- Each fight's encounter, and an item of its chest.
	for id, chest in pairs({
		[243] = { 169243, 11923 },
		[368] = { 179564, 18499 },
		[2791] = { 161495, 22254 },
		[3348] = { 673725, 278395 },
		[3487] = { 665113, 278941 },
		[3490] = { CACHE, SIGNET },
		[3758] = { 181074, 22317 },
		[3760] = { 181083, 22329 },
	}) do
		local w = On(HYJAL)
		w:EndFight(id, "A fight", {})
		eq(#Lines(w), 1, id)
		Loot(w, Guid(chest[1], nil, "GameObject"))
		same(Lines(w), {}, "fight " .. id .. "'s chest opened")
		w:EndFight(id, "A fight", {})
		w:Fire("CHAT_MSG_LOOT", ("Wren receives loot: |Hitem:%d:|h[It]|h."):format(chest[2]))
		same(Lines(w), {}, "fight " .. id .. ", item " .. chest[2])
	end
	ok(next(ns.BisSources.Bosses(3052)))
end)

test("boss loot: a client that tells of no corpse: a boss is named until something of its is looted", function()
	local w = On(nil, { noCorpses = true })
	w:EndFight(484, "Baron Rivendare", { { BARON, "Baron Rivendare" } })
	w:Advance(4)
	same(Lines(w), {})
	w:Advance(2)
	same(Lines(w), { "Loot: Baron Rivendare" })
	Loot(w, Guid(GHOUL))
	eq(#Lines(w), 1, "trash")
	Loot(w, BODY)
	same(Lines(w), {})
	w:EndFight(999, "Some Boss", { { GHOUL, "Some Ghoul" } })
	w:Advance(6)
	Loot(w, Guid(GHOUL, nil, "GameObject"))
	eq(#Lines(w), 1, "no corpse")
	Loot(w, Guid(GHOUL))
	same(Lines(w), {}, "known from the fight alone")
	-- Nor what a loot window is on: the last one named.
	w.noLootSources = true
	w:EndFight(483, "Ramstein the Gorger", {})
	w:Advance(6)
	w:EndFight(484, "Baron Rivendare", {})
	w:Advance(6)
	w:OpenLoot({})
	w:CloseLoot()
	eq(#Lines(w), 2, "an empty window")
	Loot(w, nil, 1)
	same(Lines(w), { "Loot: Ramstein the Gorger", "Loot: Baron Rivendare (1 left)" })
	w.env.GetLootSourceInfo = nil
	Loot(w)
	same(Lines(w), { "Loot: Ramstein the Gorger" })
	-- One word from it, and it is trusted.
	w:Corpse(Guid(GHOUL), false)
	w:EndFight(484, "Baron Rivendare", {})
	w:Advance(6)
	eq(#Lines(w), 1)
end)

test("boss loot: the sound: 30 seconds after the kill, and as a later fight ends, a minute apart", function()
	local w, ns = On()
	eq(ns.db.bossLootSound, "game:" .. PING)
	w:Corpse(BODY, true)
	w:Advance(29)
	eq(#w.soundFiles, 0)
	w:Advance(2)
	same(w.soundFiles[1], { PING, "Master" })
	eq(#w.soundFiles, 1)
	w:EnterCombat()
	w:LeaveCombat()
	eq(#w.soundFiles, 1, "a moment ago")
	w:Advance(60)
	eq(#w.soundFiles, 1, "not by itself")
	w:EnterCombat()
	w:LeaveCombat()
	eq(#w.soundFiles, 2, "another fight later")
	-- Moving on at once: after that fight.
	w = On()
	w:Corpse(BODY, true)
	w:EnterCombat()
	w:Advance(50)
	eq(#w.soundFiles, 0, "not during it")
	w:LeaveCombat()
	eq(#w.soundFiles, 1)
	-- The boss's own fight ending isn't moving on; looted in time: none at all.
	w = On()
	w:EnterCombat()
	w:Corpse(BODY, true)
	w:Advance(5)
	w:LeaveCombat()
	Loot(w, BODY)
	w:Advance(60)
	eq(#w.soundFiles, 0)
	w, ns = On()
	ns.Set("bossLootSound", "none")
	w:Corpse(BODY, true)
	w:Advance(40)
	eq(#w.soundFiles, 0)
	-- Out of the instance by then: the sound as you left was the last.
	w = On()
	w:Corpse(BODY, true)
	Go(w, nil)
	eq(#w.soundFiles, 1)
	w:Advance(40)
	w:EnterCombat()
	w:LeaveCombat()
	eq(#w.soundFiles, 1)
end)

test("boss loot: leaving says what you left behind; back within the hour it is named again", function()
	local w = On()
	w:Corpse(BODY, true)
	w:Corpse(Guid(10439, "2"), true)
	w:Advance(4000, 10) -- the hour counts from when you leave
	w.soundFiles, w.printed = {}, {}
	Go(w, nil)
	same(w.printed, { PREFIX .. "You left loot behind in Stratholme: Baron Rivendare, Ramstein the Gorger." })
	same(Lines(w), { "Left behind: Baron Rivendare", "Left behind: Ramstein the Gorger" })
	eq(#w.soundFiles, 1)
	w:Advance(61)
	same(Lines(w), {})
	w.printed = {}
	Go(w, STRATHOLME)
	same(Lines(w), { "Loot: Baron Rivendare", "Loot: Ramstein the Gorger" })
	Loot(w, BODY)
	Loot(w, Guid(10439, "2"))
	Go(w, nil)
	same(w.printed, {}, "all looted")
	-- An hour later it is gone; another instance has nothing of it.
	w = On()
	w:Corpse(BODY, true)
	Go(w, DEPTHS)
	eq(#w.printed, 1, "straight into another instance")
	same(Lines(w), {})
	w = On()
	w:Corpse(BODY, true)
	Go(w, nil)
	w:Advance(3601, 10)
	Go(w, STRATHOLME)
	same(Lines(w), {})
end)

test("boss loot: a ghost comes back for it; one who doesn't is told once alive", function()
	local w = On()
	w:Corpse(BODY, true)
	w.ghost = true
	Go(w, nil)
	same(w.printed, {})
	same(Lines(w), {})
	Go(w, STRATHOLME)
	w.ghost = false
	w:Fire("PLAYER_UNGHOST")
	same(w.printed, {})
	same(Lines(w), { "Loot: Baron Rivendare" })
	w.ghost = true
	Go(w, nil)
	w:Fire("PLAYER_ALIVE") -- released: a ghost
	same(w.printed, {})
	w.ghost = false
	w:Fire("PLAYER_UNGHOST")
	eq(#w.printed, 1)
	same(Lines(w), { "Left behind: Baron Rivendare" })
	w:Fire("PLAYER_ALIVE")
	eq(#w.printed, 1, "once")
end)

test("boss loot: a reset instance has nothing of it left", function()
	local w = On()
	w:Corpse(BODY, true)
	Go(w, nil)
	w:Fire("CHAT_MSG_SYSTEM", "The Deadmines has been reset.")
	w:Fire("CHAT_MSG_SYSTEM", World.SECRET)
	Go(w, STRATHOLME)
	eq(#Lines(w), 1)
	Go(w, nil)
	w:Fire("CHAT_MSG_SYSTEM", "Stratholme has been reset.")
	same(Lines(w), {}, "nor behind you")
	eq(next(w.env.TimmyUIDB.bossLootLeft), nil)
	Go(w, STRATHOLME)
	same(Lines(w), {})
	w:Corpse(Guid(BARON, "new", nil, "9"), true)
	w:EndFight(484, "Baron Rivendare", { { BARON, "Baron Rivendare" } })
	eq(#Lines(w), 1, "this run's Baron, not the last one's")
	Loot(w, Guid(BARON, "new", nil, "9"))
	-- Reset by someone else: the first corpse there tells (the number in its GUID).
	w:Corpse(BODY, true)
	Go(w, nil)
	Go(w, STRATHOLME)
	w:Corpse(Guid(GHOUL), false)
	eq(#Lines(w), 1, "the same one")
	Go(w, nil)
	Go(w, STRATHOLME)
	w:Corpse(Guid(GHOUL, nil, nil, "8"), false)
	same(Lines(w), {}, "a new one")
	w:Corpse(Guid(BARON, "new", nil, "8"), true)
	w:EndFight(484, "Baron Rivendare", { { BARON, "Baron Rivendare" } })
	eq(#Lines(w), 1)
end)

test("boss loot: a /reload keeps what is left and what you hid; bad saved data goes", function()
	local w = On(BARROW)
	w:Corpse(Guid(SONYA), true)
	w:EndFight(3490, "Sonya Darkhallow", {})
	w:Corpse(Guid(259913, "2"), true)
	Loot(w, Guid(SONYA), 1)
	local _, rows = w.ns.BossLoot.Shown()
	eq(#rows, 3)
	rows[3]:Click()
	eq(#Lines(w), 2)
	-- Long after the last kill, but you're still in there.
	w:Advance(5000, 10)
	w:Fire("PLAYER_LEAVING_WORLD")
	local db = w.env.TimmyUIDB
	local w2 = load({ reload = true, now = w.now + 60 }, db)
	w2.instance = BARROW
	w2:Fire("PLAYER_ENTERING_WORLD", false, true)
	same(Lines(w2), { "Loot: Sonya Darkhallow (1 left)", "Loot: Cache of the Warden" })
	w2:Corpse(Guid(259913, "2"), true)
	eq(#Lines(w2), 2, "hidden for good")
	w2:Fire("CHAT_MSG_LOOT", "Wren receives loot: " .. w2:ItemLinkOf(SIGNET) .. ".")
	same(Lines(w2), { "Loot: Sonya Darkhallow (1 left)" }, "the chest was opened")
	eq(#w2.errors, 0)
	-- Logged out in there, and back in a new copy of it.
	w2:Fire("PLAYER_LEAVING_WORLD")
	local w4 = load({ reload = true, now = w2.now + 60 }, World.Deserialize(World.Serialize(db)))
	w4.instance = BARROW
	w4:Fire("PLAYER_ENTERING_WORLD", true, false)
	eq(#Lines(w4), 1)
	w4:Corpse(Guid(GHOUL, nil, nil, "8"), true)
	eq(#Lines(w4), 0)
	w2:Fire("PLAYER_LEAVING_WORLD")
	local w3 = load({ reload = true, now = w2.now + 3601 }, db)
	w3.instance = BARROW
	w3:Fire("PLAYER_ENTERING_WORLD", true, false)
	same(Lines(w3), {}, "logged in again the next day")
	db.bossLootLeft = {
		[1] = {},
		["Player-1"] = "x",
		["Player-2"] = {
			map = 1,
			at = w.env.time(),
			entries = { 5, { key = 1 }, { key = "a", name = "b", at = "x" } },
			hidden = { 7, a = 1 },
		},
		["Player-3"] = { map = 1, at = 5, entries = {} },
	}
	load({ reload = true }, db)
	local kept = db.bossLootLeft
	eq(kept["Player-1"], nil)
	eq(kept["Player-3"], nil, "long ago")
	eq(#kept["Player-2"].entries, 1)
	eq(kept["Player-2"].entries[1].at, kept["Player-2"].at)
	same(kept["Player-2"].hidden, { a = true })
end)

test("boss loot: a click hides a name for good; the list stops at five lines", function()
	local w, ns = On()
	w:Corpse(BODY, true)
	local _, rows = ns.BossLoot.Shown()
	w.tooltip = {}
	w:Hover(rows[1])
	eq(w.tooltip[2][2], "Baron Rivendare")
	eq(w.tooltip[3][2], ns.L.BOSS_LOOT_HIDE)
	rows[1]:Click()
	same(Lines(w), {})
	w:Corpse(BODY, false)
	w:Corpse(BODY, true)
	same(Lines(w), {})
	for spawn = 1, 5 do
		w:Corpse(Guid(BARON, "a" .. spawn), true)
	end
	eq(#Lines(w), 5)
	_, rows = ns.BossLoot.Shown()
	eq(select(5, rows[1]:GetPoint(1)), 0)
	eq(select(5, rows[2]:GetPoint(1)), -26, "one under the other")
	w:Corpse(Guid(BARON, "a6"), true)
	w:Corpse(Guid(BARON, "a7"), true)
	eq(#Lines(w), 5)
	eq(Lines(w)[5], "+3 more")
	_, rows = ns.BossLoot.Shown()
	rows[5]:Click()
	eq(Lines(w)[5], "+3 more", "that one isn't a boss")
	rows[1]:Click()
	eq(Lines(w)[5], "+2 more")
end)

test("boss loot: the page's sound, Move, Reset and Test; /grey test", function()
	local w, ns = On(false)
	local sound = Option(w, "loot", "bossLootSound")
	eq(sound:Choices()[1][2], "None")
	sound:SetValue("game:567439")
	eq(w.soundFiles[1][1], 567439, "a pick is heard")
	eq(ns.db.bossLootSound, "game:567439")
	ns.Set("bossLootSound", "nonsense")
	eq(ns.db.bossLootSound, "game:567439")
	w.soundFiles = {}
	w:Timmy("test")
	same(Lines(w), { "Loot: Baron Rivendare", "Loot: Kathris the Haunted" })
	eq(#w.soundFiles, 1)
	w:Advance(5)
	ns.BossLoot.Test()
	w:Advance(5)
	eq(#Lines(w), 2, "eight seconds from the last press")
	w:Advance(4)
	same(Lines(w), {})
	local _, _, anchor = ns.BossLoot.Shown()
	same({ anchor:GetPoint(1) }, { "CENTER", w.env.UIParent, "CENTER", 0, 300 })
	ns.Set("bossLootX", 40)
	same({ anchor:GetPoint(1) }, { "CENTER", w.env.UIParent, "CENTER", 40, 300 })
	ns.BossLoot.ResetPosition()
	same({ anchor:GetPoint(1) }, { "CENTER", w.env.UIParent, "CENTER", 0, 300 })
	ns.Set("bossLoot", false)
	w:Timmy("test")
	same(Lines(w), {}, "off: not with the others")
end)

test("boss loot: a test build keeps what the game reported, a release doesn't", function()
	local w = On(nil, { version = "0.1.23-dev" })
	w:Corpse(BODY, true)
	w:EndFight(484, "Baron Rivendare", { { BARON, "Baron Rivendare" } })
	Loot(w, BODY)
	local notes = w.env.TimmyUIDB.bossLootNotes
	eq(#notes, 3)
	ok(notes[1]:find("corpse 10440 Baron Rivendare: true, asked: true", 1, true), notes[1])
	ok(notes[2]:find("won 484 Baron Rivendare, creatures: 10440", 1, true), notes[2])
	ok(notes[3]:find("looted Baron Rivendare, left: 0", 1, true), notes[3])
	for _ = 1, 400 do
		w:Corpse(BODY, false)
	end
	eq(#notes, 300)
	eq(#load({ version = "0.1.23-dev" }, w.env.TimmyUIDB).env.TimmyUIDB.bossLootNotes, 300, "kept")
	local again = load({ version = "v0.1.23" }, w.env.TimmyUIDB)
	eq(again.env.TimmyUIDB.bossLootNotes, nil)
	again.ns.Set("bossLoot", true)
	Go(again, STRATHOLME)
	again:Corpse(BODY, true)
	same(Lines(again), { "Loot: Baron Rivendare" })
end)

test("boss loot: an update installed while the game ran: the rest works without it", function()
	local w = World.new({ missingFiles = { ["Loot\\BossLoot.lua"] = true }, reload = true })
	w:Load(ROOT, { schema = 4, setupDone = true, bossLootLeft = { x = { map = 1 } } })
	w:Advance(1)
	ok(w.ns.Window.Open("loot"))
	eq(w.ns.Window.Control("loot", "bossLoot"), nil)
	w:Timmy("test")
	eq(#w.errors, 0)
	ok(w.ns.Window.Control("loot", "lootRolls"))
end)
