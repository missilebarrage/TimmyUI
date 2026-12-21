-- Waypoints > the arrow: on the screen (under the middle and to the right, where TomTom's arrow
-- was), it points to the waypoint as you move and turn: green when you face it, yellow when it
-- is to the side, red when it is behind you. The waypoint's name and distance are under it, or
-- the zone it is in when no direction can be given (another continent, an instance).
-- Left-click: the world map at the waypoint; right-click: drop the waypoint. Move it with /grey
-- move or in Edit Mode.
local _, ns = ...
local L = ns.L
local Feed = ns.Feed

local Arrow = {}
ns.WayArrow = Arrow

local ATLAS = "ui-hud-minimap-arrow-questtracking-2x" -- the game's gold arrow, grayed and tinted
local FALLBACK = "Interface\\Minimap\\MinimapArrow"
local ARROW_SIZE = 46
local WIDTH, HEIGHT = 160, 88
local TICK = 0.03 -- seconds between updates
local AHEAD = { 0.3, 1, 0.35 }
local SIDE = { 1, 0.82, 0.2 }
local BEHIND = { 1, 0.3, 0.25 }
local TITLE_SIZE, DISTANCE_SIZE = 13, 12

local anchor -- placed by wayX/wayY; the mover's box hangs on it
local holder -- what shows while there's a waypoint
local button, arrow, title, distance
local wait = 0
local shownTitle, shownDistance

local function Lerp(a, b, t)
	return a + (b - a) * t
end

-- The arrow's color for a direction (radians from straight ahead): green ahead, yellow to the
-- side, red behind.
function Arrow.Color(angle)
	local off = math.abs((angle + math.pi) % (2 * math.pi) - math.pi) / math.pi -- 0 ahead, 1 behind
	local from, to, t = AHEAD, SIDE, off * 2
	if off > 0.5 then
		from, to, t = SIDE, BEHIND, (off - 0.5) * 2
	end
	return Lerp(from[1], to[1], t), Lerp(from[2], to[2], t), Lerp(from[3], to[3], t)
end

local function SetTexts(titleText, distanceText)
	if titleText ~= shownTitle then
		shownTitle = titleText
		title:SetText(titleText)
	end
	if distanceText ~= shownDistance then
		shownDistance = distanceText
		distance:SetText(distanceText)
	end
end

-- Points the arrow and writes the distance, for where you are now.
function Arrow.Refresh()
	local Waypoints = ns.Waypoints
	local way = Waypoints.Current()
	if not (holder and holder:IsShown() and way) then
		return
	end
	local yards, angle = Waypoints.Heading()
	if yards then
		Waypoints.Check(yards)
		if Waypoints.Current() ~= way then
			return -- arrived: it is gone
		end
	end
	if yards and angle then
		arrow:SetRotation(angle)
		arrow:SetVertexColor(Arrow.Color(angle))
		arrow:Show()
	else
		arrow:Hide()
	end
	local where
	if yards then
		where = Waypoints.Yards(yards)
	else
		where = L.WAY_ELSEWHERE:format(Waypoints.MapName(way.map))
	end
	SetTexts(Waypoints.Label(way), where)
end

local function OnUpdate(_, elapsed)
	wait = wait - elapsed
	if wait > 0 then
		return
	end
	wait = TICK
	Arrow.Refresh()
end

-- Shows the arrow while there is a waypoint (and waypoints are on).
function Arrow.Update()
	if not holder then
		return
	end
	local show = ns.Waypoints.Enabled() and ns.Waypoints.Current() ~= nil
	holder:SetShown(show)
	if show then
		wait = 0
		shownTitle, shownDistance = nil, nil
		Arrow.Refresh()
	end
end

local function ShowTooltip(self)
	local way = ns.Waypoints.Current()
	if not way then
		return
	end
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText(ns.Waypoints.Label(way))
	GameTooltip:AddLine(ns.Waypoints.MapName(way.map) .. " " .. ("%.1f, %.1f"):format(way.x, way.y), 1, 1, 1)
	GameTooltip:AddLine(L.WAY_ARROW_HINT, 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end

local function ApplyFont()
	if title then
		ns.Fonts.Set(title, TITLE_SIZE)
		ns.Fonts.Set(distance, DISTANCE_SIZE)
	end
end

local function MoverLayout(box)
	box:SetSize(WIDTH, HEIGHT)
	box:ClearAllPoints()
	box:SetPoint("CENTER", anchor, "CENTER", 0, 0)
end

local function Build()
	anchor = CreateFrame("Frame", "TimmyUIWayAnchor", UIParent)
	anchor:SetSize(WIDTH, HEIGHT)
	anchor:SetMovable(true)
	anchor:SetClampedToScreen(true)
	Feed.PlaceFrame(anchor, "wayX", "wayY")

	holder = CreateFrame("Frame", nil, anchor)
	holder:SetAllPoints(anchor)
	holder:Hide()
	holder:SetScript("OnUpdate", OnUpdate)

	button = CreateFrame("Button", "TimmyUIWayArrow", holder)
	button:SetSize(ARROW_SIZE + 6, ARROW_SIZE + 6)
	button:SetPoint("TOP", holder, "TOP", 0, 0)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:SetScript("OnClick", function(_, mouseButton)
		if mouseButton == "RightButton" then
			ns.Waypoints.Remove()
		else
			ns.Waypoints.OpenMap()
		end
	end)
	button:SetScript("OnEnter", ShowTooltip)
	button:SetScript("OnLeave", GameTooltip_Hide)

	arrow = button:CreateTexture(nil, "ARTWORK")
	arrow:SetSize(ARROW_SIZE, ARROW_SIZE)
	arrow:SetPoint("CENTER", button, "CENTER", 0, 0)
	local hasAtlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(ATLAS)
	if hasAtlas then
		arrow:SetAtlas(ATLAS)
	else
		arrow:SetTexture(FALLBACK)
	end
	arrow:SetDesaturated(true)

	title = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	title:SetPoint("TOP", button, "BOTTOM", 0, -2)
	title:SetWidth(WIDTH)
	title:SetWordWrap(false)
	distance = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	distance:SetPoint("TOP", title, "BOTTOM", 0, -2)
	distance:SetTextColor(0.8, 0.8, 0.8)
	ApplyFont()

	ns.Mover.Add({
		target = anchor,
		label = L.WAY_MOVER,
		xKey = "wayX",
		yKey = "wayY",
		layout = MoverLayout,
		enabled = function()
			return ns.Waypoints.Enabled()
		end,
	})
	ns.Mover.Update()
end

function Arrow.ResetPosition()
	ns.Set("wayX", ns.DEFAULTS.wayX)
	ns.Set("wayY", ns.DEFAULTS.wayY)
end

-- For tests.
function Arrow.Parts()
	return { anchor = anchor, holder = holder, button = button, arrow = arrow, title = title, distance = distance }
end

function Arrow.Init()
	Build()
	ns.Waypoints.OnChange(Arrow.Update)
	ns.On("SETTING_CHANGED", function(key)
		if key == "wayX" or key == "wayY" then
			Feed.PlaceFrame(anchor, "wayX", "wayY")
		elseif key == "font" then
			ApplyFont()
		elseif key == "waypoints" then
			ns.Mover.Update()
		end
	end)
	Arrow.Update()
end
