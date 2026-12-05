-- Waypoints > your corpse: once you release your spirit, the waypoint is your corpse ("Your
-- corpse"), and the arrow leads you back to it. Alive again (at your corpse, at a spirit
-- healer, or brought back by someone), it removes itself and the waypoint you had before comes
-- back. Walking up to it doesn't drop it (you still accept the resurrection). On unless
-- switched off, while waypoints are on (/timmy > Waypoints).
--
-- The world map shows the game's own corpse icon, so TimmyUI's marker stays off it. The corpse
-- is looked for on your zone's map and on your continent's (it can lie in the next zone), once
-- a second while you are a ghost until it is found. It isn't kept over /reload (it is found
-- again); the waypoint before it is.
local _, ns = ...
local L = ns.L

local Corpse = {}
ns.WayCorpse = Corpse

local POLL = 1 -- seconds between looks while the corpse isn't found yet
local MAP_CONTINENT = 2

local previous -- the waypoint before the corpse's: { map, x, y, title, from }
local led = false -- the corpse's waypoint was set for this death (removing it is your call)
local looking = false

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function Number(value)
	if type(value) == "number" and not Secret(value) and value == value then
		return value
	end
	return nil
end

local function On()
	return ns.Waypoints.Enabled() and ns.db.wayCorpse == true
end

local function Ghost()
	local ok, ghost = pcall(UnitIsGhost, "player")
	return ok and ghost == true
end

-- Your zone's map, then its continent's.
local function Maps()
	local maps = {}
	local id = ns.Waypoints.PlayerZone()
	for _ = 1, 4 do
		local info = id and C_Map.GetMapInfo(id)
		if not info then
			break
		end
		maps[#maps + 1] = id
		if info.mapType <= MAP_CONTINENT then
			break
		end
		id = Number(info.parentMapID)
	end
	return maps
end

-- Where your corpse is: its zone's map and x, y (0-100), or nil while the game doesn't say.
function Corpse.Position()
	if not (C_DeathInfo and C_DeathInfo.GetCorpseMapPosition) then
		return nil
	end
	for _, map in ipairs(Maps()) do
		local ok, position = pcall(C_DeathInfo.GetCorpseMapPosition, map)
		local x = ok and type(position) == "table" and Number(position.x)
		local y = ok and type(position) == "table" and Number(position.y)
		if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
			local zone, zoneX, zoneY = ns.WayMapClick.Zone(map, x, y)
			return zone, zoneX * 100, zoneY * 100
		end
	end
	return nil
end

-- Makes your corpse the waypoint (noting the one before). True once it is.
local function Lead()
	if led then
		return true
	end
	local map, x, y = Corpse.Position()
	if not map then
		return false
	end
	local current = ns.Waypoints.Current()
	if current and current.from ~= "corpse" then
		previous = { map = current.map, x = current.x, y = current.y, title = current.title, from = current.from }
	end
	led = true
	ns.Waypoints.Place({ map = map, x = x, y = y, title = L.WAY_CORPSE, from = "corpse" })
	return true
end

-- While you are a ghost: looks for the corpse until it is found.
local function Look()
	if looking then
		return
	end
	local function Try()
		looking = false
		if not (On() and Ghost()) or Lead() then
			return
		end
		looking = true
		C_Timer.After(POLL, Try)
	end
	Try()
end

-- Alive again: the corpse's waypoint goes, and the one before comes back (quietly when
-- waypoints were just switched off).
local function Recovered(quiet)
	local current = ns.Waypoints.Current()
	if current and current.from == "corpse" then
		if previous and not quiet then
			ns.Waypoints.Place(previous)
		elseif previous then
			ns.Waypoints.Set(previous)
		else
			ns.Waypoints.Clear()
		end
	end
	previous, led = nil, false
end

local function OnAliveOrGhost()
	if Ghost() then
		Look() -- released: a ghost
	else
		Recovered() -- brought back before releasing
	end
end

-- For tests.
function Corpse.Previous()
	return previous
end

function Corpse.Init()
	ns.RegisterEvent("PLAYER_ALIVE", OnAliveOrGhost)
	ns.RegisterEvent("PLAYER_UNGHOST", function()
		Recovered()
	end)
	ns.RegisterEvent("PLAYER_DEAD", function()
		led = false -- a new death: a new corpse
	end)
	ns.On("SETTING_CHANGED", function(key)
		if key ~= "wayCorpse" and key ~= "waypoints" then
			return
		end
		if On() then
			Look()
		else
			local current = ns.Waypoints.Current()
			if current and current.from == "corpse" then
				Recovered(true)
			end
		end
	end)
	-- Logged in (or reloaded) as a ghost.
	if Ghost() then
		Look()
	end
end
