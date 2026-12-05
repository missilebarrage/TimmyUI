-- Alerts > "Range" messages: a spell that fails out of range says how far too far you are, in one
-- line kept up to date as you move: yards in the open world (range answers plus your movement),
-- the ring the answers allow where the game hides your position.

local FROSTBOLT, FIREBALL, FIRE_BLAST, AUTO_SHOT = 116, 10149, 2136, 75
local ARCANE_INTELLECT, FLASH_HEAL = 1459, 2061
local HOLD, FADE = 3, 0.8 -- the defaults: "show for", fade out
local REACH = 2.25 -- answers flip this far past a range

local function Settle(w)
	w:Advance(0.05)
end

local function Poll(w)
	w:Advance(0.15)
end

-- A mage who knows Fire Blast (20 yd), Frostbolt (30) and Fireball (35), with a Range message.
-- Inside an instance unless `outside`: the game hides your position there.
local function Mage(options, outside)
	options = options or {}
	options.knownSpells = options.knownSpells or { FIRE_BLAST, FROSTBOLT, FIREBALL }
	local w, ns = load(options)
	w.player.instance = not outside or nil
	ns.AddRule({ event = "range", text = "" })
	return w, ns
end

local function LineFor(ns, text)
	for _, child in ipairs(ns.Feed.Root().children) do
		if child.text and child.text.text == text and child:IsShown() then
			return child
		end
	end
	return nil
end

local function Yards(text)
	return tonumber(text and text:match("^(%d+) yd$"))
end

test("range: in an instance, the ring the answers allow, kept up to date as you move", function()
	local w, ns = Mage()
	w:Target({ name = "Defias Pillager", distance = 33 })
	w:CastOutOfRange(FROSTBOLT)
	Settle(w)
	same(w:FeedTexts(), { "under 5 yd" }, "past Frostbolt's 30, within the 35-yard checks")
	same({ ns.Range.Live() }, { true, FROSTBOLT })
	local line = LineFor(ns, "under 5 yd")
	eq(line.icon.texture, 135846, "the spell's icon")
	same({ line.text:GetTextColor() }, { 1, 127 / 255, 127 / 255, 1 }, "its own colour")
	ok(not line.anim:IsPlaying(), "no show-for timer while it's live")
	w:MoveTarget(40)
	Poll(w)
	same(w:FeedTexts(), { "5-10 yd" }, "between the 35 and 40 yard checks")
	w:Advance(HOLD + FADE + 1)
	same(w:FeedTexts(), { "5-10 yd" }, "it stays while it's out of range")
	w:MoveTarget(60)
	Poll(w)
	same(w:FeedTexts(), { "15+ yd" }, "past every check but the 100-yard one")
	w:MoveTarget(31)
	Poll(w)
	same(w:FeedTexts(), { "under 5 yd" })
	local shown = LineFor(ns, "under 5 yd")
	w:MoveTarget(29)
	Poll(w)
	same(w:FeedTexts(), {}, "the spell reaches: the line goes at once, no message")
	ok(not shown:IsShown(), "hidden, not fading")
	ok(not ns.Range.Live(), "over")
end)

test("range: in the open world, walking narrows it down to yards", function()
	math.randomseed(7)
	local w, ns = Mage(nil, true)
	w:StandAt(0, -10)
	w:Target({ name = "Defias Pillager", x = 0, y = 35.25 }) -- 45 yards to its edge
	-- Walk in, then back: checks flip at 40, 35, 30, 25 yards on the way.
	for step = 1, 40 do
		w:StandAt(0, -10 + step * 0.5)
		w:Advance(0.1)
	end
	for step = 1, 20 do
		w:StandAt(0, 10 - step * 0.5)
		w:Advance(0.1)
	end
	near(ns.Range.Tracker().distance, 35.25, "the target's distance, centre to centre", 1)
	w:CastOutOfRange(FROSTBOLT)
	Settle(w)
	local yards = Yards(w:FeedTexts()[1])
	ok(yards and yards >= 2 and yards <= 4, "about 3 yards past Frostbolt's 30 (" .. tostring(w:FeedTexts()[1]) .. ")")
	for step = 1, 4 do
		w:StandAt(0, step * 0.5)
		w:Advance(0.1)
	end
	yards = Yards(w:FeedTexts()[1])
	ok(yards and yards >= 0 and yards <= 2, "2 yards closer (" .. tostring(w:FeedTexts()[1]) .. ")")
	w:StandAt(0, 4)
	Poll(w)
	same(w:FeedTexts(), {})
end)

