-- Waypoints: "/way 42.5 61.3 Hogger" (also "/way Elwynn Forest 42.5 61.3 Hogger" and "/way #1429
-- 42.5 61.3 Hogger"), TomTom's simple use without TomTom: a marker on the world map and an
-- arrow on the screen pointing the way, with the distance, until you get there. Off until
-- switched on (/timmy > Waypoints).
--
-- One waypoint at a time: a new one replaces it; /way clear or a right-click on the arrow drops
-- it, and so does reaching it (within 10 yards, once you have been away from it). Each
-- character's waypoint is kept over /reload and logout. "/way" alone says where you are, as a
-- /way line to share.
--
-- Shift+click on the world map sets it too, on an icon or a spot (MapClick.lua), and your
-- corpse is the waypoint while you are a ghost (Corpse.lua). The arrow also
-- leads to Blizzard's own map pin (Ctrl+click on the world map, a [Map Pin]
-- link, /mappin), and to what addons set through TomTom's waypoint call (Questie's "Set TomTom
-- Target", TimmyTools' cave entrances): while TomTom itself isn't loaded, TimmyUI answers that
-- call. With TomTom loaded, its /way and arrow are left to it and this part stays off.
--
-- TimmyUI never sets Blizzard's map pin itself: the game's map code would then run inside an
-- addon's call (its update event is synchronous) and could be blocked later. Reading it is fine.
local _, ns = ...
local L = ns.L

local Waypoints = {}
ns.Waypoints = Waypoints

local OTHER_ADDON = "TomTom"
local ARRIVE = 10 -- yards: there
local AWAY = 15 -- yards: farther than this once, and coming within ARRIVE counts as arriving
local MAX_NAMES = 6 -- zone names listed when a name fits several
local SOUND_PLACE = 170269 -- SOUNDKIT.UI_MAP_WAYPOINT_CLICK_TO_PLACE
local SOUND_REMOVE = 170273 -- SOUNDKIT.UI_MAP_WAYPOINT_REMOVE
local SOUND_ARRIVE = 3175 -- SOUNDKIT.MAP_PING

-- Map types (Enum.UIMapType).
local MAP_WORLD, MAP_CONTINENT, MAP_ZONE, MAP_DUNGEON, MAP_MICRO, MAP_ORPHAN = 1, 2, 3, 4, 5, 6
-- Which map a name means when several maps have it: a zone first. Orphans are battlegrounds.
local RANK = { [MAP_ZONE] = 1, [MAP_CONTINENT] = 2, [MAP_MICRO] = 3, [MAP_DUNGEON] = 4, [MAP_ORPHAN] = 5 }
-- What players call some zones (as on TimmyUI's flight path labels): uiMapIDs on Forever. "sw"
-- would otherwise be Swamp of Sorrows (the start of its name).
local ALIASES = {
	sw = 1453, -- Stormwind City
	["if"] = 1455, -- Ironforge
	uc = 1458, -- Undercity
	tb = 1456, -- Thunder Bluff
	stv = 1434, -- Stranglethorn Vale
	epl = 1423, -- Eastern Plaguelands
	wpl = 1422, -- Western Plaguelands
	["1k"] = 1441, -- Thousand Needles
	wf = 1436, -- Westfall
	dw = 1431, -- Duskwood
}

-- What drops the waypoint: these words, and TomTom's "reset all" and "arrow clear" (one waypoint:
-- all of them).
local CLEAR_WORDS = {
	clear = true,
	reset = true,
	remove = true,
	off = true,
	stop = true,
	delete = true,
	["reset all"] = true,
	["clear all"] = true,
	["arrow clear"] = true,
	["arrow remove"] = true,
}

-- The waypoint: map, x, y (0-100), title, from ("way", "pin" or the addon that set it) and, when
-- it has a place in the world, continent, north and west (yards).
local current
local otherAddon = false
local listeners = {}
local zones -- the maps a name can mean: { id, name, key, rank }
local held = {} -- chat lines held back during a fight

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function Number(value)
	if type(value) == "number" and not Secret(value) and value == value then
		return value
	end
	return nil
