-- UI > Show flight path labels: a short label next to every flight point on the flight
-- master's map, so destinations can be told apart without hovering each node.
--
-- A label says what players call the flight point: mostly its zone, shortened the usual way
-- (WPL, EPL, STV, WF, DW); cities and towns better known than their zone keep their own name
-- (SW, IF, DARN, BB, SS, TM, RAT, THER, XR). Where a zone has two flight points for one
-- faction, the main one gets the zone and the other its town (FER and THAL). Flight points
-- not listed here (new ones, or the game in another language) get a short form of their
-- town's name. Your own labels (Flight Path > Labels) come first. Flight points are known by
-- their ID where the game gives it, so all this works whatever the game's language. The flight
-- point you are at has a green label. A label sits above its node, or below, right or left of
-- it where it would touch another label or flight point.
--
-- The client has two flight windows: the node map (TaxiFrame) and the zoomable flight map
-- (FlightMapFrame, loaded when first needed). Labels live in frames of this addon, anchored
-- to the game's nodes; the game's buttons and pins are only read, never changed.
local _, ns = ...

local FlightLabels = {}
ns.FlightLabels = FlightLabels

local PIN_TEMPLATE = "FlightMap_FlightPointPinTemplate"
local HERE = { 0.3, 1, 0.3 } -- the flight point you are at
local OTHER = { 1, 1, 1 }

-- What players call each flight point, by its English name (FlightData.lua has them by ID).
local LABELS = {
	-- Eastern Kingdoms
	["Stormwind, Elwynn"] = "SW",
	["Ironforge, Dun Morogh"] = "IF",
	["Undercity, Tirisfal"] = "UC",
	["Sentinel Hill, Westfall"] = "WF",
	["Lakeshire, Redridge"] = "RR",
	["Darkshire, Duskwood"] = "DW",
	["Thelsamar, Loch Modan"] = "LM",
	["Menethil Harbor, Wetlands"] = "WL",
	["Southshore, Hillsbrad"] = "SS",
	["Tarren Mill, Hillsbrad"] = "TM",
	["The Sepulcher, Silverpine Forest"] = "SP",
	["Refuge Pointe, Arathi"] = "AH",
	["Hammerfall, Arathi"] = "AH",
	["Aerie Peak, The Hinterlands"] = "HL",
	["Revantusk Village, The Hinterlands"] = "HL",
	["Chillwind Camp, Western Plaguelands"] = "WPL",
	["Light's Hope Chapel, Eastern Plaguelands"] = "EPL",
	["Crown Guard Tower, Eastern Plaguelands"] = "CGT",
	["Eastwall Tower, Eastern Plaguelands"] = "EWT",
	["Northpass Tower, Eastern Plaguelands"] = "NPT",
	["Plaguewood Tower, Eastern Plaguelands"] = "PWT",
	["Kargath, Badlands"] = "BAD",
	["Thorium Point, Searing Gorge"] = "SG",
	["Morgan's Vigil, Burning Steppes"] = "BS",
	["Flame Crest, Burning Steppes"] = "BS",
	["Nethergarde Keep, Blasted Lands"] = "BL",
	["Stonard, Swamp of Sorrows"] = "SOS",
	["Grom'gol, Stranglethorn"] = "STV",
	["Booty Bay, Stranglethorn"] = "BB",
	["Farholde Keep, Riverglades"] = "RG",
	["Rog'mar, Riverglades"] = "RG",
	-- Kalimdor
	["Orgrimmar, Durotar"] = "OG",
	["Thunder Bluff, Mulgore"] = "TB",
	["Rut'theran Village, Teldrassil"] = "DARN",
	["Auberdine, Darkshore"] = "DS",
	["Astranaar, Ashenvale"] = "ASH",
	["Splintertree Post, Ashenvale"] = "ASH",
	["Zoram'gar Outpost, Ashenvale"] = "ZO",
	["Stonetalon Peak, Stonetalon Mountains"] = "STM",
	["Sun Rock Retreat, Stonetalon Mountains"] = "STM",
	["Nijel's Point, Desolace"] = "DES",
	["Shadowprey Village, Desolace"] = "DES",
	["Crossroads, The Barrens"] = "XR",
	["Camp Taurajo, The Barrens"] = "CT",
	["Ratchet, The Barrens"] = "RAT",
	["Theramore, Dustwallow Marsh"] = "THER",
	["Brackenwall Village, Dustwallow Marsh"] = "DWM",
	["Freewind Post, Thousand Needles"] = "1K",
	["Feathermoon, Feralas"] = "FER",
	["Thalanaar, Feralas"] = "THAL",
	["Camp Mojache, Feralas"] = "FER",
	["Gadgetzan, Tanaris"] = "TAN",
	["Marshal's Refuge, Un'Goro Crater"] = "UNG",
	["Cenarion Hold, Silithus"] = "SIL",
	["Everlook, Winterspring"] = "WS",
	["Talonbranch Glade, Felwood"] = "FEL",
	["Bloodvenom Post, Felwood"] = "FEL",
	["Talrendis Point, Azshara"] = "AZ",
	["Valormok, Azshara"] = "AZ",
	["Nighthaven, Moonglade"] = "MG",
	["Moonglade"] = "MG",
	["Tainted Foothills, Mount Hyjal"] = "HYJ",
	["Summit of Eternity, Mount Hyjal"] = "SE",
}

