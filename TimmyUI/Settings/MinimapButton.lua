-- General > Minimap button: a button with the GREY logo on the minimap's edge. A click opens the settings
-- window, another closes it; dragging moves the button along the edge (kept in the profile). On until switched off
-- (/grey > General).
--
-- It is built as any addon's minimap button: a named button on the Minimap with its picture in
-- button.icon and the game's gold ring around it. Addons that gather such buttons (EllesmereUI's
-- minimap puts them in its group, or on its row) take it like the others; once another addon has
-- placed it, it stays where that addon wants it. They look for buttons at login and follow each
-- one's Show and Hide after that, so it is made at login even while it is off, hidden.
local ADDON, ns = ...
local L = ns.L

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local LOGO = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Grey.tga" -- the AddOns list's icon too (TOC)
local RING = "Interface\\Minimap\\MiniMap-TrackingBorder"
local GLOW = "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight"
local SIZE = 31
local ICON = 20 -- fills the ring's opening; the ring covers its corners
local OUT = 5 -- from the map's edge to the button's middle

local button
local angle = 0 -- where on the edge, in degrees: 0 right, 90 up
local placing = false
local theirs = false -- another addon placed it

-- Puts the button on the minimap's edge at `angle`: round, or square where the map is.
local function Place()
	if theirs then
		return
	end
	local x, y = math.cos(math.rad(angle)), math.sin(math.rad(angle))
	if GetMinimapShape and GetMinimapShape() == "SQUARE" then
		local longer = math.max(math.abs(x), math.abs(y))
		x, y = x / longer, y / longer
	end
	placing = true
	button:ClearAllPoints()
	button:SetPoint(
		"CENTER",
		Minimap,
		"CENTER",
		x * (Minimap:GetWidth() / 2 + OUT),
		y * (Minimap:GetHeight() / 2 + OUT)
	)
	placing = false
end

-- While dragged: towards the mouse.
local function Follow()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	local middleX, middleY = Minimap:GetCenter()
	angle = math.deg(math.atan2(y / scale - middleY, x / scale - middleX)) % 360
	Place()
end

local function ShowTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText(L.MINIMAP_BUTTON_TITLE, 1, 1, 1)
	GameTooltip:AddLine(L.MINIMAP_BUTTON_CLICK)
	if not theirs then
		GameTooltip:AddLine(L.MINIMAP_BUTTON_DRAG)
	end
	GameTooltip:Show()
end

local function Build()
	button = CreateFrame("Button", "TimmyUIMinimapButton", Minimap)
	button:SetSize(SIZE, SIZE)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:SetHighlightTexture(GLOW)
	-- The ring's art has its opening a little off its middle, as drawn for this client's family.
	local modern = WOW_PROJECT_ID ~= nil and WOW_PROJECT_ID == WOW_PROJECT_MAINLINE
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetTexture(LOGO)
	button.icon:SetSize(ICON, ICON)
	button.icon:SetPoint("CENTER", button, "TOPLEFT", modern and 15.5 or 16.6, modern and -15.5 or -16.2)
	local ring = button:CreateTexture(nil, "OVERLAY")
	ring:SetTexture(RING)
	ring:SetSize(modern and 50 or 53, modern and 50 or 53)
	ring:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)

	button:RegisterForClicks("AnyUp")
	button:SetScript("OnClick", function()
		GameTooltip:Hide()
		ns.Window.Toggle()
	end)
	button:RegisterForDrag("LeftButton")
	button:SetScript("OnDragStart", function(self)
		if not theirs then
			GameTooltip:Hide()
			self:SetScript("OnUpdate", Follow)
		end
	end)
	button:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
		ns.Set("minimapAngle", angle)
	end)
	button:SetScript("OnEnter", ShowTooltip)
	button:SetScript("OnLeave", GameTooltip_Hide)
	hooksecurefunc(button, "SetPoint", function()
		theirs = theirs or not placing
	end)
end

-- Show and Hide by name: addons that gather buttons listen to those.
local function Update()
	if ns.db.minimapButton then
		button:Show()
	else
		button:Hide()
	end
end

function MinimapButton.Init()
	if not Minimap then
		return
	end
	Build()
	angle = ns.db.minimapAngle
	Place()
	Update()
	ns.On("SETTING_CHANGED", function(key)
		if key == "minimapButton" then
			Update()
			-- EllesmereUI's minimap lays out its group and its row again only when told.
			if _EMM_ApplyMinimap then
				_EMM_ApplyMinimap()
			end
		elseif key == "minimapAngle" then
			angle = ns.db.minimapAngle
			Place()
		end
	end)
end

--- For tests: the button.
function MinimapButton.Button()
	return button
end
