-- The popover look TimmyUI's lists share (the loot history, the buff list): EllesmereUI's and
-- Sesh's windows. A warm near-black panel with a hairline border, a darker header strip with
-- the title in the accent colour (EllesmereUI's live accent while it is loaded) and a thin
-- white X, a list that scrolls with the mouse wheel past a set height, a thin scroll bar.
local _, ns = ...

local Popover = {}
ns.Popover = Popover

Popover.PAD = 14
Popover.HEADER = 30 -- the header strip
Popover.SECTION = 20 -- a section's title line
Popover.BAR = 3 -- the scroll bar's width
Popover.GAP = 4 -- between the popover and what it opened from
local MIN_THUMB = 16

-- EllesmereUI's panel look, as Sesh paints it.
Popover.COLORS = {
	panel = { 0.069, 0.058, 0.047, 0.95 },
	header = { 0, 0, 0, 0.45 },
	border = { 1, 1, 1, 0.08 },
	rowOdd = { 0, 0, 0, 0.10 },
	rowEven = { 0, 0, 0, 0.20 },
	track = { 1, 1, 1, 0.07 },
	thumb = { 1, 1, 1, 0.3 },
}
local COLORS = Popover.COLORS
local ACCENT = { 0.863, 0.655, 0.498 } -- EllesmereUI Forever's accent (#DCA77F), without EllesmereUI
Popover.DIM, Popover.MUTED = 0.53, 0.41 -- white text strengths
local CLOSE_ATLAS = "uitools-icon-close" -- the game's thin close X (the one EllesmereUI uses too)
local TICK_ATLAS = "lootroll-icon-checkmark" -- 15 x 13
local TICK_TEXTURE = "Interface\\Buttons\\UI-CheckBox-Check" -- the game's, without the atlas
Popover.GLYPH_ALPHA, Popover.GLYPH_HOVER_ALPHA = 0.7, 1

--- EllesmereUI's accent while it is loaded, else its Forever default: r, g, b.
function Popover.Accent()
	local E = EllesmereUI
	if type(E) == "table" and type(E.GetAccentColor) == "function" then
		local ok, r, g, b = pcall(E.GetAccentColor)
		if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
			return r, g, b
		end
	end
	return ACCENT[1], ACCENT[2], ACCENT[3]
end

function Popover.HasAtlas(name)
	return C_Texture ~= nil and C_Texture.GetAtlasInfo ~= nil and C_Texture.GetAtlasInfo(name) ~= nil
end

function Popover.Fill(region, color, layer)
	local texture = region:CreateTexture(nil, layer or "BACKGROUND")
	texture:SetAllPoints()
	texture:SetColorTexture(unpack(color))
	return texture
end

--- One physical pixel in `region`'s units.
function Popover.Pixel(region)
	local scale = region:GetEffectiveScale()
	local _, height = GetPhysicalScreenSize()
	if type(scale) == "number" and scale > 0 and type(height) == "number" and height > 0 then
		return 768 / height / scale
	end
	return 1
end

--- A hairline border inside the frame's edges.
function Popover.Border(region, color)
	local pixel = Popover.Pixel(region)
	local edges = {}
	for index, points in ipairs({
		{ "TOPLEFT", "TOPRIGHT" },
		{ "BOTTOMLEFT", "BOTTOMRIGHT" },
		{ "TOPLEFT", "BOTTOMLEFT" },
		{ "TOPRIGHT", "BOTTOMRIGHT" },
	}) do
		local edge = region:CreateTexture(nil, "BORDER")
		edge:SetColorTexture(unpack(color))
		edge:SetPoint(points[1])
		edge:SetPoint(points[2])
		if index <= 2 then
			edge:SetHeight(pixel)
		else
			edge:SetWidth(pixel)
		end
		edges[index] = edge
	end
	return edges
end

local function Font(name, size)
	local font = CreateFont(name)
	ns.Fonts.Set(font, size, "")
	font:SetShadowColor(0, 0, 0, 1)
	font:SetShadowOffset(1, -1)
	return font
end

--- The popover fonts, in TimmyUI's font: title 14, small 11, body 12 (named prefix..Title...).
function Popover.NewFonts(prefix)
	return {
		title = Font(prefix .. "Title", 14),
		small = Font(prefix .. "Small", 11),
		body = Font(prefix .. "Body", 12),
	}
end

--- Puts TimmyUI's font (it may have changed) into the popover fonts again.
function Popover.ApplyFonts(fonts)
	if fonts then
		ns.Fonts.Set(fonts.title, 14, "")
		ns.Fonts.Set(fonts.small, 11, "")
		ns.Fonts.Set(fonts.body, 12, "")
	end
end

function Popover.Text(parent, font, justify)
	local text = parent:CreateFontString(nil, "OVERLAY")
	text:SetFontObject(font)
	text:SetWordWrap(false)
	text:SetJustifyH(justify or "LEFT")
	return text
end

--- A thin white X on `button` (two thin bars where the game lacks it), dim until
--- pointed at.
function Popover.CloseGlyph(button)
	local strokes = {}
	if Popover.HasAtlas(CLOSE_ATLAS) then
		local x = button:CreateTexture(nil, "ARTWORK")
		x:SetAtlas(CLOSE_ATLAS)
		x:SetSize(14, 14)
		x:SetPoint("CENTER")
		strokes[1] = x
	else
		for index, degrees in ipairs({ 45, -45 }) do
			local bar = button:CreateTexture(nil, "ARTWORK")
			bar:SetSize(11, 1.5)
			bar:SetPoint("CENTER")
			bar:SetColorTexture(1, 1, 1, 1)
			bar:SetRotation(math.rad(degrees))
			strokes[index] = bar
		end
	end
	local function Alpha(alpha)
		for _, stroke in ipairs(strokes) do
			stroke:SetAlpha(alpha)
		end
	end
	Alpha(Popover.GLYPH_ALPHA)
	button:SetScript("OnEnter", function()
		Alpha(Popover.GLYPH_HOVER_ALPHA)
	end)
	button:SetScript("OnLeave", function()
		Alpha(Popover.GLYPH_ALPHA)
	end)
	button.strokes = strokes
end

--- A small flat button in `parent`, its text in `font`: dim, brighter under the mouse. button:SetActive(on)
--- marks it picked, in the accent colour; button:SetUsable(on) greys it out and back; button.tooltip, a line
--- shown under it.
function Popover.Button(parent, text, width, height, font)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(width, height)
	Popover.Fill(button, { 1, 1, 1, 0.06 })
	button.edges = Popover.Border(button, { 1, 1, 1, 0.15 })
	button.text = Popover.Text(button, font, "CENTER")
	button.text:SetPoint("LEFT", button, "LEFT", 4, 0)
	button.text:SetPoint("RIGHT", button, "RIGHT", -4, 0)
	button.text:SetText(text)
	local function Paint(hover)
		local usable = button:IsEnabled()
		hover = hover and usable
		local r, g, b, a = 1, 1, 1, hover and 0.35 or usable and 0.15 or 0.06
		if button.active then
			r, g, b = Popover.Accent()
			a = 0.9
		end
		for _, edge in ipairs(button.edges) do
			edge:SetColorTexture(r, g, b, a)
		end
		local alpha = not usable and Popover.MUTED or (hover or button.active) and 1 or Popover.DIM
		button.text:SetTextColor(r, g, b, alpha)
	end
	button:SetScript("OnEnter", function()
		Paint(true)
		if button.tooltip then
			GameTooltip:SetOwner(button, "ANCHOR_BOTTOM")
			GameTooltip:SetText(button.tooltip, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end
	end)
	button:SetScript("OnLeave", function()
		Paint(false)
		if button.tooltip then
			GameTooltip_Hide()
		end
	end)
	function button.SetActive(self, on)
		self.active = on or nil
		Paint(self:IsMouseOver())
	end
	function button.SetUsable(self, on)
		self:SetEnabled(on)
		Paint(self:IsMouseOver())
	end
	Paint(false)
	return button
end

--- A green tick, a texture of `parent` (for the caller to place).
function Popover.Tick(parent)
	local tick = parent:CreateTexture(nil, "OVERLAY")
	if Popover.HasAtlas(TICK_ATLAS) then
		tick:SetAtlas(TICK_ATLAS)
		tick:SetSize(13, 11)
	else
		tick:SetTexture(TICK_TEXTURE)
		tick:SetSize(18, 18)
	end
	return tick
end

--- A small check box in `parent`: dark with a hairline edge, its green tick in box.tick.
function Popover.CheckBox(parent, size)
	local box = CreateFrame("Frame", nil, parent)
	box:SetSize(size, size)
	Popover.Fill(box, { 0, 0, 0, 0.45 })
	Popover.Border(box, { 1, 1, 1, 0.3 })
	box.tick = Popover.Tick(box)
	box.tick:SetPoint("CENTER", box, "CENTER", 0, 0)
	return box
end

--- Opens `frame` next to `owner`, towards the side of the screen with the most room (judged
--- by `reference`, the frame the owner sits on): down when it is in the top half, up in the
--- bottom one; right in the left half, left in the right one. `absolute`: placed on the
--- screen at that spot rather than anchored to the owner (a secure popover anchored to the
--- owner would lock the owner in combat).
function Popover.Place(frame, owner, reference, gap, absolute)
	local x, y = reference:GetCenter()
	local width, height = UIParent:GetWidth(), UIParent:GetHeight()
	local scale = reference:GetEffectiveScale() / UIParent:GetEffectiveScale()
	x, y = (x or width / 2) * scale, (y or height / 2) * scale
	local up = y < height / 2
	local side = x < width / 2 and "LEFT" or "RIGHT"
	frame:ClearAllPoints()
	if not absolute then
		if up then
			frame:SetPoint("BOTTOM" .. side, owner, "TOP" .. side, 0, gap)
		else
			frame:SetPoint("TOP" .. side, owner, "BOTTOM" .. side, 0, -gap)
		end
		return
	end
	local halfWidth = (reference:GetWidth() or 0) * scale / 2
	local halfHeight = (reference:GetHeight() or 0) * scale / 2
	local edgeX = side == "LEFT" and x - halfWidth or x + halfWidth
	local edgeY = up and y + halfHeight + gap or y - halfHeight - gap
	frame:SetPoint((up and "BOTTOM" or "TOP") .. side, UIParent, "BOTTOMLEFT", edgeX, edgeY)
end

------------------------------------------------------------------------------
-- A popover

local Methods = {}

-- The scroll bar's thumb, for where the list is.
function Methods:UpdateThumb()
	local shown = self.range > 0
	self.thumb:SetShown(shown)
	self.track:SetShown(shown)
	if not shown then
		return
	end
	local view, list = self.viewHeight, self.listHeight
	local height = math.max(MIN_THUMB, math.floor(view * view / list + 0.5))
	self.thumb:SetHeight(height)
	self.thumb:ClearAllPoints()
	self.thumb:SetPoint(
		"TOPLEFT",
		self.track,
		"TOPLEFT",
		0,
		-math.floor((view - height) * self.offset / self.range + 0.5)
	)
end

--- Scrolls the list to `value` (kept within it).
function Methods:ScrollTo(value)
	self.offset = math.max(0, math.min(self.range, value))
	self.scroll:SetVerticalScroll(self.offset)
	self:UpdateThumb()
end

--- The list `width` wide and `listHeight` high, in a view `viewHeight` high; the scroll stays where it
--- was (within the new list).
function Methods:Fit(width, listHeight, viewHeight)
	self.listHeight, self.viewHeight = listHeight, viewHeight
	self.list:SetSize(width, listHeight)
	self.scroll:SetSize(width, viewHeight)
	self.range = math.max(0, listHeight - viewHeight)
	self:ScrollTo(self.offset)
end

--- Sizes the popover for a list `width` wide and `listHeight` high, scrolling past `maxView`.
function Methods:Size(width, listHeight, maxView)
	local view = math.min(maxView, listHeight)
	self.frame:SetSize(width + 2 * Popover.PAD + Popover.BAR + 6, Popover.HEADER + 8 + view + Popover.PAD)
	self.title:SetTextColor(Popover.Accent())
	self:Fit(width, listHeight, view)
end

--- Section `index`'s title, upper case in the accent colour, at `y` in the list. Returns the y
--- under it.
function Methods:Section(index, text, y)
	local section = self.sections[index]
	if not section then
		section = Popover.Text(self.list, self.fonts.small)
		self.sections[index] = section
	end
	section:SetTextColor(Popover.Accent())
	section:SetText(text:upper())
	section:ClearAllPoints()
	section:SetPoint("TOPLEFT", self.list, "TOPLEFT", 0, -y)
	section:Show()
	return y + Popover.SECTION
end

--- Hides the section titles from `index` on.
function Methods:HideSections(index)
	for i = index, #self.sections do
		self.sections[i]:Hide()
	end
end

--- Makes the popover a window: dragged by its header or any empty part (not saved over a /reload), and
--- held by its top left corner from then on, so it grows and shrinks downwards. A secure one isn't
--- dragged in combat.
function Methods:Window()
	local frame, secure = self.frame, self.secure
	frame:SetMovable(true)
	frame:SetDontSavePosition(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function()
		if not (secure and InCombatLockdown()) then
			frame:StartMoving()
		end
	end)
	frame:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		local left, top = frame:GetLeft(), frame:GetTop()
		if left and top then
			frame:ClearAllPoints()
			frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
		end
	end)
end

--- A list on `frame` that scrolls with the mouse wheel, `step()` pixels a notch, with a thin scroll bar
--- right of it: { scroll (for the caller to place), list, track, thumb, sections, fonts, offset, range,
--- viewHeight } with the methods Fit, ScrollTo, Section and HideSections.
function Popover.Scroll(frame, fonts, step)
	local p = { sections = {}, fonts = fonts, offset = 0, range = 0, viewHeight = 0, listHeight = 0 }
	setmetatable(p, { __index = Methods })
	p.scroll = CreateFrame("ScrollFrame", nil, frame)
	p.scroll:EnableMouseWheel(true)
	p.scroll:SetScript("OnMouseWheel", function(_, delta)
		p:ScrollTo(p.offset - delta * step())
	end)
	p.list = CreateFrame("Frame", nil, p.scroll)
	p.scroll:SetScrollChild(p.list)
	p.track = frame:CreateTexture(nil, "ARTWORK")
	p.track:SetWidth(Popover.BAR)
	p.track:SetPoint("TOPLEFT", p.scroll, "TOPRIGHT", 6, 0)
	p.track:SetPoint("BOTTOMLEFT", p.scroll, "BOTTOMRIGHT", 6, 0)
	p.track:SetColorTexture(unpack(COLORS.track))
	p.thumb = frame:CreateTexture(nil, "OVERLAY")
	p.thumb:SetWidth(Popover.BAR)
	p.thumb:SetColorTexture(unpack(COLORS.thumb))
	return p
end

--- A new popover (hidden, on UIParent): spec = { name (its global name, which Escape closes),
--- title, fonts (Popover.NewFonts), wheelStep = function() -> pixels a mouse wheel notch
--- scrolls, secure = a SecureHandlerStateTemplate frame for secure buttons inside (it hides
--- itself as combat starts) }. Returns { frame, header, title, subtitle, close, scroll, list,
--- track, thumb, sections, offset, range, ... } with the methods above.
function Popover.New(spec)
	local frame
	if spec.secure then
		frame = CreateFrame("Frame", spec.name, UIParent, "SecureHandlerStateTemplate")
		-- The game hides it as a fight starts (addon code can't touch it then).
		frame:SetAttribute("_onstate-combat", [[ if newstate == "1" then self:Hide() end ]])
		RegisterStateDriver(frame, "combat", "[combat] 1; 0")
	else
		frame = CreateFrame("Frame", spec.name, UIParent)
	end
	frame:SetFrameStrata("DIALOG")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:Hide()
	Popover.Fill(frame, COLORS.panel)
	frame.edges = Popover.Border(frame, COLORS.border)

	local header = CreateFrame("Frame", nil, frame)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")
	header:SetHeight(Popover.HEADER)
	header.fill = Popover.Fill(header, COLORS.header)
	local p = Popover.Scroll(frame, spec.fonts, spec.wheelStep)
	p.frame, p.header, p.secure = frame, header, spec.secure
	p.scroll:SetPoint("TOPLEFT", Popover.PAD, -(Popover.HEADER + 8))
	p.title = Popover.Text(header, spec.fonts.title)
	p.title:SetPoint("LEFT", 12, 0)
	p.title:SetText(spec.title)
	p.subtitle = Popover.Text(header, spec.fonts.small)
	p.subtitle:SetPoint("LEFT", p.title, "RIGHT", 10, 0)
	p.subtitle:SetTextColor(1, 1, 1, Popover.DIM)
	p.close = CreateFrame("Button", nil, header)
	p.close:SetSize(20, 20)
	p.close:SetPoint("RIGHT", -6, 0)
	Popover.CloseGlyph(p.close)
	p.close:SetScript("OnClick", function()
		frame:Hide()
	end)
	-- Escape closes it, as it does the game's own windows.
	if spec.name and type(UISpecialFrames) == "table" then
		table.insert(UISpecialFrames, spec.name)
	end
	return p
end
