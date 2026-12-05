-- Waypoints > the map marker: Blizzard's map pin look, on the world map where the waypoint is:
-- on its own map, and on the maps around it (its zone, its continent). It only shows the spot:
-- the mouse goes through it to the map and to the icons under it (their tooltips, the map's
-- cursor coordinates). While the game's own map pin is on the spot, the game's pin shows it.
--
-- It is TimmyUI's own frame on the map's canvas, not a pin from the map's own pin pools (those
-- make the map run addon code, which the game can then block in a fight). It follows the map:
-- placed again when the map changes, zooms or shows.
local _, ns = ...

local Marker = {}
ns.WayMarker = Marker

local ATLAS = "Waypoint-MapPin-Tracked"
local FALLBACK = "Interface\\Minimap\\Minimap-Waypoint-MapPin-Tracked"
local SIZE = 30
local LEVEL = 2000 -- above the map's own pins and other addons' markers
local MAP_CONTINENT = 2

local marker

-- Frame strata, lowest first: the marker goes on the map's, or HIGH if that is lower (other
-- addons' map icons sit at HIGH).
local STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
local STRATUM = {}
for i, name in ipairs(STRATA) do
	STRATUM[name] = i
end

local function Strata(map)
	local own = map:GetFrameStrata()
	if STRATUM[own] and STRATUM[own] > STRATUM.HIGH then
		return own
	end
	return "HIGH"
end

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function Number(value)
	if type(value) == "number" and not Secret(value) and value == value then
		return value
	end
	return nil
end

-- Where `way` is on map `shown` (0-1 each way), or nil when it isn't on it. A map around the
-- waypoint's (a zone round a cave, a continent round a zone) gets it through the waypoint
-- map's place on it; the world map (and anything above it) doesn't.
function Marker.OnMap(way, shown)
	if shown == way.map then
		return way.x / 100, way.y / 100
	end
	local info = C_Map.GetMapInfo(shown)
	if not (info and Number(info.mapType) and info.mapType >= MAP_CONTINENT) then
		return nil
	end
	local ok, minX, maxX, minY, maxY = pcall(C_Map.GetMapRectOnMap, way.map, shown)
	minX, maxX, minY, maxY = Number(minX), Number(maxX), Number(minY), Number(maxY)
	if not (ok and minX and maxX and minY and maxY) or maxX <= minX or maxY <= minY then
		return nil
	end
	local x = minX + (way.x / 100) * (maxX - minX)
	local y = minY + (way.y / 100) * (maxY - minY)
	if x < 0 or x > 1 or y < 0 or y > 1 then
		return nil
	end
	return x, y
end

-- Puts the marker where the waypoint is on the map shown now, the same size on the screen at
-- any zoom.
function Marker.Place()
	if not marker then
		return
	end
	local map = WorldMapFrame
	local way = ns.Waypoints.Current()
	-- The game's own pin, or its corpse icon, shows those.
	if not (way and ns.Waypoints.Enabled() and map:IsShown()) or way.from == "corpse" or ns.Waypoints.PinAt(way) then
		marker:Hide()
		return
	end
	local shown = Number(map:GetMapID())
	local x, y
	if shown then
		x, y = Marker.OnMap(way, shown)
	end
	local canvas = map:GetCanvas()
	local zoom, width, height = Number(map:GetCanvasScale()), Number(canvas:GetWidth()), Number(canvas:GetHeight())
	if not (x and zoom and zoom > 0 and width and height) then
		marker:Hide()
		return
	end
	local scale = 1 / zoom
	marker:SetFrameStrata(Strata(map))
	marker:SetScale(scale)
	marker:ClearAllPoints()
	marker:SetPoint("CENTER", canvas, "TOPLEFT", width * x / scale, -height * y / scale)
	marker:Show()
end

local function Build()
	if marker or not (WorldMapFrame and WorldMapFrame.GetCanvas) then
		return
	end
	local map = WorldMapFrame
	local canvas = map:GetCanvas()
	marker = CreateFrame("Frame", nil, canvas)
	marker:SetSize(SIZE, SIZE)
	marker:SetFrameLevel(math.min(canvas:GetFrameLevel() + LEVEL, 9000))
	local pin = marker:CreateTexture(nil, "OVERLAY")
	pin:SetAllPoints(marker)
	if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(ATLAS) then
		pin:SetAtlas(ATLAS)
	else
		pin:SetTexture(FALLBACK)
	end
	marker:EnableMouse(false)
	marker:Hide()
	hooksecurefunc(map, "OnMapChanged", Marker.Place)
	hooksecurefunc(map, "OnCanvasScaleChanged", Marker.Place)
	map:HookScript("OnShow", Marker.Place)
	canvas:HookScript("OnSizeChanged", Marker.Place)
	Marker.Place()
end

-- For tests.
function Marker.Frame()
	return marker
end

function Marker.Init()
	ns.Waypoints.OnChange(Marker.Place)
	-- The game's pin placed or removed on the spot: its pin or this marker shows it.
	ns.RegisterEvent("USER_WAYPOINT_UPDATED", Marker.Place)
	if WorldMapFrame then
		Build()
	else
		ns.RegisterEvent("ADDON_LOADED", function(name)
			if name == "Blizzard_WorldMap" then
				Build()
			end
		end)
	end
end
