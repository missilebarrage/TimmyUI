-- Flight Path > Announce flight departures.

local function Node(name, id, kind)
	return { name, kind, id = id }
end

local STORMWIND = Node("Stormwind, Elwynn", 2, "CURRENT")
local SENTINEL_HILL = Node("Sentinel Hill, Westfall", 4)
local LAKESHIRE = Node("Lakeshire, Redridge", 5)
local DARKSHIRE = Node("Darkshire, Duskwood", 12)
local BOOTY_BAY = Node("Booty Bay, Stranglethorn", 19)

-- Clicks flight point `slot` (the game's buttons call TakeTaxiNode) and waits for takeoff.
local function Fly(w, slot)
	w.env.TakeTaxiNode(slot)
	w:Advance(1)
end

local function Grouped(kind, sv)
	local w, ns = load(nil, sv)
	w.group = kind or "party"
	return w, ns
end

test("departures: on by default; party chat hears where to, how long and when you land", function()
	local w, ns = Grouped("party")
	eq(ns.db.announceFlights, true)
	w:OpenTaxi({ STORMWIND, SENTINEL_HILL, BOOTY_BAY })
	Fly(w, 3)
	same(w.sent, { "PARTY: Flying to Booty Bay, Stranglethorn (~4:04, ETA 22:33)." })
	same(w.flights, { 3 }, "the flight itself goes ahead")
end)

test("departures: a flight over several legs adds them up", function()
	local w = Grouped("party")
	w:OpenTaxi({ STORMWIND, LAKESHIRE, DARKSHIRE }, { [3] = { 1, 2, 3 } })
	Fly(w, 3)
	-- Stormwind - Lakeshire 113 s, Lakeshire - Darkshire 60 s.
	same(w.sent, { "PARTY: Flying to Darkshire, Duskwood (~2:53, ETA 22:31)." })
end)

test("departures: a leg not in the list: where to, without times", function()
	local w = Grouped("party")
	w:OpenTaxi({ STORMWIND, Node("Somewhere New, Riverglades", 9999) })
	Fly(w, 2)
	same(w.sent, { "PARTY: Flying to Somewhere New, Riverglades." })
end)

test("departures: party chat in a raid too (your group), nothing alone", function()
	local w = Grouped("raid")
	w:OpenTaxi({ STORMWIND, SENTINEL_HILL })
	Fly(w, 2)
	same(w.sent, { "PARTY: Flying to Sentinel Hill, Westfall (~1:18, ETA 22:30)." })
	w.sent = {}
	w.group = "none"
	w.takeoffAt = nil
	Fly(w, 2)
	same(w.sent, {})
end)

test("departures: nothing when the flight doesn't start", function()
	local w = Grouped("party")
	w.taxiRefused = true -- not enough money, say
	w:OpenTaxi({ STORMWIND, SENTINEL_HILL })
	Fly(w, 2)
	w:Advance(5)
	same(w.sent, {})
	same(w.flights, { 2 })
end)

test("departures: switched off, and the Flight Path page", function()
	local w, ns = Grouped("party", { announceFlights = false })
	w:OpenTaxi({ STORMWIND, SENTINEL_HILL })
	Fly(w, 2)
	same(w.sent, {}, "off")
	for _, key in ipairs({ "flightLabels", "flightLabelSize", "announceFlights" }) do
		ok(Option(w, "flightPath", key), key)
	end
	Option(w, "flightPath", "announceFlights"):SetValue(true)
	eq(ns.db.announceFlights, true)
end)

test("departures: the flight times come from the game's flight paths", function()
	local _, ns = load()
	eq(ns.FLIGHT_TIMES["2:19"], 244, "Stormwind - Booty Bay")
	eq(ns.FLIGHT_TIMES["5:3276"], 132, "Forever's Riverglades")
	eq(ns.FLIGHT_TIMES["3242:559"], 38, "Mount Hyjal flies faster")
	eq(ns.Departures.Text("Ratchet, The Barrens", 65), "Flying to Ratchet, The Barrens (~1:05, ETA 22:30).")
end)
