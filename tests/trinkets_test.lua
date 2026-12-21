-- Trinkets (Forever Trinket Menu's core): swaps, the combat queue and the rotation's rules.

local HERO = 19950 -- Zandalarian Hero Charm: Use: Unstable Power
local EARTH = 21180 -- Earthstrike: Use: Earthstrike
local FLASK = 20130 -- Diamond Flask: Use: Diamond Flask
local BURST = 11832 -- Burst of Knowledge: Use
local HOJ = 11815 -- Hand of Justice: no Use
local RUNE = 19120 -- Rune of the Guard Captain: binds when equipped
local EARTH_BUFF = 25891

-- A world with the trinket bar on: Earthstrike (top) and Hand of Justice (bottom) worn, the Hero
-- Charm and the Diamond Flask in the bags.
local function Trinkets(options, sv)
	options = options or {}
	options.equipped = options.equipped or { [13] = EARTH, [14] = HOJ }
	options.bagItems = options.bagItems or { HERO, FLASK }
	sv = sv or {}
	if sv.trinkets == nil then
		sv.trinkets = true
	end
	return load(options, sv)
end

local function Said(w, text)
	for _, line in ipairs(w.printed) do
		if line:find(text, 1, true) then
			return true
		end
	end
	return false
end

-- Item `id` used `ago` seconds ago with a cooldown of `length`.
local function Used(w, id, ago, length)
	w.itemCooldowns[id] = { start = w.now - ago, duration = length }
end

local function Entry(ns, id)
	return ns.TrinketItems.FindInBags(id)
end

------------------------------------------------------------------------------
-- Swaps

test("trinkets: off until switched on; Forever Trinket Menu keeps it off", function()
	local w, ns = load({ equipped = { [13] = EARTH } })
	ok(ns.TrinketBar.Frames() == nil, "nothing built while off")
	ok(not ns.Trinkets.Active())
	ns.Set("trinkets", true)
	ok(ns.Trinkets.Active() and ns.TrinketBar.Frames() ~= nil, "built when switched on")
	local w2, ns2 = Trinkets({
		addons = {
			{ name = "TimmyUI", loaded = true, kb = 1 },
			{ name = "ForeverTrinketMenu", loaded = true, kb = 1 },
		},
	})
	ok(not ns2.Trinkets.Active() and ns2.TrinketBar.Frames() == nil, "off while the addon is loaded")
	ok(Said(w2, "Forever Trinket Menu is enabled"), "and says so")
	ns2.Set("trinkets", false)
	ns2.Set("trinkets", true)
	ok(ns2.TrinketBar.Frames() == nil, "switching it on changes nothing")
	w2:Slash("trinkets pause")
	ok(Said(w2, "disable Forever Trinket Menu"), "its commands say why")
	eq(#w.errors + #w2.errors, 0)
end)

test("trinkets: a swap out of combat goes on at once; the trinket taken off goes to the bag", function()
	local w, ns = Trinkets()
	eq(ns.TrinketSwap.Equip(Entry(ns, HERO), 13, "hand"), "done")
	eq(w.equipped[13], HERO)
	ok(w:InBags(EARTH), "Earthstrike in the bag where the charm was")
	ok(not w.cursorItem, "nothing left on the cursor")
	local start, duration = w.env.GetInventoryItemCooldown("player", 13)
	eq(duration, 30, "equipping starts 30 s on a trinket with a Use")
	eq(start, w.now)
	eq(ns.TrinketSwap.Equip(ns.TrinketItems.WornEntry(13), 13, "hand"), "here", "already there")
end)

test("trinkets: moving a worn trinket to the other slot swaps the two", function()
	local w, ns = Trinkets()
	eq(ns.TrinketSwap.Equip(ns.TrinketItems.WornEntry(13), 14, "hand"), "done")
	eq(w.equipped[14], EARTH)
	eq(w.equipped[13], HOJ)
end)

test("trinkets: in combat a swap waits for the end of the fight; right-click on the slot cancels", function()
	local w, ns = Trinkets()
	w:EnterCombat()
	eq(ns.TrinketSwap.Equip(Entry(ns, HERO), 13, "hand"), "queued")
	ok(Said(w, "Zandalarian Hero Charm goes on after combat"))
	eq(w.equipped[13], EARTH, "trinkets never change in combat")
	eq(ns.TrinketSwap.Waiting(13).id, HERO)
	w:LeaveCombat()
	eq(w.equipped[13], HERO, "on as the fight ends")
	ok(not ns.TrinketSwap.Waiting(13))
	ok(Said(w, "Put on Zandalarian Hero Charm."))
	-- Cancelled with a right-click on the slot.
	w:EnterCombat()
	ns.TrinketSwap.Equip(Entry(ns, FLASK), 13, "hand")
	local _, buttons = ns.TrinketBar.Frames()
	buttons[13]:Press("RightButton")
	ok(not ns.TrinketSwap.Waiting(13), "cancelled")
	ok(Said(w, "Cancelled the swap to Diamond Flask."))
	w:LeaveCombat()
	eq(w.equipped[13], HERO, "nothing swapped")
	eq(#w.errors, 0, "no protected frame touched in combat")
end)

test("trinkets: one item waits for one slot: queued for the other slot, it moves", function()
	local w, ns = Trinkets()
	w:EnterCombat()
	ns.TrinketSwap.Equip(Entry(ns, HERO), 13, "hand")
	ns.TrinketSwap.Equip(Entry(ns, HERO), 14, "hand")
	ok(not ns.TrinketSwap.Waiting(13) and ns.TrinketSwap.Waiting(14).id == HERO)
	w:LeaveCombat()
	eq(w.equipped[14], HERO)
	eq(w.equipped[13], EARTH)
end)

test("trinkets: picked during a cast, a swap goes on when the cast ends", function()
	local w, ns = Trinkets()
	w:StartCast("Frostbolt")
	eq(ns.TrinketSwap.Equip(Entry(ns, HERO), 13, "hand"), "queued")
	ok(Said(w, "goes on after your cast"))
	w:Advance(1)
	eq(w.equipped[13], EARTH, "not during the cast")
	w:StopCast()
	eq(w.equipped[13], HERO, "as it ends")
end)

test("trinkets: dead, a swap waits until you are alive (Feign Death doesn't count)", function()
	local w, ns = Trinkets()
	w:Die()
	eq(ns.TrinketSwap.Equip(Entry(ns, HERO), 13, "hand"), "queued")
	ok(Said(w, "once you're alive again"))
	w:Advance(2)
	eq(w.equipped[13], EARTH)
	w:Resurrected()
	eq(w.equipped[13], HERO)
	local w2, ns2 = Trinkets()
	w2.dead, w2.feign = true, true
	eq(ns2.TrinketSwap.Equip(Entry(ns2, HERO), 13, "hand"), "done", "Feign Death: swaps work")
end)

test("trinkets: refused by the game, the item goes back, swaps wait 3 s, then it is tried again", function()
	local w, ns = Trinkets()
	w.refuseEquip = true
	eq(ns.TrinketSwap.Equip(Entry(ns, HERO), 13, "hand"), "queued")
	ok(not w.cursorItem, "never left on the cursor")
	ok(w:InBags(HERO), "back in the bag")
	ok(Said(w, "The game refused to put on Zandalarian Hero Charm"))
	ok(ns.TrinketSwap.Refused())
	w.refuseEquip = false
	w:Advance(2)
	eq(w.equipped[13], EARTH, "not within 3 s")
	w:Advance(1.5)
	eq(w.equipped[13], HERO, "tried again after the wait")
end)

test("trinkets: a waiting swap the game keeps refusing is dropped after 20 tries", function()
	local w, ns = Trinkets()
	w.refuseEquip = true
	ns.TrinketSwap.Equip(Entry(ns, HERO), 13, "hand")
	w:Advance(40)
	ok(ns.TrinketSwap.Waiting(13), "still waiting after a dozen tries")
	w:Advance(40)
	ok(not ns.TrinketSwap.Waiting(13), "given up")
	local said = 0
	for _, line in ipairs(w.printed) do
		said = said + (line:find("refused", 1, true) and 1 or 0)
	end
	eq(said, 1, "the refusal said once")
end)

test("trinkets: a waiting swap whose item left the bags is dropped", function()
	local w, ns = Trinkets()
	w:EnterCombat()
	ns.TrinketSwap.Equip(Entry(ns, HERO), 13, "hand")
	w:TakeFromBags(HERO)
	w:LeaveCombat()
	ok(not ns.TrinketSwap.Waiting(13))
	eq(w.equipped[13], EARTH)
end)

test("trinkets: a swap finds its item again after it moved in the bags", function()
	local w, ns = Trinkets()
	w:EnterCombat()
	ns.TrinketSwap.Equip(Entry(ns, HERO), 13, "hand")
	local bag, slot = w:InBags(HERO)
	w.containers[bag][slot], w.containers[0][9] = nil, w.containers[bag][slot]
	w:LeaveCombat()
	eq(w.equipped[13], HERO)
end)

test("trinkets: something on the cursor: put it down first", function()
	local w, ns = Trinkets()
	w.cursorItem = { id = FLASK, bag = 0, slot = 2 }
	eq(ns.TrinketSwap.Equip(Entry(ns, HERO), 13, "hand"), "cursor")
	ok(Said(w, "Put down what's on your cursor first."))
	eq(w.equipped[13], EARTH)
end)

test("trinkets: an item that binds when equipped goes on only through the game's question", function()
	local w, ns = Trinkets({ bagItems = { RUNE, HERO } })
	eq(ns.TrinketSwap.Equip(Entry(ns, RUNE), 13, "hand"), "bind")
	eq(#w.bindPrompts, 1, "the game asks")
	ok(Said(w, "binds to you when equipped"))
	eq(w.equipped[13], EARTH, "not yet")
	w:ConfirmBind()
	eq(w.equipped[13], RUNE, "on once you say yes")
	-- A bound one swaps as any other.
	ns.TrinketSwap.Equip(ns.TrinketItems.FindInBags(EARTH), 13, "hand")
	eq(ns.TrinketSwap.Equip(Entry(ns, RUNE), 13, "hand"), "done")
	-- Not picked by you: never asked, said once.
	local w2, ns2 = Trinkets({ bagItems = { RUNE } })
	eq(ns2.TrinketSwap.Equip(Entry(ns2, RUNE), 13, "rotation"), "bind")
	eq(ns2.TrinketSwap.Equip(Entry(ns2, RUNE), 13, "rotation"), "bind")
	eq(#w2.bindPrompts, 0)
	local said = 0
	for _, line in ipairs(w2.printed) do
		said = said + (line:find("isn't put on by itself", 1, true) and 1 or 0)
	end
	eq(said, 1)
end)

test("trinkets: only trinkets in the bags count", function()
	local w, ns = Trinkets()
	w:PutInBag(13446) -- Major Healing Potion
	local ids = {}
	for _, item in ipairs(ns.TrinketItems.InBags()) do
		ids[#ids + 1] = item.id
	end
	same(ids, { FLASK, HERO })
end)

test("trinkets: the item data a name needs is asked for once", function()
	local w, ns = Trinkets({ bagItems = { 19341 } }) -- Lifegiving Gem, not in the item cache
	local item = Entry(ns, 19341)
	eq(item.name, nil, "unknown at first")
	eq(ns.TrinketItems.Name(19341), "Item 19341")
	ns.TrinketItems.Name(19341)
	local asked = 0
	for _, id in ipairs(w.itemRequests) do
		asked = asked + (id == 19341 and 1 or 0)
	end
	eq(asked, 1, "asked once")
	w:Advance(1)
	eq(ns.TrinketItems.Name(19341), "Lifegiving Gem")
end)

------------------------------------------------------------------------------
-- The rotation

local function Rotation(ns, top, bottom)
	local R = ns.TrinketRotation
	for _, id in ipairs(top or {}) do
		R.Add(13, id)
	end
	for _, id in ipairs(bottom or {}) do
		R.Add(14, id)
	end
	R.SetOn(true)
	return R
end

test("rotation: off until switched on for the character; a used trinket gives way to the first ready", function()
	local w, ns = Trinkets()
	Used(w, EARTH, 30, 120) -- 90 s left
	ns.TrinketRotation.Add(13, HERO)
	ns.TrinketRotation.Add(13, EARTH)
	w:Advance(1)
	eq(w.equipped[13], EARTH, "the character's rotation is off")
	ns.TrinketRotation.SetOn(true)
	eq(w.equipped[13], HERO, "the charm, ready, goes on")
	ok(Said(w, "Rotation: Zandalarian Hero Charm goes in the top trinket slot."))
end)

test("rotation: 30 s or less left counts as ready", function()
	local w, ns = Trinkets()
	Used(w, EARTH, 100, 120)
	Used(w, HERO, 100, 131) -- 31 s left
	Rotation(ns, { HERO, EARTH })
	w:Advance(0.6)
	eq(w.equipped[13], EARTH, "31 s left: not ready, and Earthstrike (20 s) is")
	local w2, ns2 = Trinkets()
	Used(w2, EARTH, 30, 120)
	Used(w2, HERO, 100, 125) -- 25 s left
	Rotation(ns2, { HERO, EARTH })
	eq(w2.equipped[13], HERO, "25 s left counts as ready")
end)

test("rotation: a ready trinket stays until used; only a higher one marked Priority takes its place", function()
	local w, ns = Trinkets({ equipped = { [13] = FLASK, [14] = HOJ }, bagItems = { HERO, EARTH } })
	local R = Rotation(ns, { HERO, FLASK })
	w:Advance(1)
	eq(w.equipped[13], FLASK, "the flask is ready: it stays")
	R.SetItemStat(HERO, "priority", true)
	eq(w.equipped[13], HERO, "Priority: the charm takes its place")
	ok(R.ItemStats(HERO).priority)
end)

test("rotation: a Priority trinket below the ready one in the list leaves it on", function()
	local w, ns = Trinkets({ equipped = { [13] = FLASK }, bagItems = { HERO } })
	local R = ns.TrinketRotation
	R.Add(13, FLASK)
	R.Add(13, HERO)
	R.SetItemStat(HERO, "priority", true)
	R.SetOn(true)
	w:Advance(1)
	eq(w.equipped[13], FLASK, "only a higher one may take a ready trinket's place")
end)

test("rotation: a passive trinket of the list or an empty slot takes the first ready one", function()
	local w, ns = Trinkets({ equipped = { [13] = HOJ }, bagItems = { HERO, FLASK } })
	Rotation(ns, { FLASK, HERO, HOJ }, { HERO })
	eq(w.equipped[13], FLASK, "Hand of Justice has no Use: replaced")
	eq(w.equipped[14], HERO, "the empty bottom slot takes its first")
end)

test("rotation: a trinket that isn't in the slot's list is held (a passive one until taken off)", function()
	local w, ns = Trinkets({ equipped = { [13] = HOJ }, bagItems = { HERO, FLASK } })
	local R = Rotation(ns, { FLASK, HERO })
	w:Advance(2)
	eq(w.equipped[13], HOJ, "Hand of Justice isn't in the list: left on")
	ok(R.ShowsLock(13))
	R.Resume(13)
	eq(w.equipped[13], FLASK, "given back to the rotation")
end)

test("rotation: waits while a used trinket's buff lasts (hidden auras count as there)", function()
	local w, ns = Trinkets()
	Used(w, EARTH, 2, 120)
	w:GainAura(EARTH_BUFF, 20)
	Rotation(ns, { HERO, EARTH })
	w:Advance(5)
	eq(w.equipped[13], EARTH, "Earthstrike's buff is on")
	w:EnterCombat()
	w:LoseAura(EARTH_BUFF)
	w:Advance(2)
	ok(not ns.TrinketSwap.Waiting(13), "in combat the buff can't be seen: no swap queued")
	w:LeaveCombat()
	w:Advance(1)
	eq(w.equipped[13], HERO, "after the fight, the buff gone: the charm")
end)

test("rotation: waiting for the effect stops after 3 minutes, and can be switched off", function()
	local w, ns = Trinkets()
	Used(w, EARTH, 2, 600)
	w:GainAura(EARTH_BUFF, 300)
	Rotation(ns, { HERO, EARTH })
	w:Advance(170)
	eq(w.equipped[13], EARTH)
	w:Advance(10)
	eq(w.equipped[13], HERO, "3 minutes after use, no longer waited for")
	local w2, ns2 = Trinkets()
	Used(w2, EARTH, 2, 120)
	w2:GainAura(EARTH_BUFF, 20)
	ns2.Set("trinketWaitEffect", false)
	Rotation(ns2, { HERO, EARTH })
	eq(w2.equipped[13], HERO, "not waiting: swapped at once")
end)

test("rotation: a totem put down with the trinket keeps it on", function()
	local w, ns = Trinkets()
	Used(w, EARTH, 2, 120)
	w:Totem(1, 30)
	w.totems[1].start = w.now - 2
	Rotation(ns, { HERO, EARTH })
	w:Advance(20)
	eq(w.equipped[13], EARTH, "the totem is up")
	w:Advance(10)
	eq(w.equipped[13], HERO, "gone: swapped")
end)

test("rotation: the delay keeps a used trinket on, the general one or the trinket's own", function()
	local w, ns = Trinkets()
	Used(w, EARTH, 1, 120)
	ns.Set("trinketWaitEffect", false)
	ns.Set("trinketDelay", 20)
	local R = Rotation(ns, { HERO, EARTH })
	R.SetItemStat(EARTH, "delay", 40)
	eq(R.ItemStats(EARTH).delay, 40)
	w:Advance(30)
	eq(w.equipped[13], EARTH, "its own 40 s is longer than 20")
	w:Advance(11)
	eq(w.equipped[13], HERO)
	R.SetItemStat(EARTH, "delay", 0)
	ok(R.ItemStats(EARTH).delay == nil, "0: none of its own")
end)

test("rotation: a trinket you put on that isn't in the list stays until used; Alt+right-click lets it go", function()
	local w, ns = Trinkets({ bagItems = { HERO, BURST } })
	local R = Rotation(ns, { HERO, EARTH })
	ns.TrinketList.Equip(Entry(ns, BURST), 13)
	eq(w.equipped[13], BURST)
	w.itemCooldowns[BURST] = nil -- ready (no equip lock)
	w:Advance(2)
	eq(w.equipped[13], BURST, "held: it isn't in the list")
	ok(R.ShowsLock(13), "the lock shows")
	local _, buttons = ns.TrinketBar.Frames()
	ok(buttons[13].lock:IsShown())
	w.alt = true
	buttons[13]:Press("RightButton")
	w.alt = false
	eq(w.equipped[13], HERO, "let go: the charm goes on")
	ok(Said(w, "Rotation resumed for the top trinket."))
end)

test("rotation: Keep until used holds a trinket from the list too; once used it goes", function()
	local w, ns = Trinkets({ equipped = { [13] = FLASK }, bagItems = { HERO } })
	local R = Rotation(ns, { HERO, FLASK })
	R.SetItemStat(FLASK, "keep", true)
	R.SetItemStat(HERO, "priority", true)
	w:Advance(1)
	eq(w.equipped[13], FLASK, "kept until used, Priority or not")
	ok(R.ShowsLock(13))
	w:UseItem(FLASK, 360)
	w:Advance(5)
	eq(w.equipped[13], HERO, "used: the charm")
end)

test("rotation: Hold only what I put on: one the rotation put on can give way before use", function()
	local w, ns = Trinkets({ equipped = { [13] = FLASK }, bagItems = { HERO } })
	local R = ns.TrinketRotation
	R.Add(13, HERO)
	R.Add(13, FLASK)
	R.SetItemStat(FLASK, "keep", true)
	R.SetOn(true)
	eq(w.equipped[13], FLASK, "kept until used")
	ns.Set("trinketHoldHand", true)
	eq(w.equipped[13], HERO, "Keep until used counts only for what you put on")
	ns.TrinketList.Equip(ns.TrinketItems.FindInBags(FLASK), 13)
	w.itemCooldowns[FLASK] = nil
	w:Advance(2)
	eq(w.equipped[13], FLASK, "what you put on yourself is held")
end)

test("rotation: a swap by hand can switch the slot's rotation off", function()
	local w, ns = Trinkets({ bagItems = { HERO, BURST } })
	ns.Set("trinketStopOnSwap", true)
	Used(w, EARTH, 30, 120)
	local R = Rotation(ns, { HERO, EARTH })
	eq(w.equipped[13], HERO)
	ns.TrinketList.Equip(Entry(ns, BURST), 13)
	ok(not R.SlotOn(13), "off for the slot")
	ok(Said(w, "The top trinket rotation is off."))
	ok(R.Runs(14) == false, "the bottom one has no list")
end)

test("rotation: the pick goes in the other slot when this one wears a ready trinket", function()
	local w, ns = Trinkets({ equipped = { [13] = FLASK, [14] = HOJ }, bagItems = { HERO } })
	local R = ns.TrinketRotation
	R.Add(13, HERO)
	R.Add(13, FLASK)
	R.Add(14, HERO)
	R.Add(14, HOJ)
	R.SetItemStat(HERO, "priority", true)
	ok(R.BetterInOtherSlot(13, 14, Entry(ns, HERO)), "the top slot's pick does better at the bottom")
	R.SetOn(true)
	eq(w.equipped[14], HERO, "the bottom slot's passive trinket makes way")
	eq(w.equipped[13], FLASK, "the ready flask stays usable")
end)

test("rotation: in combat it queues the swap, and takes it back if no longer wanted", function()
	local w, ns = Trinkets()
	local R = Rotation(ns, {})
	w:EnterCombat()
	Used(w, EARTH, 200, 300) -- used over 3 minutes ago: its effect is over
	R.Add(13, HERO)
	R.Add(13, EARTH)
	w:Advance(1)
	eq(ns.TrinketSwap.Waiting(13).id, HERO, "queued for after the fight")
	eq(ns.TrinketSwap.Waiting(13).how, "rotation")
	R.Remove(13, HERO)
	w:Advance(1)
	ok(not ns.TrinketSwap.Waiting(13), "taken back")
	w:LeaveCombat()
	eq(w.equipped[13], EARTH)
	eq(#w.errors, 0)
end)

test("rotation: your own waiting swap goes first", function()
	local w, ns = Trinkets({ bagItems = { HERO, FLASK, BURST } })
	Used(w, EARTH, 200, 300) -- its effect over: the rotation wants the charm
	w:EnterCombat()
	ns.TrinketList.Equip(Entry(ns, BURST), 13)
	local R = Rotation(ns, { HERO, EARTH })
	w:Advance(1)
	eq(ns.TrinketSwap.Waiting(13).id, BURST, "not replaced by the rotation's pick")
	w:LeaveCombat()
	eq(w.equipped[13], BURST)
	ok(R.IsHeld(13, BURST, true), "and it is yours until used")
end)

test("rotation: unreadable cooldowns, a spell's target or a cast: no swap", function()
	local w, ns = Trinkets()
	Used(w, EARTH, 30, 120)
	w.itemCooldownsSecret = true
	Rotation(ns, { HERO, EARTH })
	w:Advance(1)
	eq(w.equipped[13], EARTH, "hidden cooldowns: the slot is left alone")
	w.itemCooldownsSecret = false
	w.targeting = true
	w:Advance(1)
	eq(w.equipped[13], EARTH, "a spell waits for its target")
	w.targeting = false
	w:StartCast()
	w:Advance(1)
	eq(w.equipped[13], EARTH, "casting")
	w:StopCast()
	eq(w.equipped[13], HERO, "as the cast ends")
end)

test("rotation: no swap is tried during a cast out of combat (the game would refuse)", function()
	local w, ns = Trinkets({ equipped = { [13] = HOJ }, bagItems = { HERO } })
	w:StartCast()
	Rotation(ns, { HERO, HOJ })
	w:Advance(2)
	eq(w.equipped[13], HOJ)
	ok(not Said(w, "refused"), "not even tried")
	w:StopCast()
	eq(w.equipped[13], HERO)
end)

test("rotation: an item that would bind stays in the bags (said once)", function()
	local w, ns = Trinkets({ bagItems = { RUNE } })
	Used(w, EARTH, 30, 120)
	Rotation(ns, { RUNE, EARTH })
	w:Advance(3)
	eq(w.equipped[13], EARTH)
	eq(#w.bindPrompts, 0)
	local said = 0
	for _, line in ipairs(w.printed) do
		said = said + (line:find("would bind to you, so it stays", 1, true) and 1 or 0)
	end
	eq(said, 1)
end)

test("rotation: pause and resume (for macros), per slot or both", function()
	local w, ns = Trinkets()
	local R = Rotation(ns, { EARTH })
	w:Slash("trinkets pause top")
	ok(R.Paused(13) and not R.Paused(14))
	ok(Said(w, "Rotation paused for the top trinket"))
	Used(w, EARTH, 30, 120)
	R.Add(13, HERO)
	R.Move(13, 2, -1)
	w:Advance(1)
	eq(w.equipped[13], EARTH, "paused")
	w:Slash("trinkets resume")
	ok(not R.Paused(13))
	eq(w.equipped[13], HERO)
	w:Slash("trinkets pause sideways")
	ok(Said(w, "Usage: /grey trinkets"))
end)

test("rotation: Alt+right-click starts a slot's rotation (the other slot stays off) and stops it", function()
	local w, ns = Trinkets()
	local R = ns.TrinketRotation
	local _, buttons = ns.TrinketBar.Frames()
	w.alt = true
	buttons[13]:Press("RightButton")
	ok(Said(w, "The top trinket rotation has no trinkets yet"))
	R.Add(13, HERO)
	R.Add(14, FLASK)
	buttons[13]:Press("RightButton")
	ok(R.IsOn() and R.Runs(13) and not R.Runs(14), "only this slot")
	ok(buttons[13].arrows:IsShown() and not buttons[14].arrows:IsShown(), "its arrows")
	buttons[13]:Press("RightButton")
	ok(not R.Runs(13), "and off again")
	w.alt = false
end)

test("rotation: lists are each character's; Forget deletes a character's", function()
	local w, ns = Trinkets({ guid = "Player-1-0000000A" })
	ns.TrinketRotation.Add(13, HERO)
	ns.TrinketRotation.SetItemStat(HERO, "priority", true)
	local sv = w.env.TimmyUIDB
	ok(sv.trinketRotation["Player-1-0000000A"], "saved under the character")
	local w2, ns2 = Trinkets({ guid = "Player-1-0000000B" }, sv)
	eq(#ns2.TrinketRotation.List(13), 0, "another character starts empty")
	ok(ns2.TrinketRotation.ItemStats(HERO).priority, "the trinket's own settings are shared")
	ns2.Profiles.Forget("Player-1-0000000A")
	ok(sv.trinketRotation["Player-1-0000000A"] == nil, "forgotten")
	eq(#w2.errors, 0)
end)

test("rotation: saved data that doesn't hold up is cleaned", function()
	local _, ns = Trinkets({ guid = "Player-1-0000000A" }, {
		trinketRotation = {
			["Player-1-0000000A"] = { on = true, slots = { [13] = { ids = { HERO, HERO, "x", -1, EARTH } }, [14] = 5 } },
			[7] = {},
		},
		trinketItems = { [HERO] = { priority = true, delay = 9999 }, [EARTH] = { keep = "yes" }, bad = {} },
		trinketHidden = { [HERO] = true, [EARTH] = 1 },
		trinketQueues = { { name = "  Raid  ", ids = { HERO } }, { name = "raid", ids = {} }, { name = "" }, "x" },
		trinketOrder = { ["Player-1-0000000A"] = { HERO, "x" } },
	})
	local db = ns.db
	same(db.trinketRotation["Player-1-0000000A"].slots[13].ids, { HERO, EARTH })
	ok(
		db.trinketRotation["Player-1-0000000A"].slots[14].on
			and #db.trinketRotation["Player-1-0000000A"].slots[14].ids == 0
	)
	ok(db.trinketRotation[7] == nil)
	eq(db.trinketItems[HERO].delay, 600)
	ok(db.trinketItems[EARTH] == nil and db.trinketItems.bad == nil)
	ok(db.trinketHidden[HERO] and not db.trinketHidden[EARTH])
	eq(#db.trinketQueues, 1)
	eq(db.trinketQueues[1].name, "Raid")
	same(db.trinketOrder["Player-1-0000000A"], { HERO })
end)

------------------------------------------------------------------------------
-- Saved queues

test("rotation: saved queues: save a list under a name, load it into either slot, delete it", function()
	local w, ns = Trinkets()
	local R = ns.TrinketRotation
	R.Add(13, HERO)
	R.Add(13, EARTH)
	eq(R.SaveQueue("  Raid  ", 13), "Raid")
	same(R.Queues()[1].ids, { HERO, EARTH })
	eq(select(2, R.SaveQueue("", 13)), "NAME")
	ok(R.LoadQueue("raid", 14), "names match whatever the case")
	same(R.List(14), { HERO, EARTH })
	R.Add(13, FLASK)
	R.SaveQueue("RAID", 13)
	eq(#R.Queues(), 1, "the same name replaces it")
	same(R.Queues()[1].ids, { HERO, EARTH, FLASK })
	w:Slash("trinkets load raid bottom")
	same(R.List(14), { HERO, EARTH, FLASK })
	ok(Said(w, "Loaded the queue raid into the bottom trinket rotation."))
	w:Slash("trinkets load nothing top")
	ok(Said(w, "No saved queue named nothing."))
	for index = 2, 10 do
		R.SaveQueue("Queue " .. index, 13)
	end
	local name, why = R.SaveQueue("Eleven", 13)
	ok(name == nil and why == "FULL", "at most 10")
	ok(R.DeleteQueue("Queue 5"))
	eq(#R.Queues(), 9)
	ok(not R.DeleteQueue("Queue 5"))
end)