test("range: the target is followed in the background, so the number is ready when a cast fails", function()
	local w, ns = Mage()
	w:Target({ name = "Defias Pillager", distance = 33 })
	Poll(w)
	same({ ns.Range.Tracker().lo, ns.Range.Tracker().hi }, { 30 + REACH, 35 + REACH }, "before any cast")
	ok(#w.itemRequests > 0, "the range items' data asked for")
	local asked = #w.itemRequests
	w:Target({ name = "Defias Overseer", npc = 2, distance = 12 })
	Poll(w)
	eq(#w.itemRequests, asked, "only once")
	same({ ns.Range.Tracker().lo, ns.Range.Tracker().hi }, { 10 + REACH, 15 + REACH }, "a new target starts over")
end)

test("range: nothing is checked without a Range message", function()
	local w, ns = load({ knownSpells = { FROSTBOLT } })
	w:Target({ name = "Defias Pillager", distance = 33 })
	Poll(w)
	eq(#w.itemRequests, 0, "no item data asked for")
	eq(ns.Range.Tracker().lo, nil, "no answers read")
end)

test("range: the game measures a group member: yards", function()
	local w, ns = load({ class = "PRIEST", knownSpells = { FLASH_HEAL } })
	ns.AddRule({ event = "range", text = "Too far" })
	w:Target({ name = "Velyndra", distance = 45, hostile = false, member = true })
	w:CastOutOfRange(FLASH_HEAL)
	Settle(w)
	same(w:FeedTexts(), { "5 yd" }, "the yards beside the spell's icon")
	w:MoveTarget(42.5)
	Poll(w)
	same(w:FeedTexts(), { "3 yd" })
	w:MoveTarget(40.2)
	Poll(w)
	same(w:FeedTexts(), { "1 yd" }, "at least 1")
	ns.Set("icons", false)
	Poll(w)
	same(w:FeedTexts(), { "Too far: 1 yd" }, "with icons off, your own text before them")
	w:MoveTarget(39)
	Poll(w)
	same(w:FeedTexts(), {})
end)

test("range: a friend outside your group: friendly items and your helpful spells", function()
	local w, ns = Mage({ knownSpells = { ARCANE_INTELLECT, FLASH_HEAL, FROSTBOLT } })
	w:Target({ name = "Stranger", distance = 35, hostile = false })
	w:CastOutOfRange(ARCANE_INTELLECT)
	Settle(w)
	same(w:FeedTexts(), { "under 5 yd" }, "past the 30-yard checks, within the 35")
	ok(ns.Range.Live())
end)

test("range: on a friend in combat the protected checks are left alone", function()
	local w, ns = Mage({ knownSpells = { ARCANE_INTELLECT, FLASH_HEAL } })
	w:Target({ name = "Stranger", distance = 35, hostile = false })
	w.aurasSecret = true -- a boss encounter, out of combat
	Poll(w)
	same({ ns.Range.Tracker().lo, ns.Range.Tracker().hi }, { 30 + REACH, 40 + REACH }, "your spells alone")
	same(w.blocked, {}, "nothing protected called under the game's restrictions either")
	w.aurasSecret = false
	w:EnterCombat()
	same({ ns.Range.Measure("target", false, true) }, { 30 + REACH, 40 + REACH }, "your spells alone")
	same(w.blocked, {}, "no item or interact check on a friend in combat: the game would block it")
	w:Target({ name = "Defias Pillager", distance = 33 })
	same({ ns.Range.Measure("target", true, true) }, { 30 + REACH, 35 + REACH }, "on an enemy they're fine")
	same(w.blocked, {})
end)

test("range: corpses answer out to every item, or nonsense: then the items say nothing", function()
	local w, ns = Mage()
	w:Target({ name = "Defias Pillager", distance = 33, corpse = true })
	same({ ns.Range.Measure("target", true, false) }, { 30 + REACH, 35 + REACH }, "the spells and follow distance")
	w:Target({ name = "Defias Pillager", distance = 33, corpse = "near" })
	same({ ns.Range.Measure("target", true, false) }, { 30 + REACH, 35 + REACH }, "in at 10 yards but out at 15")
end)

test("range: a spell with a minimum range only says something when in range", function()
	local w, ns = Mage({ knownSpells = { AUTO_SHOT, FROSTBOLT } })
	w.itemsSilent = true -- the spells and the duel and follow distances alone
	w:Target({ name = "Defias Pillager", distance = 3 })
	same({ ns.Range.Measure("target", true, false) }, { 0, 9.85 }, "Auto Shot's no means too close")
	w:MoveTarget(20)
	same({ ns.Range.Measure("target", true, false) }, { 8 + REACH, 29.9 }, "its yes: past its minimum")
end)

test("range: a spell that answers for something else is kept out", function()
	local w, ns = Mage({ knownSpells = { FROSTBOLT, FIREBALL, 755, 5143 } })
	w:Target({ name = "Defias Pillager", distance = 40 })
	for _ = 1, 7 do
		same({ ns.Range.Measure("target", true, false) }, { 35 + REACH, 40 + REACH }, "the ring holds")
	end
	w.itemsSilent = true
	same(
		{ ns.Range.Measure("target", true, false) },
		{ 35 + REACH, math.huge },
		"Health Funnel (your pet's) is never asked; Arcane Missiles, wrong 5 times, no longer either"
	)
end)

test("range: the error before the failed cast, or an action button or /cast alone", function()
	local w, ns = Mage()
	w:Target({ name = "Defias Pillager", distance = 33 })
	w:CastOutOfRange(FROSTBOLT, true)
	Settle(w)
	same({ ns.Range.Live() }, { true, FROSTBOLT }, "matched a frame later")
	w:Target(nil)
	w:Advance(2)
	w:Target({ name = "Defias Pillager", distance = 33 })
	w.actions[1] = FROSTBOLT
	w.env.UseAction(1) -- the game's error comes in the middle of the call
	Settle(w)
	same({ ns.Range.Live() }, { true, FROSTBOLT }, "the action button's spell")
	same(w:FeedTexts(), { "under 5 yd" })
	w:Target(nil)
	w:Advance(2)
	w:Target({ name = "Defias Pillager", distance = 38 })
	w.env.CastSpellByName("Fireball")
	Settle(w)
	same({ ns.Range.Live() }, { true, FIREBALL }, "/cast's")
	same(w:FeedTexts(), { "under 5 yd" }, "measured against Fireball's 35")
end)

test("range: one line: failing again updates it, and its sound plays once", function()
	local w, ns = Mage()
	local sounds = 0
	ns.Sounds.OnShown = function()
		sounds = sounds + 1
	end
	w:Target({ name = "Defias Pillager", distance = 33 })
	w:CastOutOfRange(FROSTBOLT)
	Settle(w)
	w:CastOutOfRange(FROSTBOLT)
	Settle(w)
	same(w:FeedTexts(), { "under 5 yd" }, "still one line")
	eq(sounds, 1, "played as it started")
	w:Advance(10.3)
	ok(not ns.Range.Live(), "10 seconds after the last failed cast it gives up")
	w:Advance(1 + FADE + 0.1)
	same(w:FeedTexts(), {})
	eq(sounds, 1)
end)

test("range: reaching range takes off only the range line; the others close up", function()
	local w, ns = Mage()
	w:Target({ name = "Defias Pillager", distance = 33 })
	ns.Feed.Show({ text = "Other", r = 1, g = 1, b = 1 })
	w:CastOutOfRange(FROSTBOLT)
	Settle(w)
	same(w:FeedTexts(), { "under 5 yd", "Other" })
	local live, other = LineFor(ns, "under 5 yd"), LineFor(ns, "Other")
	local liveY = select(5, live:GetPoint(1))
	ok(select(5, other:GetPoint(1)) ~= liveY, "a line further out")
	w:MoveTarget(29)
	Poll(w)
	same(w:FeedTexts(), { "Other" })
	eq(select(5, other:GetPoint(1)), liveY, "into the range line's place")
end)

test("range: with no target or no spell to measure, the message shows once", function()
	local w, ns = Mage()
	w:CastOutOfRange(FROSTBOLT)
	Settle(w)
	same(w:FeedTexts(), { "Out of range" }, "no target")
	ok(not ns.Range.Live())
	w:Advance(HOLD + FADE + 0.1)
	same(w:FeedTexts(), {}, "gone like any message")
	w:Target({ name = "Defias Pillager", distance = 33 })
	w:Advance(1)
	w:Fire("UI_ERROR_MESSAGE", w.env.LE_GAME_ERR_OUT_OF_RANGE, w.env.ERR_OUT_OF_RANGE)
	Settle(w)
	same(w:FeedTexts(), { "Out of range" }, "no spell to go by")
	ok(not ns.Range.Live())
end)

test("range: it ends when the target changes or goes", function()
	local w, ns = Mage()
	w:Target({ name = "Defias Pillager", distance = 33 })
	w:CastOutOfRange(FROSTBOLT)
	Settle(w)
	w:Target({ name = "Defias Overseer", npc = 2, distance = 33 })
	ok(not ns.Range.Live(), "another target")
	same(w:FeedTexts(), { "under 5 yd" }, "its last words, fading")
	w:Advance(1 + FADE + 0.1)
	same(w:FeedTexts(), {})
	w:CastOutOfRange(FROSTBOLT)
	Settle(w)
	ok(ns.Range.Live())
	w:Target(nil)
	ok(not ns.Range.Live(), "no target")
end)

test("range: only with an enabled Range message, and only for out-of-range errors", function()
	local w, ns = load({ knownSpells = { FROSTBOLT, FIREBALL } })
	w:Target({ name = "Defias Pillager", distance = 33 })
	w:CastOutOfRange(FROSTBOLT)
	Settle(w)
	same(w:FeedTexts(), {}, "no Range message")
	local index = ns.AddRule({ event = "range", text = "" })
	ns.UpdateRule(index, { enabled = false })
	w:CastOutOfRange(FROSTBOLT)
	Settle(w)
	same(w:FeedTexts(), {}, "switched off")
	ns.UpdateRule(index, { enabled = true })
	w:Fire("UI_ERROR_MESSAGE", 51, "Not enough mana")
	Settle(w)
	same(w:FeedTexts(), {}, "another error")
	w:Fire("UI_ERROR_MESSAGE", World.SECRET_VALUE, World.SECRET_VALUE)
	Settle(w)
	same(w:FeedTexts(), {}, "one the game keeps secret")
	w:CastOutOfRange(FROSTBOLT)
	Settle(w)
	ok(ns.Range.Live())
	ns.RemoveRule(index)
	ok(not ns.Range.Live(), "removing the message ends it")
end)

test("range: Shortfall puts the tracker's estimate past a spell's range in words", function()
	local _, ns = load()
	local Shortfall = ns.Range.Shortfall
	local edge = 40 + REACH
	eq(Shortfall({ distance = edge + 3, spread = 0 }, 40), "3 yd", "measured or sure")
	eq(Shortfall({ distance = edge + 0.2, spread = 0.5 }, 40), "1 yd", "at least 1")
	eq(Shortfall({ distance = edge + 3, spread = 2.5 }, 40), "3 yd", "less sure: the same, no ~")
	eq(Shortfall({ lo = edge, hi = edge + 5 }, 40), "under 5 yd", "the ring alone")
	eq(Shortfall({ lo = edge + 5, hi = edge + 15 }, 40), "5-15 yd")
	eq(Shortfall({ lo = edge + 5, hi = math.huge }, 40), "5+ yd", "nothing reaches further")
	eq(Shortfall({ lo = edge + 5, hi = edge + 60 }, 40), "5+ yd", "a ring too wide to say much")
	eq(Shortfall({ lo = edge, hi = math.huge }, 40), nil, "nothing past the range")
	eq(Shortfall({}, 40), nil, "no answers yet")
end)

test("range: the estimator narrows rings and follows a walk to the yard", function()
	local _, ns = load()
	local E = ns.RangeEstimator
	same({ E.Narrow(0, math.huge, nil, 32.25, false) }, { 32.25, math.huge }, "out: past the edge")
	same({ E.Narrow(32.25, math.huge, nil, 37.25, true) }, { 32.25, 37.25 }, "in: within it")
	same({ E.Narrow(0, 7.25, 10.25, 37.25, false) }, { 0, 7.25 }, "a minimum range's out says nothing")
	same({ E.Narrow(0, 50, 10.25, 37.25, true) }, { 10.25, 37.25 }, "its in says both")
	near(E.Phi(0), 0.5, "the normal curve's middle", 1e-6)
	near(E.Phi(3), 0.99865, "and its tail", 1e-4)
	-- A target 35.25 yards ahead; you walk in from 45 and back, answers at the item edges.
	local seed = 1
	local function Random()
		seed = (seed * 16807) % 2147483647
		return seed / 2147483647
	end
	local tracker = E.NewTracker(Random)
	local edges = { 7.25, 12.25, 17.25, 22.25, 27.25, 32.25, 37.25, 42.25, 47.25, 102.25 }
	local function Round(now, y)
		local centre, lo, hi = 35.25 - y, 0, math.huge
		for _, edge in ipairs(edges) do
			lo, hi = E.Narrow(lo, hi, nil, edge, centre <= edge)
		end
		tracker:Update(now, 0, y, lo, hi)
	end
	local now = 0
	for step = 0, 40 do
		now = now + 0.1
		Round(now, -10 + step * 0.5)
	end
	for step = 1, 20 do
		now = now + 0.1
		Round(now, 10 - step * 0.5)
	end
	near(tracker.distance, 35.25, "about the true distance", 0.75)
	ok(tracker.spread < 2, "and sure of it: its guesses within 2 yards")
	-- The target walks away a yard a second for 10 seconds while you walk after it, slower.
	local targetY = 35.25
	local y = 0
	for _ = 1, 100 do
		now, targetY, y = now + 0.1, targetY + 0.1, y + 0.05
		local centre, lo, hi = targetY - y, 0, math.huge
		for _, edge in ipairs(edges) do
			lo, hi = E.Narrow(lo, hi, nil, edge, centre <= edge)
		end
		tracker:Update(now, 0, y, lo, hi)
	end
	near(tracker.distance, targetY - y, "it follows a target that walks", 1.5)
	tracker:Update(now + 5, nil, nil, 32.25, 37.25)
	same({ tracker.distance, tracker.lo, tracker.hi }, { nil, 32.25, 37.25 }, "no position: the ring")
end)

test("range: the Messages page offers Range, with no IDs, and Test shows a sample", function()
	local w, ns = load()
	ns.AddRule({ event = "range", text = "" })
	OpenTab(w, "alerts", "messages")
	local row = ns.MessagesPage.Rows()[3]
	eq(row.event:GetText(), "Range")
	ok(not row.spells:IsShown(), "no IDs to enter")
	eq(row.text.Instructions.text, "Default: Out of range")
	ns.Feed.Test()
	ok(LineFor(ns, "under 5 yd"), "the sample")
	eq(LineFor(ns, "under 5 yd").icon.texture, 135812, "with Fireball's icon")
	ns.Set("icons", false)
	ns.Feed.Test()
	ok(LineFor(ns, "Out of range: under 5 yd"), "with icons off, the message's words too")
end)

test("range: with icons off, the line keeps the message's words before the distance", function()
	local w, ns = Mage()
	ns.Set("icons", false)
	w:Target({ name = "Defias Pillager", distance = 33 })
	w:CastOutOfRange(FROSTBOLT)
	Settle(w)
	same(w:FeedTexts(), { "Out of range: under 5 yd" }, "no icon to say what it's about")
	ns.Set("icons", true)
	w:MoveTarget(40)
	Poll(w)
	same(w:FeedTexts(), { "5-10 yd" }, "icons back on: the distance beside the icon")
end)
