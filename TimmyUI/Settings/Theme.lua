-- The settings window's look, shared by the window (Window.lua), its controls (Widgets.lua) and
-- the setup wizard (Wizard.lua): flat surfaces, square corners and 1px borders, drawn from plain
-- frames and colours, a look modeled on EllesmereUI's options window so the two sit well together
-- (none of EllesmereUI's art or code is used, and nothing here needs it). The accent is
-- EllesmereUI's own while it is loaded (it follows its theme), else TimmyUI's (#DCA77F); the text
-- is Expressway when an addon shares it through SharedMedia (EllesmereUI does), else TimmyUI's
-- font (General > Font).
local _, ns = ...

local Theme = {}
ns.Theme = Theme

-- Colours, r, g, b, a.
Theme.COLORS = {
	base = { 0.071, 0.071, 0.071, 0.98 }, -- #121212, under everything
	sidebar = { 0.110, 0.106, 0.098, 1 }, -- #1C1B19
	header = { 0.129, 0.122, 0.118, 1 }, -- #211F1E
	content = { 0.118, 0.110, 0.106, 1 }, -- #1E1C1B
	footer = { 0.098, 0.094, 0.090, 1 }, -- #191817
	outline = { 0, 0, 0, 1 }, -- the window's edge
	line = { 1, 1, 1, 0.05 }, -- separators
	bandOdd = { 0, 0, 0, 0.10 },
	bandEven = { 0, 0, 0, 0.20 },
	field = { 0.102, 0.094, 0.086, 1 }, -- #1A1816: dropdowns, menus, cards
	box = { 0.114, 0.106, 0.098, 1 }, -- #1D1B19: checkboxes
	input = { 0.122, 0.122, 0.122, 0.85 }, -- #1F1F1F: text boxes
	button = { 0.090, 0.078, 0.071, 0.6 }, -- #171412
	toggleOff = { 0.267, 0.267, 0.267, 0.65 }, -- #444
	track = { 1, 1, 1, 0.16 }, -- a slider's track
	edge = { 1, 1, 1, 0.14 }, -- the border of a control
	edgeHover = { 1, 1, 1, 0.30 },
	tip = { 0.067, 0.067, 0.067, 0.92 }, -- #111111: help tooltips
	tipBorder = { 1, 1, 1, 0.15 },
	hover = { 1, 1, 1, 0.06 }, -- under a pointed-at row
	wizard = { 0.078, 0.067, 0.059, 1 }, -- #14110F
	dim = { 0, 0, 0, 0.5 }, -- the screen behind the wizard
	red = { 1, 0.35, 0.35 },
	green = { 0.4, 0.86, 0.4 },
	dark = { 0.078, 0.067, 0.059 }, -- text on the accent
}

-- White text strengths.
Theme.WHITE = {
	bright = 1, -- selected, titles
	label = 0.9, -- a control's name
	hover = 0.86, -- a pointed-at sidebar row
	idle = 0.6, -- sidebar rows, tabs
	dim = 0.53, -- descriptions
	muted = 0.41, -- section titles
	faint = 0.3, -- placeholders
}

local EXPRESSWAY = "Expressway" -- EllesmereUI's options font, by its SharedMedia name
local BASE_HEIGHT = 1440 -- screens this tall show the window at 1 unit per pixel

local fonts = {} -- size -> font object
local accentListeners = {}
local accentHooked = false

--- The accent: EllesmereUI's while it is loaded, else TimmyUI's own. r, g, b.
function Theme.Accent()
	return ns.Popover.Accent()
end

-- EllesmereUI calls this on every step while its colour picker is dragged, without guarding
-- against errors.
local function AccentChanged()
	for _, fn in ipairs(accentListeners) do
		pcall(fn)
	end
end

--- Calls fn() whenever EllesmereUI's accent changes.
function Theme.OnAccent(fn)
	accentListeners[#accentListeners + 1] = fn
	if accentHooked then
		return
	end
	local E = EllesmereUI
	if type(E) == "table" and type(E.RegAccent) == "function" then
		accentHooked = pcall(E.RegAccent, { type = "callback", fn = AccentChanged })
	end
end

local function SharedMediaPath(name)
	if not LibStub then
		return nil
	end
	local found, lib = pcall(LibStub, "LibSharedMedia-3.0", true)
	if not (found and type(lib) == "table") then
		return nil
	end
	local ok, path = pcall(lib.Fetch, lib, "font", name, true)
	if ok and type(path) == "string" and path ~= "" then
		return path
	end
	return nil
end

--- The window's font file: Expressway when an addon shares it (EllesmereUI does), else TimmyUI's font.
function Theme.FontPath()
	return SharedMediaPath(EXPRESSWAY) or ns.Fonts.Path()
end

local function Apply(font, size)
	local ok, valid = pcall(font.SetFont, font, Theme.FontPath(), size, "")
	if not ok or valid == false then
		font:SetFont(ns.Fonts.DefaultPath(), size, "")
	end
	font:SetShadowColor(0, 0, 0, 0)
	font:SetShadowOffset(0, 0)
end

--- The window's font at `size` (one font object a size, shared).
function Theme.Font(size)
	local font = fonts[size]
	if not font then
		font = CreateFont("TimmyUISettingsFont" .. size)
		fonts[size] = font
		Apply(font, size)
	end
	return font
end

--- A line of text on `parent`: white at `alpha` (default 1), `size` points.
function Theme.Text(parent, size, alpha, justify, layer)
	local text = parent:CreateFontString(nil, layer or "OVERLAY")
	text:SetFontObject(Theme.Font(size))
	text:SetTextColor(1, 1, 1, alpha or 1)
	text:SetJustifyH(justify or "LEFT")
	text:SetWordWrap(false)
	return text
end

--- A block of text that wraps, `width` wide.
function Theme.Paragraph(parent, size, alpha, width)
	local text = Theme.Text(parent, size, alpha)
	text:SetWordWrap(true)
	text:SetJustifyV("TOP")
	if width then
		text:SetWidth(width)
	end
	return text
end

function Theme.Fill(region, color, layer)
	return ns.Popover.Fill(region, color, layer)
end

--- A 1px border inside `region`'s edges; recolour it with Theme.Recolor.
function Theme.Border(region, color)
	return ns.Popover.Border(region, color)
end

function Theme.Recolor(edges, r, g, b, a)
	for _, edge in ipairs(edges) do
		edge:SetColorTexture(r, g, b, a or 1)
	end
end

--- A 1px line along `region`'s `side` ("TOP", "BOTTOM", "LEFT" or "RIGHT").
function Theme.Line(region, side, color, layer)
	local line = region:CreateTexture(nil, layer or "BORDER")
	line:SetColorTexture(unpack(color or Theme.COLORS.line))
	local pixel = ns.Popover.Pixel(region)
	if side == "TOP" or side == "BOTTOM" then
		line:SetPoint(side .. "LEFT")
		line:SetPoint(side .. "RIGHT")
		line:SetHeight(pixel)
	else
		line:SetPoint("TOP" .. side)
		line:SetPoint("BOTTOM" .. side)
		line:SetWidth(pixel)
	end
	return line
end

--- The window's scale: one unit is one screen pixel, times the screen's height over 1440 (from
--- 1 to 2), as EllesmereUI sizes its window, whatever the UI scale.
function Theme.Scale()
	local _, height = GetPhysicalScreenSize()
	local parent = UIParent:GetEffectiveScale()
	if not (type(height) == "number" and height > 0 and type(parent) == "number" and parent > 0) then
		return 1
	end
	local panel = math.min(2, math.max(1, height / BASE_HEIGHT))
	return panel * 768 / height / parent
end

ns.On("SETTING_CHANGED", function(key)
	if key == "font" then
		for size, font in pairs(fonts) do
			Apply(font, size)
		end
	end
end)