end

-- Whether the feature runs: switched on, and TomTom not loaded.
function Waypoints.Enabled()
	return ns.db ~= nil and ns.db.waypoints == true and not otherAddon
end

-- Chat lines: held back during a fight (an addon's chat line printed then can make the chat
-- window's own code fail), printed when it ends.
local function Say(text)
	if InCombatLockdown() then
		held[#held + 1] = text
	else
		ns.Print(text)
	end
end

Waypoints.Say = Say

local function Play(sound)
	if PlaySound then
		pcall(PlaySound, sound, "SFX")
	end
end

local function MapInfo(id)
	if not (C_Map and C_Map.GetMapInfo and Number(id)) then
		return nil
	end
	local ok, info = pcall(C_Map.GetMapInfo, id)
	if ok and type(info) == "table" and type(info.name) == "string" and not Secret(info.name) then
		return info
	end
	return nil
end

function Waypoints.MapName(id)
	local info = MapInfo(id)
	return info and info.name or ("#" .. tostring(id))
end

local function Coords(x, y)
	return ("%.1f, %.1f"):format(x, y)
end

-- "Hogger (Elwynn Forest 42.5, 61.3)", or "Elwynn Forest 42.5, 61.3" without a title.
function Waypoints.Describe(way)
	local place = Waypoints.MapName(way.map) .. " " .. Coords(way.x, way.y)
	if way.title then
		return ("%s (%s)"):format(way.title, place)
	end
	return place
end

-- The waypoint's name: its title, else its map's.
function Waypoints.Label(way)
	return way.title or Waypoints.MapName(way.map)
end

------------------------------------------------------------------------------
-- Where things are

-- Where (map, x, y in 0-100) is in the world: its continent, and its north and west in yards.
local function WorldPosition(map, x, y)
	if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then
		return nil
	end
	local ok, continent, position = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x / 100, y / 100))
	if not (ok and type(position) == "table") then
		return nil
	end
	continent = Number(continent)
	local north, west = Number(position.x), Number(position.y)
	if continent and north and west then
		return continent, north, west
	end
	return nil
end

-- Where you are: your continent, and your north and west in yards; nil where the game won't
-- say (in an instance).
function Waypoints.PlayerPosition()
	if not UnitPosition then
		return nil
	end
	local ok, north, west, _, continent = pcall(UnitPosition, "player")
	if not ok then
		return nil
	end
	north, west, continent = Number(north), Number(west), Number(continent)
	if north and west and continent then
		return continent, north, west
	end
	return nil
end

local function Facing()
	if not GetPlayerFacing then
		return nil
	end
	local ok, facing = pcall(GetPlayerFacing)
	return ok and Number(facing) or nil
end

