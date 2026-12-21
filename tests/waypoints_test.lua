-- Waypoints: /way, the arrow, the map marker, Blizzard's map pin and TomTom's waypoint call.
-- The player starts in the middle of Elwynn Forest (1429; 1500 x 1000 yards), facing north.

local PLACE, REMOVE, ARRIVE = 170269, 170273, 3175

local function Way(w, text)
	w.env.SlashCmdList.TIMMYUIWAY(text)
end

local function Said(w, text)
	for _, line in ipairs(w.printed) do
		if line:find(text, 1, true) then
			return true
		end
	end
	return false
end

local function Arrow(ns)
	return ns.WayArrow.Parts()
end

local function Copy(t)
	if type(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in pairs(t) do
		out[k] = Copy(v)
	end
	return out
end

test("waypoints: /way's words, as guides and Wowhead write them", function()
	local _, ns = load()
	local P = ns.WayParse.Waypoint
	local function Is(text, x, y, extra)
		local way = P(text)
		ok(way, text)
		eq(way.x, x, text .. " x")
		eq(way.y, y, text .. " y")
		extra = extra or {}
		eq(way.map, extra.map, text .. " map")
		eq(way.zone, extra.zone, text .. " zone")
		eq(way.title, extra.title, text .. " title")
	end
	Is("42.5 61.3", 42.5, 61.3)
	Is("42.5, 61.3 Hogger", 42.5, 61.3, { title = "Hogger" })
	Is("42.5,61.3", 42.5, 61.3)
	Is("42,61", 42, 61)
	Is("42,5 61,3", 42.5, 61.3)
	Is("42,5, 61,3 Name", 42.5, 61.3, { title = "Name" })
	Is("Elwynn Forest 42.5 61.3 Hogger", 42.5, 61.3, { zone = "Elwynn Forest", title = "Hogger" })
	Is("#1429 42.5 61.3 Hogger", 42.5, 61.3, { map = 1429, title = "Hogger" })
	Is("1429 42 61", 42, 61, { map = 1429 })
	Is("Elwynn Forest, 42.5, 61.3, Hogger, the Big", 42.5, 61.3, { zone = "Elwynn Forest", title = "Hogger, the Big" })
	Is("42 61 2nd boss", 42, 61, { title = "2nd boss" })
	Is("75.9 75.3, and go down", 75.9, 75.3, { title = "and go down" })
	Is("(42.5, 61.3)", 42.5, 61.3)
	Is("42.5 61.3.", 42.5, 61.3)
	Is("[42.5, 61.3] Hogger", 42.5, 61.3, { title = "Hogger" })
	Is("42,5 61 Hogger", 42.5, 61, { title = "Hogger" })
	Is("42 61,3", 42, 61.3)
	Is("42.5 61,3", 42.5, 61.3)
	Is("#1429 42,5 61 Spot", 42.5, 61, { map = 1429, title = "Spot" })
	Is("42,61 Hogger", 42, 61, { title = "Hogger" })
	Is(".5 99.9", 0.5, 99.9)
	eq(P("150 20"), nil, "off the map")
	eq(P("420 61"), nil)
	eq(P("Stormwind"), nil, "no coordinates")
	eq(P(""), nil)
	eq(P("Hogger 42"), nil)
end)

test("waypoints: /way x y title sets a waypoint in your zone, and the arrow points there", function()
	local w, ns = load()
	Way(w, "52.5 50 Hogger")
	local way = ns.Waypoints.Current()
	eq(way.map, 1429, "your zone")
	eq(way.x, 52.5)
	eq(way.y, 50)
	eq(way.title, "Hogger")
	ok(Said(w, "Waypoint: Hogger (Elwynn Forest 52.5, 50.0), 38 yd away."), "said where and how far")
	same(w.sounds, { PLACE })
	local parts = Arrow(ns)
	ok(parts.holder:IsShown(), "the arrow shows")
	near(parts.arrow:GetRotation(), -math.pi / 2, "pointing right: it is east of you, and you face north")
	ok(parts.arrow:IsDesaturated(), "the game's arrow, grayed to be tinted")
	eq(parts.title.text, "Hogger")
	eq(parts.distance.text, "38 yd")
	eq(parts.title.font.path, ns.Fonts.Path(), "TimmyUI's font")
	eq(parts.title.font.size, 13)
	eq(#w.errors, 0)
end)

test("waypoints: the arrow is green when you face the waypoint, red when it's behind you", function()
	local w, ns = load()
	Way(w, "52.5 50")
	local arrow = Arrow(ns).arrow
	w.facing = 3 * math.pi / 2 -- east
	ns.WayArrow.Refresh()
	near(arrow:GetRotation(), -2 * math.pi, "straight ahead")
	local r, g = arrow:GetVertexColor()
	ok(g > 0.9 and r < 0.4, "green")
	w.facing = math.pi / 2 -- west
	ns.WayArrow.Refresh()
	r, g = arrow:GetVertexColor()
	ok(r > 0.9 and g < 0.4, "red")
	w.facing = 0 -- north: it is to your right
	ns.WayArrow.Refresh()
	r, g = arrow:GetVertexColor()
	ok(r > 0.9 and g > 0.7, "yellow")
end)

test("waypoints: zones by name or map ID", function()
	local w, ns = load()
	Way(w, "Stormwind City 40 60")
	eq(ns.Waypoints.Current().map, 1453)
	Way(w, "stormwind 40 60")
	eq(ns.Waypoints.Current().map, 1453, "the start of a name, any case")
	Way(w, "Elwynn Forest: 42.5, 61.3")
	eq(ns.Waypoints.Current().map, 1429, "punctuation doesn't matter")
	Way(w, "#1426 10 20 Kharanos")
	eq(ns.Waypoints.Current().map, 1426)
	eq(ns.Waypoints.Current().title, "Kharanos")
	Way(w, "barrens 50 50")
	eq(ns.Waypoints.Current().map, 1413, "a part of a name (The Barrens)")
	Way(w, "Northrend 1 1")
	ok(Said(w, 'No zone called "Northrend".'))
	Way(w, "d 1 1")
	ok(Said(w, '"d" could be: Darkshore, Dun Morogh. Type more of the name.'))
	Way(w, "#9999 1 1")
	ok(Said(w, "No map #9999."))
	eq(ns.Waypoints.Current().map, 1413, "a bad name leaves the waypoint")
end)

test("waypoints: in a cave, /way x y means the zone around it", function()
	local w, ns = load()
	w:PlacePlayer(90001, 0.5, 0.5)
	Way(w, "10 10")
	eq(ns.Waypoints.Current().map, 1429, "guides give zone coordinates")
end)

test("waypoints: reaching the waypoint drops it, once you have been away from it", function()
	local w, ns = load()
	Way(w, "50.5 50 Camp") -- 7.5 yards away: set where you stand
	ns.WayArrow.Refresh()
	ok(ns.Waypoints.Current(), "not reached before you have left")
	w:PlacePlayer(1429, 0.4, 0.5) -- 157 yards
	ns.WayArrow.Refresh()
	ok(ns.Waypoints.Current())
	w:PlacePlayer(1429, 0.502, 0.5) -- 4.5 yards
	ns.WayArrow.Refresh()
	eq(ns.Waypoints.Current(), nil, "arrived")
	ok(Said(w, "Arrived: Camp."))
	eq(w.sounds[#w.sounds], ARRIVE)
	ok(not Arrow(ns).holder:IsShown(), "the arrow goes")
	eq(w.env.TimmyUIDB.savedWaypoints[w.playerGUID], nil, "and the saved one")
end)

test("waypoints: where no direction can be given, the arrow names the zone", function()
	local w, ns = load()
	Way(w, "Darkshore 50 50 Grove")
	local parts = Arrow(ns)
	ok(parts.holder:IsShown())
	ok(not parts.arrow:IsShown(), "another continent: no arrow")
	eq(parts.title.text, "Grove")
	eq(parts.distance.text, "In Darkshore")
	Way(w, "40 60")
	w.player.instance = true -- the game gives no position in an instance
	ns.WayArrow.Refresh()
	ok(not parts.arrow:IsShown())
	eq(parts.distance.text, "In Elwynn Forest")
	eq(parts.title.text, "Elwynn Forest", "no title: the zone's name")
end)

test("waypoints: left-click the arrow for the map, right-click to drop the waypoint", function()
	local w, ns = load()
	Way(w, "40 60")
	local button = Arrow(ns).button
	button.scripts.OnClick(button, "LeftButton")
	eq(w.openedMap, 1429, "the world map at the waypoint")
	w.openedMap = nil
	w:EnterCombat()
	button.scripts.OnClick(button, "LeftButton")
	eq(w.openedMap, nil, "not in a fight")
	w:LeaveCombat()
	button.scripts.OnClick(button, "RightButton")
	eq(ns.Waypoints.Current(), nil)
	ok(Said(w, "Waypoint removed."))
	eq(w.sounds[#w.sounds], REMOVE)
	Way(w, "clear")
	ok(Said(w, "No waypoint to remove."))
end)

test("waypoints: each character's waypoint is kept over /reload", function()
	local w, ns = load()
	Way(w, "40 60 Spot")
	local saved = Copy(w.env.TimmyUIDB)
	local mine = saved.savedWaypoints[w.playerGUID]
	ok(mine, "kept for this character")
	eq(mine.title, "Spot")
	local w2, ns2 = load(nil, Copy(saved))
	local way = ns2.Waypoints.Current()
	ok(way, "back after a reload")
	eq(way.title, "Spot")
	eq(way.map, 1429)
	ok(Arrow(ns2).holder:IsShown())
	eq(#w2.errors, 0)
	local alt = "Player-4372-00000099"
	local other = Copy(saved)
	other.savedWaypoints = { [alt] = Copy(mine) }
	local w3, ns3 = load(nil, other)
	eq(ns3.Waypoints.Current(), nil, "another character's isn't yours")
	Way(w3, "10 10 Mine")
	eq(w3.env.TimmyUIDB.savedWaypoints[alt].title, "Spot", "and yours doesn't replace theirs")
	eq(w3.env.TimmyUIDB.savedWaypoints[w3.playerGUID].title, "Mine")
	local broken = Copy(saved)
	broken.savedWaypoints[w.playerGUID].x = 400
	local w4, ns4 = load(nil, broken)
	eq(ns4.Waypoints.Current(), nil, "a broken one is dropped")
	eq(w4.env.TimmyUIDB.savedWaypoints[w.playerGUID], nil)
	eq(ns.Waypoints.Current().title, "Spot")
end)

test("waypoints: the arrow follows Blizzard's map pin", function()
	local w, ns = load()
	w:SetUserWaypoint(1426, 0.3, 0.4) -- Ctrl+click on the world map
	local way = ns.Waypoints.Current()
	eq(way.map, 1426)
	near(way.x, 30)
	near(way.y, 40)
	eq(way.from, "pin")
	ok(Arrow(ns).holder:IsShown())
	w:SetUserWaypoint(nil)
	eq(ns.Waypoints.Current(), nil, "the pin removed: so is the waypoint")
	Way(w, "40 60 Mine")
	w:SetUserWaypoint(nil)
	eq(ns.Waypoints.Current().title, "Mine", "a /way waypoint stays")
end)

test("waypoints: addons using TomTom's waypoint call lead the arrow while TomTom isn't loaded", function()
	local w, ns = load()
	local TomTom = w.env.TomTom
	ok(TomTom and TomTom.AddWaypoint and TomTom.RemoveWaypoint, "TomTom's call answered")
	local uid = TomTom:AddWaypoint(1429, 0.4, 0.6, { title = "Hogger", from = "Questie", crazy = true })
	same({ uid[1], uid[2], uid[3] }, { 1429, 0.4, 0.6 })
	eq(uid.title, "Hogger")
	eq(uid.from, "Questie")
	eq(ns.Waypoints.Current().title, "Hogger")
	TomTom:RemoveWaypoint({ 1426, 0.4, 0.6, title = "Hogger" })
	ok(ns.Waypoints.Current(), "another waypoint: kept")
	TomTom:RemoveWaypoint(Copy(uid)) -- as Questie hands it back from its saved variables
	eq(ns.Waypoints.Current(), nil)
	eq(TomTom:AddWaypoint(1429, 4, 6), nil, "off the map")
end)

test("waypoints: with TomTom loaded, /way is TomTom's", function()
	local w, ns = load({
		addons = {
			{ name = "TimmyUI", loaded = true, kb = 1500 },
			{ name = "TomTom", loaded = true, kb = 900 },
		},
	})
	eq(w.env.SlashCmdList.TIMMYUIWAY, nil, "no /way of TimmyUI's")
	ok(Said(w, "TomTom addon is loaded"))
	eq(ns.Waypoints.Enabled(), false)
	w:SetUserWaypoint(1426, 0.3, 0.4)
	eq(ns.Waypoints.Current(), nil, "nothing followed")
end)

test("waypoints: switched off, no arrow or marker until switched on again", function()
	local w, ns = load()
	Way(w, "40 60 Spot")
	w:ShowWorldMap(1429)
	ns.Set("waypoints", false)
	ok(not Arrow(ns).holder:IsShown(), "no arrow")
	ok(not ns.WayMarker.Frame():IsShown(), "no marker")
	Way(w, "10 10")
	ok(Said(w, "Waypoints are off"))
	eq(w.env.TomTom, nil, "TomTom's call not answered: addons fall back to what they do without it")
	ns.Set("waypoints", true)
	ok(w.env.TomTom and w.env.TomTom.AddWaypoint, "answered again")
	ok(Arrow(ns).holder:IsShown(), "the waypoint is still there")
	ok(ns.WayMarker.Frame():IsShown())
	ok(Option(w, "waypoints", "waypoints"), "on the Waypoints page")
end)

test("waypoints: the marker on the world map, on the zone's map and the continent's", function()
	local w, ns = load()
	Way(w, "40 60 Spot")
	local marker = ns.WayMarker.Frame()
	ok(not marker:IsShown(), "the map is closed")
	w:ShowWorldMap(1429)
	ok(marker:IsShown())
	local canvas = w.env.WorldMapFrame:GetCanvas()
	local point, rel, relPoint, x, y = marker:GetPoint(1)
	same({ point, relPoint }, { "CENTER", "TOPLEFT" })
	eq(rel, canvas)
	near(x, 400)
	near(y, -420)
	eq(marker.scale, 1)
	eq(marker.mouse, false, "the mouse goes through to the map and the icons under it")
	w:ShowWorldMap(1415) -- Eastern Kingdoms
	ok(marker:IsShown(), "on the continent too")
	x, y = select(4, marker:GetPoint(1))
	near(x, 575)
	near(y, -392)
	w:ShowWorldMap(1414) -- Kalimdor
	ok(not marker:IsShown(), "not on another continent")
	w:ShowWorldMap(947)
	ok(not marker:IsShown(), "nor on the world map")
	w:ShowWorldMap(1429, 2) -- zoomed in
	ok(marker:IsShown())
	eq(marker.scale, 0.5, "the same size on the screen")
	x, y = select(4, marker:GetPoint(1))
	near(x, 800)
	near(y, -840)
	Way(w, "clear")
	ok(not marker:IsShown(), "gone with the waypoint")
end)

test("waypoints: a world map loaded later gets the marker too", function()
	local w, ns = load({ worldMapLater = true })
	Way(w, "40 60")
	eq(ns.WayMarker.Frame(), nil)
	w:LoadWorldMap()
	w:ShowWorldMap(1429)
	ok(ns.WayMarker.Frame():IsShown())
end)

test("waypoints: /way alone says where you are, as a /way line", function()
	local w, ns = load()
	Way(w, "")
	ok(Said(w, "You are at: /way #1429 50.0 50.0"))
	ok(Said(w, "/way clear"), "and how to use it")
	Way(w, "40 60 Spot")
	w.printed = {}
	Way(w, "")
	ok(Said(w, "Waypoint: Spot (Elwynn Forest 40.0, 60.0)."))
	eq(ns.Waypoints.Current().title, "Spot")
end)

test("waypoints: chat lines wait for the end of a fight", function()
	local w = load()
	w:EnterCombat()
	Way(w, "40 60 Spot")
	ok(not Said(w, "Waypoint: Spot"), "held during the fight")
	w:LeaveCombat()
	ok(Said(w, "Waypoint: Spot"), "said after it")
end)

test("waypoints: what players call some zones", function()
	local w, ns = load()
	Way(w, "sw 40 60")
	eq(ns.Waypoints.Current().map, 1453, "SW: Stormwind City, not Swamp of Sorrows")
	Way(w, "EPL 40 60")
	eq(ns.Waypoints.Current().map, 1423)
	Way(w, "Warsong Gulch 50 50")
	eq(ns.Waypoints.Current().map, 1460, "a battleground by its name")
end)

test("waypoints: flying over it on a flight path isn't arriving", function()
	local w, ns = load()
	Way(w, "60 50 Inn")
	ns.WayArrow.Refresh() -- 150 yards: away
	w.takeoffAt = w.now -- on a flight path
	w:PlacePlayer(1429, 0.6, 0.5)
	ns.WayArrow.Refresh()
	ok(ns.Waypoints.Current(), "still there")
	w.takeoffAt = nil -- landed on it
	ns.WayArrow.Refresh()
	eq(ns.Waypoints.Current(), nil)
end)

test("waypoints: in a phased copy of a zone the arrow still points", function()
	local w, ns = load()
	w:PlacePlayer(1423, 0.5, 0.5)
	w.player.phase = 2868 -- Eastern Plaguelands (Scarlet Raid Phase)
	Way(w, "52.5 50")
	local parts = Arrow(ns)
	ok(parts.arrow:IsShown(), "the zone's continent counts")
	eq(parts.distance.text, "38 yd")
end)

test("waypoints: the marker sits above other map icons", function()
	local w, ns = load()
	Way(w, "40 60")
	w:ShowWorldMap(1429)
	eq(ns.WayMarker.Frame():GetFrameStrata(), "HIGH", "at least HIGH, like other addons' map icons")
	w.env.WorldMapFrame:SetFrameStrata("FULLSCREEN")
	w:ShowWorldMap(1415)
	eq(ns.WayMarker.Frame():GetFrameStrata(), "FULLSCREEN", "never below the map")
end)

test("waypoints: a zone before a battleground of the same start", function()
	local w, ns = load()
	Way(w, "alterac 12.5 51.8 Dalaran")
	eq(ns.Waypoints.Current().map, 1416, "Alterac Mountains, not Alterac Valley")
	Way(w, "arathi 46 45")
	eq(ns.Waypoints.Current().map, 1417)
	Way(w, "alterac valley 50 50")
	eq(ns.Waypoints.Current().map, 1459, "the battleground by its full name")
	Way(w, "arathi b 50 50")
	eq(ns.Waypoints.Current().map, 1461)
	Way(w, "warsong 50 50")
	eq(ns.Waypoints.Current().map, 1460, "the only map of that start")
end)

test("waypoints: TomTom's way of clearing works too", function()
	local w, ns = load()
	for _, words in ipairs({ "reset all", "RESET   ALL", "arrow clear", "clear" }) do
		Way(w, "40 60 Spot")
		Way(w, words)
		eq(ns.Waypoints.Current(), nil, words)
	end
end)

test("waypoints: the usage has the addon's name once", function()
	local w = load()
	Way(w, "help")
	for _, line in ipairs(w.printed) do
		local _, count = line:gsub("Grey Tools", "")
		ok(count <= 1, line)
	end
	ok(Said(w, "/way clear"))
end)

test("waypoints: off at login, TomTom's call isn't answered", function()
	local w = load(nil, { waypoints = false })
	eq(w.env.TomTom, nil, "TimmyTools prints coordinates, Questie hides its entries")
end)

test("waypoints: the marker gives way to the game's own pin on the same spot", function()
	local w, ns = load()
	w:ShowWorldMap(1429)
	w:SetUserWaypoint(1429, 0.4, 0.6) -- Ctrl+click on the world map
	eq(ns.Waypoints.Current().from, "pin")
	ok(not ns.WayMarker.Frame():IsShown(), "the game's pin shows it, with its own tooltip")
	Way(w, "40 60 Spot") -- the same spot by /way
	ok(not ns.WayMarker.Frame():IsShown())
	w:SetUserWaypoint(nil) -- the game's pin removed
	ok(ns.WayMarker.Frame():IsShown(), "TimmyUI's marker shows it again")
	eq(ns.Waypoints.Current().title, "Spot")
end)

test("waypoints: the game's pin moved or removed while off is caught up on", function()
	local w, ns = load()
	w:SetUserWaypoint(1426, 0.3, 0.4)
	ns.Set("waypoints", false)
	w:SetUserWaypoint(1429, 0.7, 0.7) -- moved while off
	ns.Set("waypoints", true)
	local way = ns.Waypoints.Current()
	eq(way.map, 1429, "follows where the pin is now")
	near(way.x, 70)
	ns.Set("waypoints", false)
	w:SetUserWaypoint(nil) -- removed while off
	ns.Set("waypoints", true)
	eq(ns.Waypoints.Current(), nil, "gone with the pin")
end)

test("waypoints: a reached pin doesn't come back, and a /way set after a pin stays", function()
	local w, ns = load()
	w:SetUserWaypoint(1429, 0.52, 0.5)
	ns.WayArrow.Refresh()
	w:PlacePlayer(1429, 0.4, 0.5)
	ns.WayArrow.Refresh()
	w:PlacePlayer(1429, 0.519, 0.5)
	ns.WayArrow.Refresh()
	eq(ns.Waypoints.Current(), nil, "arrived (the game's pin stays on the map)")
	-- A /reload: the game's pin is still there when TimmyUI starts.
	local function Reload(sv)
		local again = World.new()
		again.userWaypoint = w.userWaypoint
		again:Load(ROOT, Copy(sv))
		return again, again.ns
	end
	local w2, ns2 = Reload(w.env.TimmyUIDB)
	eq(ns2.Waypoints.Current(), nil, "the same pin, already reached: not followed again")
	Way(w2, "10 10 Later")
	local w3, ns3 = Reload(w2.env.TimmyUIDB)
	eq(ns3.Waypoints.Current().title, "Later", "a /way set after the pin stays")
	eq(#w2.errors + #w3.errors, 0)
end)

test("waypoints: a pin placed before login leads the arrow", function()
	local first = World.new()
	first.userWaypoint = { uiMapID = 1426, position = first.env.CreateVector2D(0.3, 0.4) }
	first:Load(ROOT)
	local way = first.ns.Waypoints.Current()
	ok(way and way.map == 1426, "followed at login")
	eq(#first.errors, 0)
end)

local function WayBox(w)
	for _, child in ipairs(w.env.TimmyUIWayAnchor.children) do
		if child.spec then
			return child
		end
	end
end

test("waypoints: the arrow is moved like the other frames, and Reset puts it back", function()
	local w, ns = load()
	local anchor = w.env.TimmyUIWayAnchor
	local p = anchor.points[1]
	same({ p[1], p[3], p[4], p[5] }, { "CENTER", "CENTER", 25, -392 }, "where TomTom's arrow was")
	eq(p[2], w.env.UIParent)
	local box = WayBox(w)
	ok(box and not box:IsShown(), "hidden until unlocked")
	PageButton(w, "waypoints", "Move"):Click()
	ok(box:IsShown(), "a box to drag, waypoint or not")
	eq(box.label.text, "Waypoint arrow")
	eq(box.points[1][2], anchor)
	anchor.center = { 960 + 50, 540 - 300 }
	box.scripts.OnDragStop(box)
	eq(ns.db.wayX, 50)
	eq(ns.db.wayY, -300)
	ns.Set("waypoints", false)
	ok(not box:IsShown(), "no box while waypoints are off")
	ns.Set("waypoints", true)
	PageButton(w, "waypoints", "Reset"):Click()
	eq(ns.db.wayX, 25)
	eq(ns.db.wayY, -392)
	eq(anchor.points[1][4], 25)
	eq(anchor.points[1][5], -392, "back in place")
	eq(#w.errors, 0)
end)

test("waypoints: Shift+click on the world map sets the waypoint there", function()
	local w, ns = load()
	w:ShowWorldMap(1429)
	w:ClickMap(0.4, 0.6)
	local way = ns.Waypoints.Current()
	ok(way, "set")
	eq(way.map, 1429)
	near(way.x, 40)
	near(way.y, 60)
	eq(way.from, "map")
	ok(Said(w, "Waypoint: Elwynn Forest 40.0, 60.0, "), "said where")
	eq(w.sounds[#w.sounds], PLACE)
	ok(Arrow(ns).holder:IsShown(), "the arrow leads there")
end)

test("waypoints: Shift+click on an icon puts the waypoint on it, with its name", function()
	local w, ns = load()
	w:ShowWorldMap(1429)
	local icon = w:MapIcon(0.3, 0.2)
	w.tooltipShown, w.tooltipOwner, w.tooltipTitle = true, icon, "|cffffd200Marshal Dughan|r"
	w:ClickMap(0.305, 0.207, icon) -- a little off its middle
	local way = ns.Waypoints.Current()
	near(way.x, 30, "the icon's middle")
	near(way.y, 20)
	eq(way.title, "Marshal Dughan", "named as its tooltip names it")
	w:Advance(2)
	w.tooltipOwner = w:MapIcon(0.9, 0.9) -- the tooltip of something else
	w:ClickMap(0.3, 0.2, icon)
	eq(ns.Waypoints.Current().title, nil, "no name from another tooltip")
	local big = w:MapIcon(0.5, 0.5, 300) -- not an icon: the spot clicked
	w:ClickMap(0.62, 0.41, big)
	near(ns.Waypoints.Current().x, 62)
	near(ns.Waypoints.Current().y, 41)
end)

test("waypoints: Shift+click on a continent's map puts the waypoint on the zone's map", function()
	local w, ns = load()
	w:ShowWorldMap(1415) -- Eastern Kingdoms: Elwynn Forest spans x 0.5-0.6875, y 0.5-0.6
	w:ClickMap(0.55, 0.56)
	local way = ns.Waypoints.Current()
	eq(way.map, 1429, "Elwynn Forest")
	near(way.x, 26.67, nil, 0.01)
	near(way.y, 60, nil, 0.01)
	ns.Waypoints.Clear()
	w:ShowWorldMap(947) -- the world's map: no place there
	w:ClickMap(0.5, 0.5)
	eq(ns.Waypoints.Current(), nil)
end)

test("waypoints: other clicks on the map, and clicks off it, set nothing", function()
	local w, ns = load()
	w:ClickMap(0.4, 0.6) -- the map is closed
	eq(ns.Waypoints.Current(), nil, "map closed")
	w:ShowWorldMap(1429)
	w:ClickMap(0.4, 0.6, nil, { shift = false })
	w:ClickMap(0.4, 0.6, nil, { shift = true, ctrl = true }) -- other addons' Ctrl+Shift
	w:ClickMap(0.4, 0.6, nil, { shift = true, alt = true })
	w:ClickMap(0.4, 0.6, nil, { shift = true, button = "RightButton" })
	eq(ns.Waypoints.Current(), nil, "Shift and the left button only")
	local overlay = w:CreateFrame("Button", nil, w.env.WorldMapFrame) -- a button over the map
	w:ClickMap(0.4, 0.6, overlay)
	eq(ns.Waypoints.Current(), nil, "not the map's own buttons")
	w.chatWindow = {}
	w:ClickMap(0.4, 0.6)
	eq(ns.Waypoints.Current(), nil, "not while typing in chat (Shift+click links things)")
	w.chatWindow = nil
	ns.Set("wayShiftClick", false)
	w:ClickMap(0.4, 0.6)
	eq(ns.Waypoints.Current(), nil, "switched off")
	ns.Set("wayShiftClick", true)
	ns.Set("waypoints", false)
	w:ClickMap(0.4, 0.6)
	ns.Set("waypoints", true)
	eq(ns.Waypoints.Current(), nil, "waypoints off")
	w:ClickMap(0.4, 0.6)
	ok(ns.Waypoints.Current(), "and on again")
	ok(Option(w, "waypoints", "wayShiftClick"), "a switch on the Waypoints page")
end)

test("waypoints: Shift+clicking Questie's quest giver says once that Questie asks too", function()
	local w, ns = load()
	w:ShowWorldMap(1429)
	local giver = w:MapIcon(0.3, 0.2)
	giver.data = { Type = "available", Id = 7 }
	w:ClickMap(0.3, 0.2, giver)
	ok(ns.Waypoints.Current(), "the waypoint is set")
	ok(Said(w, "Questie also asks whether to hide the quest"), "said why Questie asks")
	local count = #w.printed
	w:ClickMap(0.3, 0.2, giver)
	local notes = 0
	for i = count + 1, #w.printed do
		if w.printed[i]:find("Questie also asks", 1, true) then
			notes = notes + 1
		end
	end
	eq(notes, 0, "once")
end)

test("waypoints: one click answered twice (a TimmyTools cave entrance) is placed once", function()
	local w, ns = load()
	w:ShowWorldMap(1429)
	local cave = w:MapIcon(0.3, 0.2)
	w:ClickMap(0.3, 0.2, cave) -- TimmyUI's Shift+click
	w.env.TomTom:AddWaypoint(1429, 0.3, 0.2, { title = "Jasperlode Mine entrance", from = "TimmyTools" })
	eq(ns.Waypoints.Current().title, "Jasperlode Mine entrance", "the cave's name")
	local placed = 0
	for _, sound in ipairs(w.sounds) do
		if sound == PLACE then
			placed = placed + 1
		end
	end
	eq(placed, 1, "one sound")
	w:Advance(2)
	Way(w, "30 20 Again")
	eq(ns.Waypoints.Current().title, "Again", "later, the same spot is placed as usual")
	eq(w.sounds[#w.sounds], PLACE)
end)

test("waypoints: released, your corpse is the waypoint; alive again, the one before comes back", function()
	local w, ns = load()
	Way(w, "52.5 50 Hogger")
	w:PlacePlayer(1429, 0.4, 0.6)
	w:Die()
	eq(ns.Waypoints.Current().title, "Hogger", "nothing yet while dead")
	w:Release(1436, 0.5, 0.2) -- a ghost at Westfall's graveyard
	local way = ns.Waypoints.Current()
	eq(way.title, "Your corpse")
	eq(way.map, 1429, "where you died")
	near(way.x, 40)
	near(way.y, 60)
	ok(Said(w, "Waypoint: Your corpse (Elwynn Forest 40.0, 60.0)"))
	ok(Arrow(ns).holder:IsShown(), "the arrow leads back")
	eq(w.env.TimmyUIDB.savedWaypoints[w.playerGUID].title, "Hogger", "the corpse isn't kept, Hogger is")
	w:ShowWorldMap(1429)
	ok(not ns.WayMarker.Frame():IsShown(), "the game's corpse icon shows it")
	w:PlacePlayer(1429, 0.401, 0.6) -- at the corpse
	ns.WayArrow.Refresh()
	eq(ns.Waypoints.Current().title, "Your corpse", "still there until you are alive")
	w:Revive()
	eq(ns.Waypoints.Current().title, "Hogger", "the waypoint from before")
	ok(Said(w, "Waypoint: Hogger"))
	ok(ns.WayMarker.Frame():IsShown())
end)

test("waypoints: the corpse waypoint goes on its own when there was none before", function()
	local w, ns = load()
	w:Die()
	w:Release()
	eq(ns.Waypoints.Current().title, "Your corpse")
	w:Revive()
	eq(ns.Waypoints.Current(), nil)
end)

test("waypoints: a corpse in the next zone is found on the continent's map", function()
	local w, ns = load()
	w:PlacePlayer(1436, 0.5, 0.5) -- dies in Westfall
	w:Die()
	w:Release(1429, 0.5, 0.5) -- the graveyard is in Elwynn Forest
	local way = ns.Waypoints.Current()
	eq(way.map, 1436, "Westfall")
	near(way.x, 50, nil, 0.01)
	near(way.y, 50, nil, 0.01)
end)

test("waypoints: a corpse the game doesn't place yet is looked for again", function()
	local w, ns = load()
	w:Die()
	w:Release(nil, nil, nil, true)
	eq(ns.Waypoints.Current(), nil, "not yet")
	w.corpse = { map = 1429, x = 0.3, y = 0.3 }
	w:Advance(1.1)
	eq(ns.Waypoints.Current().title, "Your corpse", "found a second later")
end)

test("waypoints: your corpse is found again after a /reload as a ghost", function()
	local w, ns = load()
	Way(w, "52.5 50 Hogger")
	w:Die()
	w:Release()
	local again = World.new()
	again.ghost, again.corpse = true, w.corpse
	again:Load(ROOT, Copy(w.env.TimmyUIDB))
	eq(again.ns.Waypoints.Current().title, "Your corpse")
	again:Revive()
	eq(again.ns.Waypoints.Current().title, "Hogger", "and the one before after it")
	eq(#again.errors, 0)
	eq(ns.Waypoints.Current().title, "Your corpse")
end)

test("waypoints: brought back before releasing, or a waypoint of your own as a ghost: left alone", function()
	local w, ns = load()
	Way(w, "52.5 50 Hogger")
	w:Die()
	w:Resurrected()
	eq(ns.Waypoints.Current().title, "Hogger", "no corpse waypoint")
	w:Die()
	w:Release()
	Way(w, "10 10 Mine")
	w:Revive()
	eq(ns.Waypoints.Current().title, "Mine", "yours stays")
end)

test("waypoints: Lead to your corpse switched off, on again", function()
	local w, ns = load()
	Way(w, "52.5 50 Hogger")
	w:Die()
	w:Release()
	ns.Set("wayCorpse", false)
	eq(ns.Waypoints.Current().title, "Hogger", "the one before, back")
	ns.Set("wayCorpse", true)
	eq(ns.Waypoints.Current().title, "Your corpse", "a ghost still: the corpse again")
	ok(Option(w, "waypoints", "wayCorpse"), "a switch on the Waypoints page")
	ns.Set("wayCorpse", false)
	w:Revive()
	w:Die()
	w:Release()
	eq(ns.Waypoints.Current().title, "Hogger", "off: no corpse waypoint")
end)

test("waypoints: Shift+click on a zoomed map, on the spot and on icons", function()
	local w, ns = load()
	w:ShowWorldMap(1429, 2)
	w:ClickMap(0.4, 0.6)
	near(ns.Waypoints.Current().x, 40, "the spot, zoomed in")
	near(ns.Waypoints.Current().y, 60)
	w:Advance(2)
	local icon = w:MapIcon(0.3, 0.2) -- an addon's icon, zoomed with the map
	w:ClickMap(0.302, 0.203, icon)
	near(ns.Waypoints.Current().x, 30, "its middle")
	near(ns.Waypoints.Current().y, 20)
	w:Advance(2)
	local pin = w:MapIcon(0.71, 0.33, 30, true) -- a map pin of the game's kind
	w:ClickMap(0.712, 0.334, pin)
	near(ns.Waypoints.Current().x, 71, "its own place")
	near(ns.Waypoints.Current().y, 33)
end)

test("waypoints: Shift+click leaves the game's own pin its Shift+click", function()
	local w, ns = load()
	w:ShowWorldMap(1429)
	w:SetUserWaypoint(1429, 0.4, 0.6)
	local gamePin = w:MapIcon(0.4, 0.6, 30, true)
	gamePin.pinTemplate = "WaypointLocationPinTemplate"
	w.tooltipShown, w.tooltipOwner, w.tooltipTitle = true, gamePin, "Map Pin Sharing"
	w:ClickMap(0.4, 0.6, gamePin)
	local way = ns.Waypoints.Current()
	eq(way.from, "pin", "still following the game's pin")
	eq(way.title, nil, "not renamed")
end)

test("waypoints: a Shift+drag pans the map, it doesn't set a waypoint", function()
	local w, ns = load()
	w:ShowWorldMap(1429, 2)
	w:ClickMap(0.4, 0.6, nil, { shift = true, drag = 30 })
	eq(ns.Waypoints.Current(), nil)
	w:ClickMap(0.4, 0.6, nil, { shift = true, drag = 2 })
	ok(ns.Waypoints.Current(), "a hand that shakes a little still clicks")
end)

test("waypoints: Shift+click names only the icon clicked", function()
	local w, ns = load()
	w:ShowWorldMap(1429)
	-- A route's hover strip shows a hint but lets the left button through to the map.
	local strip = w:MapIcon(0.5, 0.5, 24)
	strip.ShouldButtonPassThrough = function(_, button)
		return button == "LeftButton"
	end
	w.tooltipShown, w.tooltipOwner, w.tooltipTitle = true, strip, "Right click to remove route"
	w:ClickMap(0.51, 0.5, { strip, w.env.WorldMapFrame.ScrollContainer })
	local way = ns.Waypoints.Current()
	eq(way.title, nil, "not the hint")
	near(way.x, 51, "the spot clicked")
	w:Advance(2)
	-- A world tooltip still fading when you click an empty spot.
	w.tooltipOwner, w.tooltipTitle = w.env.UIParent, "Stormwind City Guard"
	w:ClickMap(0.2, 0.2)
	eq(ns.Waypoints.Current().title, nil, "no name for an empty spot")
	w:Advance(2)
	-- Questie's icons name themselves (and its names can carry line breaks).
	local stone = w:MapIcon(0.6, 0.6)
	stone.data = { Type = "manual", Name = "Meeting|nStone" }
	w.tooltipOwner, w.tooltipTitle = stone, "Some other giver"
	w:ClickMap(0.6, 0.6, stone)
	eq(ns.Waypoints.Current().title, "Meeting Stone", "Questie's own name for it")
	ok(not Said(w, "Questie also asks"), "no note for an icon that doesn't ask")
end)

test("waypoints: Shift+click on a Leatrix Maps icon (no mouse, its own tooltip)", function()
	local w, ns = load()
	w:ShowWorldMap(1436)
	local poi = w:MapIcon(0.25, 0.35, 46)
	poi:EnableMouse(false)
	local tip = w:CreateFrame("GameTooltip", "LeaMapsPOITooltip", w.env.UIParent, "GameTooltipTemplate")
	tip:SetOwner(poi, "ANCHOR_RIGHT")
	tip:SetText("|cffffffffThe Deadmines|r")
	tip:Show()
	w.hovered = poi
	w:ClickMap(0.255, 0.352) -- the mouse is on the map, near the icon's middle
	local way = ns.Waypoints.Current()
	eq(way.title, "The Deadmines", "named by Leatrix's tooltip")
	near(way.x, 25, "at the icon")
	near(way.y, 35)
end)

test("waypoints: Shift+click on another addon's map laid over the world map sets nothing", function()
	local w, ns = load()
	w:ShowWorldMap(1436)
	local overlay = w:CreateFrame("Frame", nil, w.env.WorldMapFrame.ScrollContainer) -- Leatrix's dungeon map
	local boss = w:CreateFrame("Button", nil, overlay)
	boss:SetSize(20, 20)
	w:ClickMap(0.62, 0.35, boss)
	eq(ns.Waypoints.Current(), nil)
	w:ClickMap(0.62, 0.35, overlay)
	eq(ns.Waypoints.Current(), nil)
end)

test("waypoints: the Questie note waits for the end of a fight", function()
	local w, ns = load()
	w:ShowWorldMap(1429)
	local giver = w:MapIcon(0.3, 0.2)
	giver.data = { Type = "available", Name = "Marshal Dughan" }
	w:EnterCombat()
	w:ClickMap(0.3, 0.2, giver)
	eq(ns.Waypoints.Current().title, "Marshal Dughan")
	ok(not Said(w, "Questie also asks"), "not during the fight")
	w:LeaveCombat()
	ok(Said(w, "Questie also asks"), "after it")
end)
