-- The kill feed: its own frame, its own page, killing blows on players.

local ICON = "|A:classicon-mage:20:20:0:0|a "
local SWORDS = " |A:pvptalents-warmode-swords:20:21:0:0|a "
local TIM = "|cff3fc7ebTim|r"

local function Line(victim, hex)
	return ICON .. TIM .. SWORDS .. "|cff" .. hex .. victim .. "|r"
end

local function Enabled()
	local w, ns = load(nil, { killFeed = true })
	return w, ns
end

test("kill feed: off by default, its own page in the settings", function()
	local w, ns = load()
	eq(ns.db.killFeed, false)
	ok(not ns.KillFeed.Frame():IsShown(), "frame hidden")
	local setting = Option(w, "pvp", "killFeed")
	eq(setting.kind, "toggle")
	ok(PageButton(w, "pvp", "Move") and PageButton(w, "pvp", "Reset") and PageButton(w, "pvp", "Test"))
	local victim = w:NewPlayer("Grukk", "WARRIOR")
	w:Kill(victim)
	same(ns.KillFeed.Lines(), {}, "nothing while off")
	setting:SetValue(true)
	ok(ns.KillFeed.Frame():IsShown(), "switched on from the page")
	w:Kill(victim)
	same(ns.KillFeed.Lines(), { Line("Grukk", "c69b6d") })
end)

test("kill feed: your class icon and name, swords, the victim in class colour", function()
	local w, ns = Enabled()
	w:Kill(w:NewPlayer("Grukk", "WARRIOR"))
	same(ns.KillFeed.Lines(), { Line("Grukk", "c69b6d") })
	same(w:FeedTexts(), {}, "not in the status feed")
end)

test("kill feed: each new kill goes right below the last, oldest at the top", function()
	local w, ns = Enabled()
	w:Kill(w:NewPlayer("Grukk", "WARRIOR"))
	w:Advance(1)
	w:Kill(w:NewPlayer("Velyn", "PRIEST"))
	w:Advance(1)
	w:Kill(w:NewPlayer("Shank", "ROGUE"))
	same(ns.KillFeed.Lines(), { Line("Grukk", "c69b6d"), Line("Velyn", "ffffff"), Line("Shank", "fff468") })
	local frame = ns.KillFeed.Frame()
	local h = ns.Feed.LineHeight()
	local offsets = {}
	for _, child in ipairs(frame.children) do
		if child.text and child:IsShown() and child.points[1] and child.points[1][2] == frame then
			offsets[child.text.text] = child.points[1][5]
		end
	end
	eq(offsets[Line("Grukk", "c69b6d")], 0, "first kill at the top")
	eq(offsets[Line("Velyn", "ffffff")], -h, "next below it")
	eq(offsets[Line("Shank", "fff468")], -2 * h, "newest at the bottom")
	w:Advance(2)
	same(ns.KillFeed.Lines(), { Line("Velyn", "ffffff"), Line("Shank", "fff468") }, "the oldest faded first")
	w:Advance(5)
	same(ns.KillFeed.Lines(), {}, "all faded")
end)

test("kill feed: your pet's killing blows count; others' don't", function()
	local w, ns = Enabled()
	w.petGUID = "Pet-0-4372-1-1-1"
	w:Kill(w:NewPlayer("Grukk", "WARRIOR"), w.petGUID)
	same(ns.KillFeed.Lines(), { Line("Grukk", "c69b6d") }, "pet kill shown as yours")
	local friend = w:NewPlayer("Buddy", "HUNTER")
	w:Kill(w:NewPlayer("Other", "ROGUE"), friend)
	eq(#ns.KillFeed.Lines(), 1, "a party member's kill isn't yours")
end)

test("kill feed: creatures and hidden kills are left out", function()
	local w, ns = Enabled()
	w:Kill("Creature-0-4372-0-1-1234-0000000001")
	w:Kill(World.SECRET)
	w:Fire("PARTY_KILL", World.SECRET, World.SECRET)
	w:Kill("Player-4372-99999999") -- unknown to the client
	same(ns.KillFeed.Lines(), {})
	eq(#w.errors, 0)
end)

test("kill feed: Test shows samples; nothing while off", function()
	local w, ns = load()
	ns.KillFeed.Test()
	same(ns.KillFeed.Lines(), {}, "off")
	ns.Set("killFeed", true)
	w:Slash("test")
	same(ns.KillFeed.Lines(), { Line("Grakkar", "c69b6d"), Line("Velyndra", "ffffff") })
end)

test("kill feed: a frame of its own that moves and saves on its own", function()
	local w, ns = Enabled()
	local frame = ns.KillFeed.Frame()
	eq(frame.points[1][4], 0)
	eq(frame.points[1][5], 250, "default above the middle")
	ns.Mover.Unlock()
	local box = frame.children[#frame.children]
	for _, child in ipairs(frame.children) do
		if child.spec then
			box = child
		end
	end
	ok(box:IsShown(), "its mover shows")
	eq(box.label.text, "Kill Feed")
	eq(box.rows[1].text.text, Line("Grakkar", "c69b6d"), "sample kill")
	box.scripts.OnDragStart(box)
	frame.center = { 960 + 300, 540 + 200 }
	box.scripts.OnDragStop(box)
	eq(ns.db.killX, 300)
	eq(ns.db.killY, 200)
	eq(ns.db.x, 0, "the status feed didn't move")
	eq(box.coords.text, "300, 200")
	box.scripts.OnMouseUp(box, "RightButton")
	ok(not box:IsShown(), "locked")
	ok(not ns.Feed.Root().children[3]:IsShown(), "the status feed's box too")
	PageButton(w, "pvp", "Reset"):Click()
	eq(ns.db.killX, 0)
	eq(ns.db.killY, 250)
end)

test("kill feed: Edit Mode shows its mover only while the kill feed is on", function()
	local w, ns = load()
	local frame = ns.KillFeed.Frame()
	local box
	for _, child in ipairs(frame.children) do
		if child.spec then
			box = child
		end
	end
	w:Trigger("EditMode.Enter")
	ok(ns.Feed.Root().children[3]:IsShown(), "status feed mover")
	ok(not box:IsShown(), "no kill feed mover while it's off")
	ns.Set("killFeed", true)
	ok(box:IsShown(), "appears when switched on")
	w:Trigger("EditMode.Exit")
	ok(not box:IsShown())
end)

test("kill feed: the font and size follow the feed settings", function()
	local w, ns = Enabled()
	ns.Set("fontSize", 30)
	w:Kill(w:NewPlayer("Grukk", "WARRIOR"))
	local text = ns.KillFeed.Lines()[1]
	ok(text:find("|A:classicon-mage:30:30", 1, true), "icon sized to the text")
	ok(text:find("|A:pvptalents-warmode-swords:30:32", 1, true), "swords keep their shape")
end)
