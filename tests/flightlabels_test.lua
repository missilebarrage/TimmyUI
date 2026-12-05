-- UI > Show flight path labels.

local function Texts(labels)
	local out = {}
	for i, label in ipairs(labels) do
		out[i] = label.text
	end
	return out
end

local function Points(labels)
	local out = {}
	for i, label in ipairs(labels) do
		out[i] = label.point
	end
	return out
end

local GREEN = "0.3,1,0.3"
local WHITE = "1,1,1"

local function Color(label)
	return table.concat({ label.color[1], label.color[2], label.color[3] }, ",")
end

test("flight labels: what players call each flight point, mostly the zone", function()
	local _, ns = load()
	local A = ns.FlightLabels.Abbreviate
	eq(A("Chillwind Camp, Western Plaguelands"), "WPL")
	eq(A("Light's Hope Chapel, Eastern Plaguelands"), "EPL")
	eq(A("Sentinel Hill, Westfall"), "WF")
	eq(A("Lakeshire, Redridge"), "RR")
	eq(A("Darkshire, Duskwood"), "DW")
	eq(A("Thelsamar, Loch Modan"), "LM")
	eq(A("Morgan's Vigil, Burning Steppes"), "BS")
	eq(A("Grom'gol, Stranglethorn"), "STV")
	eq(A("Freewind Post, Thousand Needles"), "1K")
	eq(A("Moonglade"), "MG")
	eq(A("Tainted Foothills, Mount Hyjal"), "HYJ", "Forever's own zones too")
	eq(A("Farholde Keep, Riverglades"), "RG")
end)

test("flight labels: cities and well-known towns keep their own name", function()
	local _, ns = load()
	local A = ns.FlightLabels.Abbreviate
	eq(A("Stormwind, Elwynn"), "SW")
	eq(A("Ironforge, Dun Morogh"), "IF")
	eq(A("Rut'theran Village, Teldrassil"), "DARN")
	eq(A("Booty Bay, Stranglethorn"), "BB")
	eq(A("Southshore, Hillsbrad"), "SS")
	eq(A("Tarren Mill, Hillsbrad"), "TM")
	eq(A("Ratchet, The Barrens"), "RAT")
	eq(A("Theramore, Dustwallow Marsh"), "THER")
	eq(A("Crossroads, The Barrens"), "XR")
	eq(A(" Orgrimmar, Durotar "), "OG", "spaces around the name don't matter")
end)

test("flight labels: two flight points in one zone: the main one gets the zone", function()
	local _, ns = load()
	same(ns.FlightLabels.Assign({ "Feathermoon, Feralas", "Thalanaar, Feralas" }), { "FER", "THAL" })
	same(ns.FlightLabels.Assign({ "Splintertree Post, Ashenvale", "Zoram'gar Outpost, Ashenvale" }), { "ASH", "ZO" })
	same(
		ns.FlightLabels.Assign({ "Light's Hope Chapel, Eastern Plaguelands", "Crown Guard Tower, Eastern Plaguelands" }),
		{ "EPL", "CGT" }
	)
	same(ns.FlightLabels.Assign({ "Moonglade", "Nighthaven, Moonglade" }), { "MG", "MG" }, "one place, one label")
end)

test("flight labels: other flight points get a short form of their town, never a word", function()
	local _, ns = load()
	local A = ns.FlightLabels.Abbreviate
	eq(A("Saldean's Farm, Westfall"), "SF", "initials")
	eq(A("Light's Hope Chapel, Somewhere New"), "LHC", "an unlisted name: initials")
	eq(A("Auberdine, Dunkelküste"), "AUB", "first letters (the game in another language)")
	eq(A("Thelmar, Somewhere"), "THEL", "not THE")
	eq(A("The Crossroads, Somewhere"), "XR", "a known town")
	eq(A("Grünwald, Somewhere"), "GRü", "multi-byte letters stay whole")
end)

test("flight labels: unlisted flight points stay unlike the others on the map", function()
	local _, ns = load()
	same(ns.FlightLabels.Assign({ "Thalwood, Somewhere", "Tharnook, Elsewhere" }), { "THAL", "THAR" })
	same(
		ns.FlightLabels.Assign({ "Sentinel Hill, Westfall", "Wolf Fang, Somewhere" }),
		{ "WF", "WOL" },
		"a listed label keeps its form; the other one moves"
	)
end)

