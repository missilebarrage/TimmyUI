-- Move mode (/grey move, or Blizzard's Edit Mode): a line down the middle of the screen, and
-- frames dropped near it snap onto it.

-- The mover box over `frame`.
local function Box(frame)
	for _, child in ipairs(frame.children) do
		if child.spec then
			return child
		end
	end
end

-- Drags `frame` by its box and drops it with its centre at (x, y) from the screen's middle.
local function Drop(frame, x, y, before)
	local box = Box(frame)
	box.scripts.OnDragStart(box)
	frame.center = { 960 + x, 540 + y }
	if before then
		before(box)
	end
	box.scripts.OnDragStop(box)
	return box
end

test("move mode: a line down the middle of the screen while the boxes show", function()
	local w, ns = load()
	local middle = ns.Mover.MiddleLine()
	ok(not middle:IsShown(), "not before")
	ns.Mover.Unlock()
	ok(middle:IsShown(), "with /grey move")
	local top, bottom = middle.line.points[1], middle.line.points[2]
	same({ top[1], top[3], top[4] }, { "TOP", "TOP", 0 })
	same({ bottom[1], bottom[3], bottom[4] }, { "BOTTOM", "BOTTOM", 0 })
	eq(top[2], w.env.UIParent, "the screen's middle")
	eq(middle.line.w, 1, "thin")
	same(middle.line.color, { 0.35, 0.7, 1, 0.5 }, "the boxes' blue")
	ns.Mover.Lock()
	ok(not middle:IsShown(), "gone with the boxes")
	w:Trigger("EditMode.Enter")
	ok(middle:IsShown(), "in Blizzard's Edit Mode too")
	w:Trigger("EditMode.Exit")
	ok(not middle:IsShown())
end)

test("move mode: a frame dropped near the middle snaps onto it; the line lights up first", function()
	local _, ns = load()
	ns.Mover.Unlock()
	local feed = ns.Feed.Root()
	local middle = ns.Mover.MiddleLine()
	Drop(feed, 12, 150, function(box)
		box.scripts.OnUpdate(box, 0.01)
		same(middle.line.color, { 1, 1, 1, 0.95 }, "lit while a drop would snap")
		eq(middle.line.w, 2)
	end)
	eq(ns.db.x, 0, "centred")
	eq(ns.db.y, 150, "up and down as dropped")
	eq(feed.points[1][4], 0, "placed there")
	same(middle.line.color, { 0.35, 0.7, 1, 0.5 }, "back to blue")
	eq(Box(feed).coords.text, "0, 150")
	Drop(feed, -16, 150)
	eq(ns.db.x, 0, "from the left too")
	Drop(feed, 40, 150, function(box)
		box.scripts.OnUpdate(box, 0.01)
		same(middle.line.color, { 0.35, 0.7, 1, 0.5 }, "too far: not lit")
	end)
	eq(ns.db.x, 40, "farther away it stays where dropped")
end)

test("move mode: every frame snaps (the loot panel, the kill feed)", function()
	local _, ns = load()
	ns.Set("killFeed", true)
	ns.Mover.Unlock()
	Drop(ns.LootRolls.Frame(), -9, 200)
	eq(ns.db.lootX, 0)
	eq(ns.db.lootY, 200)
	Drop(ns.KillFeed.Frame(), 5, -100)
	eq(ns.db.killX, 0)
	eq(ns.db.killY, -100)
end)
