-- Waypoints > Shift+click on the world map: the waypoint goes where you click. On a map icon (a
-- quest giver, a flight master, a dungeon entrance; any addon's) it goes to the icon, named as
-- the icon names itself (Questie's) or as its tooltip does (the game's and most addons', and
-- Leatrix Maps' own tooltips); elsewhere, to that spot, unnamed. On a continent's map the spot is
-- put on the map of the zone under it. Shift alone (Ctrl+click is the game's own map pin,
-- Ctrl+Shift belongs to other addons), a click and not a drag (Shift+drag pans a zoomed map),
-- and not while typing in chat (Shift+click puts links there). On unless switched off,
-- while waypoints are on (/timmy > Waypoints).
--
-- It listens to the game's mouse events and reads what is under the mouse, so it hooks neither
-- the map nor the icons on it, and no addon code runs inside the map's own clicks. The icons keep
-- their own click: Questie's quest givers also ask whether to hide the quest (Ctrl+click them for
-- the waypoint alone), Leatrix's dungeon icons open their map. The game's own map pin keeps its
-- Shift+click (sharing it): the arrow follows that pin anyway. Clicks on other addons' maps laid
-- over the world map (Leatrix's dungeon maps) aren't on the world map, and set nothing.
local _, ns = ...
local L = ns.L

local MapClick = {}
ns.WayMapClick = MapClick

local ICON_SIZE = 80 -- canvas units: a frame this small is an icon (the waypoint goes to its middle)
local DRAG = 5 -- UIParent units the mouse may move between press and release for a click
local MAX_TITLE = 80 -- bytes: a longer first tooltip line isn't a name
local MAP_CONTINENT, MAP_ZONE = 2, 3
local GAME_PIN = "WaypointLocationPinTemplate"
-- Tooltips of addons that draw display-only icons on the map and show their own tooltip.
local OWN_TOOLTIPS = { "LeaMapsPOITooltip", "LeaMapsDungeonTooltip" }

local pending -- the click being made: { map, x, y, title, questie, cursorX, cursorY }
local questieNote = false -- said once a session

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

local function Number(value)
	if type(value) == "number" and not Secret(value) and value == value then
		return value
	end
	return nil
end

local function Parent(region)
	local ok, parent = pcall(region.GetParent, region)
	return ok and parent or nil
end

-- Whether you are typing in chat (Shift+click links things into it then).
local function Typing()
	local util = ChatFrameUtil
	local get = util and util.GetActiveWindow or ChatEdit_GetActiveWindow
	if type(get) ~= "function" then
		return false
	end
	local ok, window = pcall(get)
	return ok and window ~= nil
end

-- What the left button would click: the topmost frame under the mouse that doesn't let the
-- left button through (a route's hover strip lets it through to the map).
local function Focus()
	if not GetMouseFoci then
		return nil
	end
	local ok, foci = pcall(GetMouseFoci)
	if not (ok and type(foci) == "table") then
		return nil
	end
	for _, region in ipairs(foci) do
		local through = false
		if type(region.ShouldButtonPassThrough) == "function" then
			local fine, passes = pcall(region.ShouldButtonPassThrough, region, "LeftButton")
			through = fine and passes == true
		end
		if not through then
			return region
		end
	end
	return nil
end

-- Whether `region` is the world map itself (its scroll frame, where nothing sits) or something
-- on its canvas, rather than one of the buttons over the map or another addon's map laid over it.
local function OnMap(region, map)
	local canvas, scroll = map:GetCanvas(), map.ScrollContainer
	if region == scroll or region == canvas then
		return true
	end
	for _ = 1, 20 do
		region = region and Parent(region)
		if region == canvas then
			return true
		elseif region == nil or region == scroll or region == map or region == UIParent then
			return false
		end
	end
	return false
end

-- Whether `region` sits on the canvas (for tooltip owners).
local function OnCanvas(region, canvas)
	for _ = 1, 20 do
		region = region and Parent(region)
		if region == canvas then
			return true
		elseif region == nil then
			return false
		end
	end
	return false
end

-- Where a point of the screen (the cursor's units) is on the canvas: 0-1 each way.
local function CanvasPoint(canvas, px, py)
	local scale = Number(canvas:GetEffectiveScale())
	local left, top = Number(canvas:GetLeft()), Number(canvas:GetTop())
	local width, height = Number(canvas:GetWidth()), Number(canvas:GetHeight())
	if not (scale and left and top and width and height and scale > 0 and width > 0 and height > 0) then
		return nil
	end
	return (px / scale - left) / width, (top - py / scale) / height
end

-- Where an icon is on the shown map (0-1): a map pin's own position, else its middle when it is
-- icon-sized; nil for anything bigger.
local function IconSpot(icon, canvas)
	for _, pin in ipairs({ icon, Parent(icon) }) do
		if pin and pin ~= canvas and type(pin.GetPosition) == "function" and pin.owningMap then
			local ok, x, y = pcall(pin.GetPosition, pin)
			x, y = ok and Number(x), ok and Number(y)
			if x and y then
				return x, y
			end
		end
	end
	local scale, canvasScale = Number(icon:GetEffectiveScale()), Number(canvas:GetEffectiveScale())
	local width, height = Number(icon:GetWidth()), Number(icon:GetHeight())
	local cx, cy = icon:GetCenter()
	cx, cy = Number(cx), Number(cy)
	if not (scale and canvasScale and width and height and cx and cy and canvasScale > 0) then
		return nil
	end
	local ratio = scale / canvasScale -- the icon's units in canvas units
	if width * ratio > ICON_SIZE or height * ratio > ICON_SIZE then
		return nil
	end
	return CanvasPoint(canvas, cx * scale, cy * scale)
end

-- Text as a name: without colors, icons and line breaks; nil if it isn't one.
local function Clean(text)
	if type(text) ~= "string" or Secret(text) then
		return nil
	end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
	text = text:gsub("|n", " "):gsub("\n", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	if text == "" or #text > MAX_TITLE then
		return nil
	end
	return text
end

-- A tooltip's first line, as a name.
local function FirstLine(name)
	local line = _G[name .. "TextLeft1"]
	return line and line.GetText and Clean(line:GetText()) or nil
end

-- The tooltips an icon may show: the game's, and those of addons with their own.
local function Tooltips()
	local list = { "GameTooltip" }
	for _, name in ipairs(OWN_TOOLTIPS) do
		list[#list + 1] = name
	end
	return list
end

-- The name a tooltip gives `icon`, when the tooltip is the icon's (its owner is the icon, the
-- map pin holding it, or a part of it).
local function TooltipName(icon, canvas)
	local parent = Parent(icon)
	for _, name in ipairs(Tooltips()) do
		local tip = _G[name]
		if type(tip) == "table" and tip.IsShown and tip:IsShown() then
			local owner = tip:GetOwner()
			if owner and owner ~= canvas and (owner == icon or owner == parent or Parent(owner) == icon) then
				return FirstLine(name)
			end
		end
	end
	return nil
end

-- An icon that takes no mouse but shows its own tooltip (Leatrix Maps): the one under the mouse,
-- and its name.
local function OwnTooltipIcon(canvas)
	for _, name in ipairs(OWN_TOOLTIPS) do
		local tip = _G[name]
		if type(tip) == "table" and tip.IsShown and tip:IsShown() then
			local owner = tip:GetOwner()
			if owner and OnCanvas(owner, canvas) and owner:IsMouseOver() then
				return owner, FirstLine(name)
			end
		end
	end
	return nil
end

-- A spot on a continent's (or the world's) map, put on the map of the zone under it.
function MapClick.Zone(map, x, y)
	for _ = 1, 3 do
		local ok, info = pcall(C_Map.GetMapInfoAtPosition, map, x, y)
		local child = ok and type(info) == "table" and Number(info.mapID)
		if not child or child == map or not (info.mapType == MAP_CONTINENT or info.mapType == MAP_ZONE) then
			break
		end
		local fine, minX, maxX, minY, maxY = pcall(C_Map.GetMapRectOnMap, child, map)
		minX, maxX, minY, maxY = Number(minX), Number(maxX), Number(minY), Number(maxY)
		if not (fine and minX and maxX and minY and maxY) or maxX <= minX or maxY <= minY then
			break
		end
		local cx, cy = (x - minX) / (maxX - minX), (y - minY) / (maxY - minY)
		if cx < 0 or cx > 1 or cy < 0 or cy > 1 then
			break
		end
		map, x, y = child, cx, cy
	end
	return map, x, y
end

local function Cursor()
	local x, y = GetCursorPosition()
	local scale = Number(UIParent:GetEffectiveScale())
	x, y = Number(x), Number(y)
	if x and y and scale and scale > 0 then
		return x / scale, y / scale
	end
	return nil
end

-- What a Shift+click at the mouse on the open world map means: the map, x, y (0-1), its name.
local function Read()
	local map = WorldMapFrame
	local focus = Focus()
	if not (focus and OnMap(focus, map)) then
		return nil
	end
	-- The game's own pin keeps its Shift+click (sharing it); the arrow follows it anyway.
	if rawget(focus, "pinTemplate") == GAME_PIN then
		return nil
	end
	local canvas = map:GetCanvas()
	local data = rawget(focus, "data") -- Questie's icons say what they are
	data = type(data) == "table" and data or nil
	local icon, title, x, y
	if focus == canvas or focus == map.ScrollContainer then
		icon, title = OwnTooltipIcon(canvas)
	else
		icon = focus
		title = data and Clean(data.Name) or TooltipName(focus, canvas)
	end
	if icon then
		x, y = IconSpot(icon, canvas)
	end
	if not x then
		local px, py = GetCursorPosition()
		px, py = Number(px), Number(py)
		if px and py then
			x, y = CanvasPoint(canvas, px, py)
		end
	end
	local shown = Number(map:GetMapID())
	if not (shown and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1) then
		return nil
	end
	local zone, zoneX, zoneY = MapClick.Zone(shown, x, y)
	local info = C_Map.GetMapInfo(zone)
	if not (info and Number(info.mapType) and info.mapType >= MAP_CONTINENT) then
		return nil -- the world's map (and the sea around the continents)
	end
	return {
		map = zone,
		x = zoneX * 100,
		y = zoneY * 100,
		title = title,
		questie = data ~= nil and data.Type == "available",
	}
end

local function OnMouseDown(button)
	pending = nil
	if button ~= "LeftButton" or not IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown() then
		return
	end
	local map = WorldMapFrame
	if not (ns.Waypoints.Enabled() and ns.db.wayShiftClick and map and map:IsShown() and map.GetCanvas) then
		return
	end
	if Typing() then
		return
	end
	-- Read now: the map may change on the release (a click on a continent opens the zone).
	pending = Read()
	if pending then
		pending.cursorX, pending.cursorY = Cursor()
	end
end

-- A click, not a drag: the waypoint is set.
local function OnMouseUp(button)
	local click = pending
	pending = nil
	if button ~= "LeftButton" or not click then
		return
	end
	local x, y = Cursor()
	if not (x and y and click.cursorX) or math.abs(x - click.cursorX) > DRAG or math.abs(y - click.cursorY) > DRAG then
		return
	end
	ns.Waypoints.Place({ map = click.map, x = click.x, y = click.y, title = click.title, from = "map" })
	-- Questie's quest givers have a Shift+click of their own (hide the quest): said once.
	if click.questie and not questieNote then
		questieNote = true
		ns.Waypoints.Say(L.WAY_QUESTIE_SHIFT)
	end
end

function MapClick.Init()
	ns.RegisterEvent("GLOBAL_MOUSE_DOWN", OnMouseDown)
	ns.RegisterEvent("GLOBAL_MOUSE_UP", OnMouseUp)
end