-- The continent a map lies on (cached: maps don't move).
local continents = {}
local function ContinentOf(map)
	if map and continents[map] == nil then
		continents[map] = WorldPosition(map, 50, 50) or false
	end
	return map and continents[map] or nil
end

-- How far the waypoint is (yards), and its direction from where you face (radians, counter-
-- clockwise, 0 = straight ahead; nil while your facing is unknown). Nil when there's no way to
-- tell (no waypoint, another continent, an instance).
function Waypoints.Heading()
	if not (current and current.continent) then
		return nil
	end
	local continent, north, west = Waypoints.PlayerPosition()
	if not continent then
		return nil
	end
	-- A phased copy of a zone (the Scarlet raid's Eastern Plaguelands) has a world of its own with
	-- the same places: the zone's continent counts.
	if continent ~= current.continent and ContinentOf(Waypoints.PlayerZone()) ~= current.continent then
		return nil
	end
	local dNorth, dWest = current.north - north, current.west - west
	local yards = math.sqrt(dNorth * dNorth + dWest * dWest)
	local facing = Facing()
	local angle = facing and (math.atan2(dWest, dNorth) - facing) or nil
	return yards, angle
end

-- Your zone's map: the map you are on, or the zone around the cave or building you are in
-- (guides give zone coordinates).
function Waypoints.PlayerZone()
	if not (C_Map and C_Map.GetBestMapForUnit) then
		return nil
	end
	local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
	id = ok and Number(id) or nil
	local info = id and MapInfo(id)
	local steps = 0
	while info and info.mapType == MAP_MICRO and Number(info.parentMapID) and info.parentMapID > 0 and steps < 5 do
		id = info.parentMapID
		info = MapInfo(id)
		steps = steps + 1
	end
	return id
end

-- Where you are as a /way line: "/way #1429 42.5 61.3".
function Waypoints.Here()
	local map = Waypoints.PlayerZone()
	if not (map and C_Map.GetPlayerMapPosition) then
		return nil
	end
	local ok, position = pcall(C_Map.GetPlayerMapPosition, map, "player")
	if not (ok and type(position) == "table") then
		return nil
	end
	local x, y = Number(position.x), Number(position.y)
	if not (x and y) or (x == 0 and y == 0) then
		return nil
	end
	return ("/way #%d %.1f %.1f"):format(map, x * 100, y * 100)
end

------------------------------------------------------------------------------
-- Zone names

-- A name to compare: lower case, without spaces or punctuation ("Stormwind City" -> "stormwindcity").
local function Key(name)
	return (name:lower():gsub("[%s%p]", ""))
end

-- The top of the map tree you are in (Azeroth).
local function TopMap()
	local id = Waypoints.PlayerZone() or 947
	for _ = 1, 10 do
		local info = MapInfo(id)
		if not info or info.mapType <= MAP_WORLD or not Number(info.parentMapID) or info.parentMapID <= 0 then
			return id
		end
		id = info.parentMapID
	end
	return id
end

local function Zones()
	if zones then
		return zones
	end
	local list = {}
	if C_Map and C_Map.GetMapChildrenInfo then
		local ok, children = pcall(C_Map.GetMapChildrenInfo, TopMap(), nil, true)
		for _, info in ipairs(ok and type(children) == "table" and children or {}) do
			local rank = RANK[info.mapType]
			if rank and Number(info.mapID) and type(info.name) == "string" and not Secret(info.name) then
				local key = Key(info.name)
				if key ~= "" then
					list[#list + 1] = { id = info.mapID, name = info.name, key = key, rank = rank }
				end
			end
		end
	end
	if #list > 0 then
		zones = list -- (nothing yet while loading: asked again next time)
	end
	return list
end

-- The map `text` names (any case; spaces and punctuation don't matter): the one of that name
-- (a zone before a continent, a cave or a dungeon of the same name), else the only one whose
-- name starts with it, else the only one whose name has it. Else nil and the names it fits.
function Waypoints.FindZone(text)
	local key = Key(text or "")
	if key == "" then
		return nil, {}
	end
	local alias = ALIASES[key]
	if alias and MapInfo(alias) then
		return alias
	end
	local best
	for _, zone in ipairs(Zones()) do
		if zone.key == key and (not best or zone.rank < best.rank) then
			best = zone
		end
	end
	if best then
		return best.id
	end
	local tests = {
		function(zoneKey)
			return zoneKey:sub(1, #key) == key
		end,
		function(zoneKey)
			return zoneKey:find(key, 1, true) ~= nil
		end,
	}
	for _, fits in ipairs(tests) do
		-- Of the maps that fit, the best kind only: a zone before a battleground of the same start
		-- ("alterac": Alterac Mountains, not Alterac Valley).
		local found, bestRank = {}, nil
		for _, zone in ipairs(Zones()) do
			if fits(zone.key) then
				found[#found + 1] = zone
				bestRank = math.min(bestRank or zone.rank, zone.rank)
			end
		end
		local names, seen, first = {}, {}, nil
		for _, zone in ipairs(found) do
			if zone.rank == bestRank and not seen[zone.name] then
				seen[zone.name] = true
				names[#names + 1] = zone.name
				first = first or zone
			end
		end
		if #names == 1 then
			return first.id
		elseif #names > 1 then
			table.sort(names)
			return nil, names
		end
	end
	return nil, {}
end

------------------------------------------------------------------------------
-- The waypoint

function Waypoints.Current()
	return current
end

-- `fn(current)` runs whenever the waypoint changes (set, dropped, switched off or on).
function Waypoints.OnChange(fn)
	listeners[#listeners + 1] = fn
end

local function Changed()
	for _, fn in ipairs(listeners) do
		securecallfunction(fn, current)
	end
end

-- Kept for the character playing (each has its own). Your corpse isn't kept (it is found again
-- after a /reload): the waypoint before it stays kept.
local function Save()
	local owner = UnitGUID("player")
	if type(owner) ~= "string" or Secret(owner) or (current and current.from == "corpse") then
		return
	end
	if current then
		ns.db.savedWaypoints[owner] = {
			map = current.map,
			x = current.x,
			y = current.y,
			title = current.title,
			from = current.from,
		}
	else
		ns.db.savedWaypoints[owner] = nil
	end
end

local function Near(a, b)
	return math.abs(a - b) < 0.05
end

local function Same(way, map, x, y)
	return way ~= nil and way.map == map and Near(way.x, x) and Near(way.y, y)
end

-- Makes { map, x, y (0-100), title?, from? } the waypoint, and returns it.
function Waypoints.Set(way)
	local continent, north, west = WorldPosition(way.map, way.x, way.y)
	current = {
		map = way.map,
		x = way.x,
		y = way.y,
		title = way.title,
		from = way.from,
		continent = continent,
		north = north,
		west = west,
	}
	Save()
	Changed()
	return current
end

-- Sets a waypoint you asked for (/way, a click on the map, an addon), with the placing sound
-- and a word in chat: where it is, and how far when that can be told. The same spot again
-- within a second (one click that two addons answer: TimmyTools' cave entrance under a
-- Shift+click) only takes the new name, quietly.
local placedAt
function Waypoints.Place(way)
	local again = placedAt and GetTime() - placedAt < 1 and Same(current, way.map, way.x, way.y)
	if again then
		way.title = way.title or current.title
		return Waypoints.Set(way)
	end
	placedAt = GetTime()
	local set = Waypoints.Set(way)
	Play(SOUND_PLACE)
	local yards = Waypoints.Heading()
	if yards then
		Say(L.WAY_SET_DISTANCE:format(Waypoints.Describe(set), Waypoints.Yards(yards)))
	else
		Say(L.WAY_SET:format(Waypoints.Describe(set)))
	end
	return set
end

-- Drops the waypoint. True if there was one.
function Waypoints.Clear()
	if not current then
		return false
	end
	current = nil
	Save()
	Changed()
	return true
end

-- Drops the waypoint, with the sound and a word (the arrow's right-click, /way clear).
function Waypoints.Remove()
	if Waypoints.Clear() then
		Play(SOUND_REMOVE)
		Say(L.WAY_CLEARED)
	else
		Say(L.WAY_NONE)
	end
end

-- The arrow reports the distance as it updates: reaching the waypoint, after having been away
-- from it, drops it (set where you stand, it waits until you have left; flying over it on a
-- flight path doesn't count).
function Waypoints.Check(yards)
	if not (current and Number(yards)) then
		return
	end
	if current.from == "corpse" then
		return -- it goes when you are alive again
	elseif yards > AWAY then
		current.away = true
	elseif yards <= ARRIVE and current.away and not (UnitOnTaxi and UnitOnTaxi("player")) then
		local name = Waypoints.Label(current)
		Waypoints.Clear()
		Play(SOUND_ARRIVE)
		Say(L.WAY_ARRIVED:format(name))
	end
end

-- Opens the world map on the waypoint's map (not in a fight: the game doesn't let addons).
function Waypoints.OpenMap()
	if not current or InCombatLockdown() then
		return
	end
	if C_Map and C_Map.OpenWorldMap then
		pcall(C_Map.OpenWorldMap, current.map)
	end
end

------------------------------------------------------------------------------
-- /way

local function Usage()
	for _, line in ipairs(L.WAY_USAGE) do
		Say(line)
	end
end

local function Status()
	if current then
		Say(L.WAY_CURRENT:format(Waypoints.Describe(current)))
	else
		Usage()
	end
	local here = Waypoints.Here()
	if here then
		Say(L.WAY_HERE:format(here))
	end
end

local function NameList(names)
	local shown = {}
	for i = 1, math.min(#names, MAX_NAMES) do
		shown[i] = names[i]
	end
	local text = table.concat(shown, ", ")
	if #names > MAX_NAMES then
		text = text .. ", ..."
	end
	return text
end

function Waypoints.Command(input)
	input = (input or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if not Waypoints.Enabled() then
		Say(L.WAY_OFF)
		return
	end
	local word = input:lower():gsub("%s+", " ")
	if input == "" then
		Status()
		return
	elseif CLEAR_WORDS[word] then
		Waypoints.Remove()
		return
	elseif word == "help" then
		Usage()
		return
	end
	local way = ns.WayParse.Waypoint(input)
	if not way then
		Usage()
		return
	end
	local map = way.map
	if map then
		if not MapInfo(map) then
			Say(L.WAY_NO_MAP:format(map))
			return
		end
	elseif way.zone then
		local found, names = Waypoints.FindZone(way.zone)
		if not found then
			if #names > 0 then
				Say(L.WAY_WHICH_ZONE:format(way.zone, NameList(names)))
			else
				Say(L.WAY_NO_ZONE:format(way.zone))
			end
			return
		end
		map = found
	else
		map = Waypoints.PlayerZone()
		if not map then
			Say(L.WAY_NO_PLAYER_MAP)
			return
		end
	end
	Waypoints.Place({ map = map, x = way.x, y = way.y, title = way.title, from = "way" })
end

-- "340 yd", "1,234 yd".
function Waypoints.Yards(yards)
	local text = tostring(math.floor(yards + 0.5))
	while true do
		local grouped, count = text:gsub("^(%d+)(%d%d%d)", "%1,%2")
		text = grouped
		if count == 0 then
			break
		end
	end
	return L.WAY_YARDS:format(text)
end

------------------------------------------------------------------------------
-- Blizzard's map pin and TomTom's waypoint call

-- The game's map pin now: its map and x, y (0-100), or nil.
local function PinNow()
	if not (C_Map and C_Map.GetUserWaypoint) then
		return nil
	end
	local ok, point = pcall(C_Map.GetUserWaypoint)
	local position = ok and type(point) == "table" and point.position
	local map = position and Number(point.uiMapID)
	local x, y = position and Number(position.x), position and Number(position.y)
	if map and x and y then
		return map, x * 100, y * 100
	end
	return nil
end

-- Whether the game's map pin is at `way` now (its marker is then the game's own).
function Waypoints.PinAt(way)
	local map, x, y = PinNow()
	return map ~= nil and Same(way, map, x, y)
end

-- The pin as TimmyUI last saw it, kept for each character: { map, x, y }, false for none, nil
-- before the first look.
local function SeenPin(owner)
	return ns.db.seenPins[owner]
end

local function Follow(map, x, y)
	if map then
		if not Same(current, map, x, y) then
			Waypoints.Set({ map = map, x = x, y = y, from = "pin" })
		end
	elseif current and current.from == "pin" then
		Waypoints.Clear()
	end
end

local function Owner()
	local owner = UnitGUID("player")
	if type(owner) == "string" and not Secret(owner) then
		return owner
	end
	return nil
end

local function RememberPin(owner, map, x, y)
	ns.db.seenPins[owner] = map and { map = map, x = x, y = y } or false
end

-- Catches up with the pin (at login, and when switched on): one placed, moved or removed while
-- TimmyUI wasn't looking leads the arrow; one already followed (and maybe reached or dropped
-- since) doesn't come back.
local function SyncPin()
	local owner = Owner()
	if not owner then
		return
	end
	local map, x, y = PinNow()
	local seen = SeenPin(owner)
	if seen == nil then
		if map and not current then
			Follow(map, x, y)
		end
	elseif not (map and seen and Same(seen, map, x, y)) and not (map == nil and seen == false) then
		Follow(map, x, y)
	end
	RememberPin(owner, map, x, y)
end

-- The game's map pin was placed, moved or removed (Ctrl+click on the world map, a [Map Pin]
-- link, /mappin): the arrow follows it.
local function OnUserWaypoint()
	if not Waypoints.Enabled() then
		return
	end
	local map, x, y = PinNow()
	Follow(map, x, y)
	local owner = Owner()
	if owner then
		RememberPin(owner, map, x, y)
	end
end

-- TomTom's waypoint call, for addons that lead you somewhere through it, while TomTom itself
-- isn't loaded (its README invites other addons to answer it; AddWaypoint is all they need).
-- Questie keeps the returned uid in its saved variables and hands it back to RemoveWaypoint, so
-- the uid is a plain table { map, x, y, title =, from = } and is matched by those. Answered only
-- while waypoints are on: switched off, the global goes, and those addons fall back to what they
-- do without TomTom (TimmyTools prints the coordinates, Questie hides its TomTom entries).
local shim = {
	timmyUI = true,
	AddWaypoint = function(_, map, x, y, opts)
		map, x, y = Number(map), Number(x), Number(y)
		if not (Waypoints.Enabled() and map and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1) then
			return nil
		end
		opts = type(opts) == "table" and opts or {}
		local title = type(opts.title) == "string" and opts.title ~= "" and opts.title or nil
		local from = type(opts.from) == "string" and opts.from or nil
		Waypoints.Place({ map = map, x = x * 100, y = y * 100, title = title, from = from })
		return { map, x, y, title = title, from = from }
	end,
	RemoveWaypoint = function(_, uid)
		if not (Waypoints.Enabled() and type(uid) == "table" and current) then
			return
		end
		local x, y = Number(uid[2]), Number(uid[3])
		if x and y and Same(current, uid[1], x * 100, y * 100) and current.title == uid.title then
			Waypoints.Clear()
		end
	end,
}
-- Set at load (an addon may look before login); taken back at login if waypoints are off.
if TomTom == nil then
	TomTom = shim
end

local function SyncShim()
	if Waypoints.Enabled() then
		if TomTom == nil then
			TomTom = shim
		end
	elseif TomTom == shim then
		TomTom = nil
	end
end

------------------------------------------------------------------------------

function Waypoints.OtherAddonLoaded()
	if not (C_AddOns and C_AddOns.IsAddOnLoaded) then
		return false
	end
	local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, OTHER_ADDON)
	return ok and loaded == true
end

-- The waypoint saved by the character you are playing, if any.
local function Restore()
	local owner = UnitGUID("player")
	local saved = type(owner) == "string" and ns.db.savedWaypoints[owner]
	if type(saved) == "table" then
		Waypoints.Set(saved)
	end
end

function Waypoints.Init()
	otherAddon = Waypoints.OtherAddonLoaded()
	if otherAddon then
		if ns.db.waypoints then
			ns.Print(L.WAY_OTHER_ADDON)
		end
		return
	end
	SLASH_TIMMYUIWAY1 = "/way"
	SlashCmdList.TIMMYUIWAY = Waypoints.Command
	if ns.WayArrow then
		ns.WayArrow.Init()
	end
	if ns.WayMarker then
		ns.WayMarker.Init()
	end
	if ns.WayMapClick then
		ns.WayMapClick.Init()
	end
	SyncShim()
	if Waypoints.Enabled() then
		Restore()
		SyncPin()
	end
	if ns.WayCorpse then
		ns.WayCorpse.Init()
	end
	ns.RegisterEvent("USER_WAYPOINT_UPDATED", OnUserWaypoint)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
		local lines = held
		held = {}
		for _, text in ipairs(lines) do
			ns.Print(text)
		end
	end)
	ns.On("SETTING_CHANGED", function(key)
		if key == "waypoints" then
			SyncShim()
			if Waypoints.Enabled() then
				if not current then
					Restore()
				end
				SyncPin()
			end
			Changed()
		end
	end)
end