test("flight labels: on the node map, above every shown node", function()
	local w = load()
	w:OpenTaxi({
		{ "Stormwind, Elwynn", "CURRENT" },
		{ "Sentinel Hill, Westfall" },
		{ "Booty Bay, Stranglethorn", "DISTANT" },
		{ "Lakeshire, Redridge" },
	})
	local labels = w:LabelsOn(w.env.TaxiFrame)
	same(Texts(labels), { "SW", "WF", "RR" }, "the distant node is hidden, so unlabelled")
	same(Points(labels), { "BOTTOM", "BOTTOM", "BOTTOM" }, "above (nothing laid out to avoid)")
	eq(labels[1].anchor, w.env.TaxiButton1, "anchored to its node")
	eq(labels[3].anchor, w.env.TaxiButton4)
	w:OpenTaxi({ { "Ironforge, Dun Morogh" } })
	same(Texts(w:LabelsOn(w.env.TaxiFrame)), { "IF" }, "old labels hidden on the next map")
end)

test("flight labels: the flight point you are at is green", function()
	local w = load()
	w:OpenTaxi({ { "Sentinel Hill, Westfall" }, { "Stormwind, Elwynn", "CURRENT" } })
	local labels = w:LabelsOn(w.env.TaxiFrame)
	eq(Color(labels[1]), WHITE)
	eq(Color(labels[2]), GREEN, "you are here")
	w:OpenTaxi({ { "Sentinel Hill, Westfall", "CURRENT" }, { "Stormwind, Elwynn" } })
	labels = w:LabelsOn(w.env.TaxiFrame)
	eq(Color(labels[1]), GREEN, "follows you to the next flight master")
	eq(Color(labels[2]), WHITE)
end)

test("flight labels: crowded nodes move a label below, right or left", function()
	local w = load()
	w:OpenTaxi({
		{ "Light's Hope Chapel, Eastern Plaguelands", "CURRENT", 500, 500 },
		{ "Crown Guard Tower, Eastern Plaguelands", nil, 500, 514 }, -- right above it
		{ "Northpass Tower, Eastern Plaguelands", nil, 500, 486 }, -- right below it
		{ "Stormwind, Elwynn", nil, 200, 200 }, -- far away
	})
	local labels = w:LabelsOn(w.env.TaxiFrame)
	same(Texts(labels), { "EPL", "CGT", "NPT", "SW" })
	same(
		Points(labels),
		{ "LEFT", "BOTTOM", "TOP", "BOTTOM" },
		"EPL has nodes above and below: right of its node; the towers' labels point away"
	)
end)

test("flight labels: the size is a setting and changes an open map", function()
	local w, ns = load()
	eq(ns.db.flightLabelSize, 10)
	local font = w.fonts.TimmyUIFlightLabelFont
	eq(font.size, 10)
	w:OpenTaxi({ { "Stormwind, Elwynn" } })
	ns.Set("flightLabelSize", 14)
	eq(font.size, 14)
	same(Texts(w:LabelsOn(w.env.TaxiFrame)), { "SW" })
	ok(not ns.Set("flightLabelSize", 40) or ns.db.flightLabelSize == 20, "at most 20")
	local slider = Option(w, "flightPath", "flightLabelSize")
	eq(slider.kind, "slider")
	eq(slider.min, 8)
	eq(slider.max, 20)
end)

test("flight labels: switching the option updates an open map", function()
	local w, ns = load()
	w:OpenTaxi({ { "Stormwind, Elwynn" }, { "Darkshire, Duskwood" } })
	same(Texts(w:LabelsOn(w.env.TaxiFrame)), { "SW", "DW" })
	ns.Set("flightLabels", false)
	same(Texts(w:LabelsOn(w.env.TaxiFrame)), {})
	w:OpenTaxi({ { "Stormwind, Elwynn" } })
	same(Texts(w:LabelsOn(w.env.TaxiFrame)), {}, "stays off")
	ns.Set("flightLabels", true)
	same(Texts(w:LabelsOn(w.env.TaxiFrame)), { "SW" })
end)

test("flight labels: on the zoomable flight map once it loads", function()
	local w = load()
	w:OpenFlightMap({
		{ "Stormwind, Elwynn", "current" },
		{ "Gate", "transition" },
		{ "Thorium Point, Searing Gorge" },
	})
	w:Advance(0.05) -- pins are labelled right after the map shows
	local labels = w:LabelsOn(w.env.FlightMapFrame)
	same(Texts(labels), { "SW", "SG" }, "layer transitions aren't destinations")
	eq(labels[1].anchor, w.env.FlightMapFrame.pins[1])
	eq(Color(labels[1]), GREEN, "you are here")
	eq(Color(labels[2]), WHITE)
	eq(#w.errors, 0)
end)

test("flight labels: on by default", function()
	local _, ns = load()
	eq(ns.db.flightLabels, true)
end)