-- Town names players already shorten a certain way (for flight points not listed above).
local KNOWN = {
	["Stormwind"] = "SW",
	["Ironforge"] = "IF",
	["Darnassus"] = "DARN",
	["Orgrimmar"] = "OG",
	["Undercity"] = "UC",
	["Thunder Bluff"] = "TB",
	["Booty Bay"] = "BB",
	["Southshore"] = "SS",
	["Tarren Mill"] = "TM",
	["Crossroads"] = "XR",
}
local FILLER = { the = true, of = true }

-- Where a label can sit around its node, best first: above, below, right, left (the label's
-- point, the node's point, x, y).
local SPOTS = {
	{ "BOTTOM", "TOP", 0, -2 },
	{ "TOP", "BOTTOM", 0, 2 },
	{ "LEFT", "RIGHT", 1, 0 },
	{ "RIGHT", "LEFT", -1, 0 },
}

local font
local taxiLayer, mapLayer
local taxiLabels, mapLabels = {}, {}

-- The first `n` characters of `text` (UTF-8 safe).
local function Chars(text, n)
	local out, count = {}, 0
	for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		if char:match("[%w\128-\255]") then
			count = count + 1
			out[count] = char
			if count == n then
				break
			end
		end
	end
	return table.concat(out)
end

local function Trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Labels to try for a flight point not listed in LABELS, the preferred first: its town
-- (before the comma) as a known short form, the initials of its words, or its first letters
-- (never a word such as THE).
local function Candidates(name)
	local place = Trim(name:match("^([^,]+)") or name):gsub("^[Tt]he%s+", "")
	local words = {}
	for word in place:gmatch("[^%s%-]+") do
		if not FILLER[word:lower()] then
			words[#words + 1] = word
		end
	end
	local list = {}
	if KNOWN[place] then
		list[#list + 1] = KNOWN[place]
	end
	if #words >= 2 then
		local initials = {}
		for i = 1, math.min(3, #words) do
			initials[i] = Chars(words[i], 1):upper()
		end
		list[#list + 1] = table.concat(initials)
	end
	local first = words[1] or place
	list[#list + 1] = Chars(first, 3):upper()
	list[#list + 1] = Chars(first, 4):upper()
	local out = {}
	for _, label in ipairs(list) do
		if label ~= "" and not FILLER[label:lower()] then
			out[#out + 1] = label
		end
	end
	if #out == 0 then
		out[1] = Chars(place, 4):upper()
	end
	return out
end

-- The English name of a flight point (`node`: { name, id }, or just its name): what LABELS
-- and your own labels are keyed by.
function FlightLabels.Key(node)
	if type(node) == "string" then
		return Trim(node)
	end
	local point = node.id and ns.FLIGHT_POINTS[node.id]
	return point and point[1] or Trim(node.name)
end

-- The label a flight point has unless you give it your own.
function FlightLabels.Default(name)
	return LABELS[Trim(name)] or Candidates(name)[1]
end

-- Labels for the flight points of one map (`nodes`: { name, id } or names): yours and the
-- listed ones as they are, the others as short as possible but unlike every other label on
-- the map where a longer form helps.
function FlightLabels.Assign(nodes)
	local own = ns.db and ns.db.flightLabelNames or {}
	local labels, taken, others = {}, {}, {}
	for i, node in ipairs(nodes) do
		local key = FlightLabels.Key(node)
		local fixed = own[key] or LABELS[key]
		if fixed then
			labels[i] = fixed
			taken[fixed] = true
		else
			others[#others + 1] = i
		end
	end
	local candidates, pick = {}, {}
	for _, i in ipairs(others) do
		local node = nodes[i]
		candidates[i] = Candidates(type(node) == "string" and node or node.name)
		pick[i] = 1
	end
	for _ = 1, 4 do
		local holders, clash = {}, false
		for _, i in ipairs(others) do
			local label = candidates[i][pick[i]]
			holders[label] = holders[label] or {}
			table.insert(holders[label], i)
		end
		for label, group in pairs(holders) do
			if #group > 1 or taken[label] then
				for _, i in ipairs(group) do
					if pick[i] < #candidates[i] then
						pick[i] = pick[i] + 1
						clash = true
					end
				end
			end
		end
		if not clash then
			break
		end
	end
	for _, i in ipairs(others) do
		labels[i] = candidates[i][pick[i]]
	end
	return labels
end

function FlightLabels.Abbreviate(name)
	return FlightLabels.Assign({ name })[1]
end

local function ApplyFont()
	ns.Fonts.Set(font, ns.db.flightLabelSize, "OUTLINE")
end

local function Label(pool, i, layer)
	local label = pool[i]
	if not label then
		label = layer:CreateFontString(nil, "OVERLAY")
		label:SetFontObject(font)
		pool[i] = label
	end
	return label
end

------------------------------------------------------------------------------
-- Keeping labels apart

-- A region's box on screen (pixels: left, bottom, right, top), or nil before it is laid out.
local function Box(region)
	local x, y = region:GetCenter()
	local w, h = region:GetWidth(), region:GetHeight()
	if not (x and y and w and h) then
		return nil
	end
	local scale = region:GetEffectiveScale()
	x, y, w, h = x * scale, y * scale, w * scale / 2, h * scale / 2
	return { x - w, y - h, x + w, y + h }
end

-- The box a w x h label takes at spot `s` around a node's box.
local function SpotBox(node, s, w, h)
	local cx, cy = (node[1] + node[3]) / 2, (node[2] + node[4]) / 2
	if s == 1 then
		return { cx - w / 2, node[4], cx + w / 2, node[4] + h }
	elseif s == 2 then
		return { cx - w / 2, node[2] - h, cx + w / 2, node[2] }
	elseif s == 3 then
		return { node[3], cy - h / 2, node[3] + w, cy + h / 2 }
	end
	return { node[1] - w, cy - h / 2, node[1], cy + h / 2 }
end

local function Overlap(a, b)
	return a[1] < b[3] - 0.5 and b[1] < a[3] - 0.5 and a[2] < b[4] - 0.5 and b[2] < a[4] - 0.5
end

-- The first spot around node `i` whose box touches no label placed so far and no other
-- node; above when nothing is free (or nothing is laid out yet).
local function ChooseSpot(i, label, nodeBoxes, placed)
	local box = nodeBoxes[i]
	local scale = label:GetEffectiveScale()
	local w, h = (label:GetStringWidth() or 0) * scale, (label:GetStringHeight() or 0) * scale
	if not box or w <= 0 or h <= 0 then
		return 1
	end
	for s = 1, #SPOTS do
		local spot = SpotBox(box, s, w, h)
		local free = true
		for _, other in ipairs(placed) do
			if Overlap(spot, other) then
				free = false
				break
			end
		end
		for j, nodeBox in pairs(nodeBoxes) do
			if free and j ~= i and Overlap(spot, nodeBox) then
				free = false
			end
		end
		if free then
			placed[#placed + 1] = spot
			return s
		end
	end
	placed[#placed + 1] = SpotBox(box, 1, w, h)
	return 1
end

-- Puts labels on `nodes` ({ { region, name, id, here }... }) from `pool`, hiding the rest.
local function Place(pool, layer, nodes)
	local nodeBoxes = {}
	for i, node in ipairs(nodes) do
		nodeBoxes[i] = Box(node.region)
	end
	local labels = FlightLabels.Assign(nodes)
	local placed = {}
	for i, node in ipairs(nodes) do
		local label = Label(pool, i, layer)
		label:SetText(labels[i])
		local color = node.here and HERE or OTHER
		label:SetTextColor(color[1], color[2], color[3], 0.95)
		local spot = SPOTS[ChooseSpot(i, label, nodeBoxes, placed)]
		label:ClearAllPoints()
		label:SetPoint(spot[1], node.region, spot[2], spot[3], spot[4])
		label:Show()
	end
	for i = #nodes + 1, #pool do
		pool[i]:Hide()
	end
end

------------------------------------------------------------------------------
-- The two flight windows

local function ValidName(name)
	return type(name) == "string" and name ~= "" and not (issecretvalue and issecretvalue(name))
end

-- Flight point IDs by slot on the open flight map (empty where the game doesn't say).
function FlightLabels.NodeIDs()
	local ids = {}
	if not (C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and GetTaxiMapID) then
		return ids
	end
	local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, GetTaxiMapID())
	if ok and type(nodes) == "table" then
		for _, node in ipairs(nodes) do
			if type(node.slotIndex) == "number" and type(node.nodeID) == "number" then
				ids[node.slotIndex] = node.nodeID
			end
		end
	end
	return ids
end

-- The node map: one button per node (TaxiButton1...), placed by TaxiFrame_OnShow.
function FlightLabels.UpdateTaxi()
	if not taxiLayer then
		return
	end
	local nodes = {}
	if ns.db.flightLabels then
		ApplyFont()
		local ids = FlightLabels.NodeIDs()
		for i = 1, NumTaxiNodes() do
			local button = _G["TaxiButton" .. i]
			local name = TaxiNodeName(i)
			if button and button:IsShown() and ValidName(name) then
				local here = TaxiNodeGetType(i) == "CURRENT"
				nodes[#nodes + 1] = { region = button, name = name, id = ids[i], here = here }
			end
		end
	end
	Place(taxiLabels, taxiLayer, nodes)
end

-- The zoomable flight map: one pin per node, with the node's data.
function FlightLabels.UpdateFlightMap()
	if not (mapLayer and FlightMapFrame and FlightMapFrame:IsShown()) then
		return
	end
	local nodes = {}
	if ns.db.flightLabels then
		ApplyFont()
		local current = Enum.FlightPathState and Enum.FlightPathState.Current or 0
		for pin in FlightMapFrame:EnumeratePinsByTemplate(PIN_TEMPLATE) do
			local data = pin.taxiNodeData
			if pin:IsShown() and data and not data.isMapLayerTransition and ValidName(data.name) then
				local id = type(data.nodeID) == "number" and data.nodeID or nil
				nodes[#nodes + 1] = { region = pin, name = data.name, id = id, here = data.state == current }
			end
		end
	end
	Place(mapLabels, mapLayer, nodes)
end

-- A frame over `parent` for labels, `lift` levels above `above` (default: the parent) so the
-- labels sit on top of the nodes.
local function Layer(parent, above, lift)
	local layer = CreateFrame("Frame", nil, parent)
	layer:SetAllPoints(parent)
	layer:SetFrameLevel((above or parent):GetFrameLevel() + lift)
	return layer
end

local function HookFlightMap()
	if mapLayer or not FlightMapFrame then
		return
	end
	-- Pins take frame levels well above the canvas; this stays over them.
	mapLayer = Layer(FlightMapFrame:GetCanvas(), nil, 1000)
	FlightMapFrame:HookScript("OnShow", function()
		-- The map adds its pins while it shows; label them right after.
		C_Timer.After(0, FlightLabels.UpdateFlightMap)
	end)
end

function FlightLabels.Init()
	font = CreateFont("TimmyUIFlightLabelFont")
	ApplyFont()
	if TaxiFrame then
		taxiLayer = Layer(TaxiFrame, TaxiRouteMap, 20)
		TaxiFrame:HookScript("OnShow", FlightLabels.UpdateTaxi)
	end
	if FlightMapFrame then
		HookFlightMap()
	else
		ns.RegisterEvent("ADDON_LOADED", function(name)
			if name == "Blizzard_FlightMap" then
				HookFlightMap()
			end
		end)
	end
	ns.On("SETTING_CHANGED", function(key)
		if key == "flightLabels" or key == "flightLabelSize" or key == "flightLabelNames" or key == "font" then
			ApplyFont()
			if TaxiFrame and TaxiFrame:IsShown() then
				FlightLabels.UpdateTaxi()
			end
			FlightLabels.UpdateFlightMap()
		end
	end)
end
