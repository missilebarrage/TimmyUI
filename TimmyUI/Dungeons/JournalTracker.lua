-- Dungeons > Dungeon Journal tracker: gives the DungeonJournal addon's Dungeon Tracker (its
-- small window with the run's time, XP or reputation, loot and bosses) EllesmereUI's modern
-- look: see-through, flat, TimmyUI's font, an accent line on top, plain glyphs for its buttons.
-- Off until switched on (/timmy > Dungeons); does nothing without DungeonJournal.
--
-- The tracker stays DungeonJournal's: what it shows, where, its size and its clicks are its
-- own. TimmyUI hides its gold-edged backdrop and button art, sets the font and colors of its
-- texts and adds a few thin pieces of its own, after each of its redraws (UpdateRunTracker,
-- every second while the tracker is up; a boss's loot row as it opens; the right-click menu as
-- it opens). Each change notes what it replaced, so switching the style off puts everything
-- back as DungeonJournal made it. DungeonJournal's click areas for targeting bosses and rares
-- (secure buttons laid over the portraits) are never touched.
--
-- The look is EllesmereUI's (its quest tracker, tooltips and panels): the accent color for the
-- dungeon's name, Rares and the line on top (EllesmereUI's own accent while it is loaded, which
-- is followed live), 1-pixel lines snapped to screen pixels, no frame round the tracker.
local _, ns = ...

local JournalTracker = {}
ns.JournalTracker = JournalTracker

local ADDON = "ForeverDungeonJournal"
local TRACKER = "ForeverDungeonJournalRunTracker"
local MENU = "ForeverDungeonJournalTrackerMenu"

local BACKGROUND = { 0.035, 0.035, 0.035 } -- as EllesmereUI's quest tracker; how opaque is a setting
local POPUP = { 0.067, 0.067, 0.067, 0.92 } -- the rows under the tracker and the menu: its tooltips'
local POPUP_EDGE = { 1, 1, 1, 0.15 }
local DIVIDER = { 1, 1, 1, 0.15 } -- the line between the columns and the bosses
local LABEL = { 0.7, 0.7, 0.7 } -- the columns' names (Time, Mobs XP, Loot value)
local ICON_EDGE = { 0, 0, 0, 1 } -- round the book icon
local GLYPH_ALPHA, GLYPH_HOVER_ALPHA = 0.7, 1 -- the close X and the reset arrows
local GRIP_ALPHA = 0.4
local HOVER = { 1, 1, 1, 0.08 } -- the menu's highlight
local ACCENT = { 0.863, 0.655, 0.498 } -- EllesmereUI Forever's accent (#DCA77F), without EllesmereUI
local CLOSE_ATLAS = "uitools-icon-close" -- the game's thin close X
local CLOSE_SIZE = 14
local KILLED = "Interface\\RaidFrame\\ReadyCheck-Ready" -- the game's ready-check tick

local hooked = false
local broken = false -- an error stopped the styling (reported once)
local generation = 1 -- goes up with every change of look: everything is styled again
local done = setmetatable({}, { __mode = "k" }) -- [object] = the generation it was styled in
local undo = {} -- [object] = { [what] = function putting DungeonJournal's own back }
local pieces = {} -- [frame] = TimmyUI's own textures on it
local texts = setmetatable({}, { __mode = "k" }) -- [font string] = what DungeonJournal gave it (Own)

local function On()
	return ns.db.djTracker == true
end

-- Whether the tracker wears TimmyUI's look now (switched on, and not stopped by an error).
local function Styled()
	return On() and not broken
end

-- True once per generation for `object`: whether it still needs styling.
local function Fresh(object)
	if done[object] == generation then
		return false
	end
	done[object] = generation
	return true
end

-- Notes how to put `object`'s `what` back. Only the first note counts: DungeonJournal's own.
local function Remember(object, what, restore)
	local list = undo[object]
	if not list then
		list = {}
		undo[object] = list
	end
	if not list[what] then
		list[what] = restore
	end
end

-- One screen pixel in `frame`'s units: the UI is 768 units high at scale 1 (the scale follows
-- the UI scale and DungeonJournal's size grip).
local function Pixel(frame)
	local scale = frame:GetEffectiveScale()
	local _, height = GetPhysicalScreenSize()
	if type(scale) == "number" and scale > 0 and type(height) == "number" and height > 0 then
		return 768 / height / scale
	end
	return 1
end

local function HasAtlas(name)
	return C_Texture ~= nil and C_Texture.GetAtlasInfo ~= nil and C_Texture.GetAtlasInfo(name) ~= nil
end

-- EllesmereUI's accent color while it is loaded, else its Forever default.
local function Accent()
	local E = EllesmereUI
	if type(E) == "table" and type(E.GetAccentColor) == "function" then
		local ok, r, g, b = pcall(E.GetAccentColor)
		if ok and type(r) == "number" and type(g) == "number" and type(b) == "number" then
			return { r, g, b }
		end
	end
	return ACCENT
end

-- EllesmereUI's outline flags while it is loaded (its "shadow" style: none), else `own`.
local function Flags(own)
	local E = EllesmereUI
	if type(E) == "table" and type(E.GetFontOutlineFlag) == "function" then
		local ok, flags = pcall(E.GetFontOutlineFlag)
		if ok and type(flags) == "string" then
			return flags
		end
	end
	return own
end

------------------------------------------------------------------------------
-- TimmyUI's own pieces

local function Pieces(frame)
	local p = pieces[frame]
	if not p then
		p = { lines = {} }
		pieces[frame] = p
	end
	return p
end

-- A texture for a 1-pixel line: drawn where it is put, not moved to the pixel grid (which
-- could make it vanish or double).
local function NewLine(owner, layer, sublevel)
	local line = owner:CreateTexture(nil, layer, nil, sublevel)
	if line.SetSnapToPixelGrid then
		line:SetSnapToPixelGrid(false)
		line:SetTexelSnappingBias(0)
	end
	return line
end

-- A 1-pixel border round `region`, drawn on `owner`: inside its edges, or just outside them.
-- Laid out by Snap.
local function Border(owner, region, key, outside, layer)
	local p = Pieces(owner)
	local border = p[key]
	if not border then
		border = { region = region, outside = outside, edges = {} }
		for i = 1, 4 do
			border.edges[i] = NewLine(owner, layer or "BORDER", 7)
		end
		p[key] = border
		p.borders = p.borders or {}
		p.borders[#p.borders + 1] = border
	end
	return border
end

local function ColorBorder(border, color)
	for _, edge in ipairs(border.edges) do
		edge:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
		edge:Show()
	end
end

local function PlaceBorder(border, px)
	local r = border.region
	local top, bottom, left, right = border.edges[1], border.edges[2], border.edges[3], border.edges[4]
	top:ClearAllPoints()
	bottom:ClearAllPoints()
	left:ClearAllPoints()
	right:ClearAllPoints()
	if border.outside then
		top:SetPoint("BOTTOMLEFT", r, "TOPLEFT", -px, 0)
		top:SetPoint("BOTTOMRIGHT", r, "TOPRIGHT", px, 0)
		bottom:SetPoint("TOPLEFT", r, "BOTTOMLEFT", -px, 0)
		bottom:SetPoint("TOPRIGHT", r, "BOTTOMRIGHT", px, 0)
		left:SetPoint("TOPRIGHT", r, "TOPLEFT", 0, 0)
		left:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT", 0, 0)
		right:SetPoint("TOPLEFT", r, "TOPRIGHT", 0, 0)
		right:SetPoint("BOTTOMLEFT", r, "BOTTOMRIGHT", 0, 0)
	else
		top:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
		top:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, 0)
		bottom:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
		bottom:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0)
		left:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -px)
		left:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, px)
		right:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, -px)
		right:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, px)
	end
	top:SetHeight(px)
	bottom:SetHeight(px)
	left:SetWidth(px)
	right:SetWidth(px)
end

-- Sizes `frame`'s lines to one screen pixel again when that changed (a new scale).
local function Snap(frame)
	local p = pieces[frame]
	if not p then
		return
	end
	local px = Pixel(frame)
	if p.px == px then
		return
	end
	p.px = px
	for _, border in ipairs(p.borders or {}) do
		PlaceBorder(border, px)
	end
	for _, line in pairs(p.lines) do
		line:SetHeight(px)
	end
end

-- A flat background on `frame`, under everything else on it.
local function Background(frame, color, alpha)
	local p = Pieces(frame)
	if not p.bg then
		p.bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
		p.bg:SetAllPoints(frame)
	end
	p.bg:SetColorTexture(color[1], color[2], color[3], alpha)
	p.bg:Show()
end

------------------------------------------------------------------------------
-- DungeonJournal's pieces

-- Hides DungeonJournal's backdrop on `frame` (its middle and its gold edge).
local function HideBackdrop(frame)
	if type(frame.GetBackdropColor) ~= "function" then
		return
	end
	local r, g, b, a = frame:GetBackdropColor()
	if type(r) ~= "number" then
		return -- no backdrop
	end
	local er, eg, eb, ea = frame:GetBackdropBorderColor()
	Remember(frame, "backdrop", function()
		frame:SetBackdropColor(r, g, b, a)
		if type(er) == "number" then
			frame:SetBackdropBorderColor(er, eg, eb, ea)
		end
	end)
	frame:SetBackdropColor(r, g, b, 0)
	if type(er) == "number" then
		frame:SetBackdropBorderColor(er, eg, eb, 0)
	end
end

-- Sets a texture's alpha (0 hides it), noting its own.
local function Fade(texture, alpha)
	if not texture then
		return
	end
	local own = texture:GetAlpha()
	Remember(texture, "alpha", function()
		texture:SetAlpha(own)
	end)
	texture:SetAlpha(alpha)
end

-- Hides a button's own art: its normal, pushed, disabled and highlight textures.
local function HideButtonArt(button)
	Fade(button:GetNormalTexture(), 0)
	Fade(button:GetPushedTexture(), 0)
	Fade(button:GetDisabledTexture(), 0)
	Fade(button:GetHighlightTexture(), 0)
end

-- Grays a texture and gives it `color`, noting its own.
local function Tint(texture, color)
	if not texture then
		return
	end
	local r, g, b, a = texture:GetVertexColor()
	local gray = texture:IsDesaturated()
	Remember(texture, "tint", function()
		texture:SetVertexColor(r, g, b, a)
		texture:SetDesaturated(gray)
	end)
	texture:SetDesaturated(true)
	texture:SetVertexColor(color[1], color[2], color[3])
end

-- What DungeonJournal gave a text, noted the first time: its font (object, or file, size and
-- flags) and, once TimmyUI recolors it, its color.
local function Own(text)
	local own = texts[text]
	if own then
		return own
	end
	local path, size, flags = text:GetFont()
	if type(size) ~= "number" or size <= 0 then
		return nil -- no font to go by: left as it is
	end
	own = { object = text:GetFontObject(), path = path, size = size, flags = flags or "" }
	texts[text] = own
	return own
end

-- Switching off puts a text's font back, then its color if TimmyUI changed it (in that order:
-- a font object can bring its own color). The font is set again by file too: once a text's font
-- was set by file, its font object may no longer change it.
local function RememberText(text, own)
	Remember(text, "text", function()
		if own.object then
			text:SetFontObject(own.object)
		end
		if type(own.path) == "string" then
			text:SetFont(own.path, own.size, own.flags)
		end
		if own.color then
			text:SetTextColor(own.color[1], own.color[2], own.color[3], own.color[4])
		end
	end)
end

-- Gives a text `color`, noting DungeonJournal's.
local function Recolor(text, color)
	if not text then
		return
	end
	local own = Own(text)
	if not own then
		return
	end
	if not own.color then
		own.color = { text:GetTextColor() }
	end
	RememberText(text, own)
	text:SetTextColor(color[1], color[2], color[3])
end

-- TimmyUI's font on one of DungeonJournal's texts, at the size it had; `color` replaces its
-- color. Its own font object stays, and keeps drawing the shadow (a shadow set on a text itself
-- doesn't show on this client).
local function Font(text, color)
	if not text then
		return
	end
	local own = Own(text)
	if not own then
		return
	end
	RememberText(text, own)
	ns.Fonts.Set(text, own.size, Flags(own.flags))
	if color then
		Recolor(text, color)
	end
end

------------------------------------------------------------------------------
-- The tracker's parts

-- A small glyph button: dim, bright under the mouse.
local function Glow(button, texture)
	local p = Pieces(button)
	if not p.glowHooked then
		p.glowHooked = true
		button:HookScript("OnEnter", function()
			if Styled() and p.glyph then
				p.glyph:SetAlpha(GLYPH_HOVER_ALPHA)
			end
		end)
		button:HookScript("OnLeave", function()
			if Styled() and p.glyph then
				p.glyph:SetAlpha(GLYPH_ALPHA)
			end
		end)
	end
	p.glyph = texture
	texture:SetAlpha(button:IsMouseOver() and GLYPH_HOVER_ALPHA or GLYPH_ALPHA)
end

-- The close button: a thin white X in place of the game's red one (the red one
-- stays where the game lacks the X).
local function CloseButton(button)
	if not HasAtlas(CLOSE_ATLAS) then
		return
	end
	HideButtonArt(button)
	local p = Pieces(button)
	if not p.x then
		p.x = button:CreateTexture(nil, "OVERLAY")
		p.x:SetAtlas(CLOSE_ATLAS)
		p.x:SetSize(CLOSE_SIZE, CLOSE_SIZE)
		p.x:SetPoint("CENTER", button, "CENTER", 0, 0)
	end
	p.x:Show()
	Glow(button, p.x)
end

-- The reset button: just its circling arrows, white and dim, bright under the mouse.
local function ResetButton(button)
	HideButtonArt(button)
	local icon = button.Icon
	if icon then
		Tint(icon, { 1, 1, 1 })
		Fade(icon, GLYPH_ALPHA)
		Glow(button, icon)
	end
end

-- The size grip in the corner: gray and faint.
local function Grip(button)
	Tint(button:GetNormalTexture(), { 1, 1, 1 })
	Fade(button:GetNormalTexture(), GRIP_ALPHA)
	Tint(button:GetPushedTexture(), { 1, 1, 1 })
end

-- The accent line along the top, as on EllesmereUI's quest tracker.
local function TopLine(t, accent)
	local p = Pieces(t)
	local line = p.lines.top
	if not line then
		line = NewLine(t, "BORDER", 7)
		line:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0)
		line:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, 0)
		p.lines.top = line
	end
	line:SetColorTexture(accent[1], accent[2], accent[3], 1)
	line:Show()
end

-- The line under the columns: DungeonJournal's gold one hidden, a faint 1-pixel one along it
-- (DungeonJournal moves its line as columns come and go; this one follows).
local function Divider(t)
	if not t.line then
		return
	end
	Fade(t.line, 0)
	local p = Pieces(t)
	local line = p.lines.divider
	if not line then
		line = NewLine(t, "ARTWORK", 0)
		line:SetPoint("LEFT", t.line, "LEFT", 0, 0)
		line:SetPoint("RIGHT", t.line, "RIGHT", 0, 0)
		p.lines.divider = line
	end
	line:SetColorTexture(DIVIDER[1], DIVIDER[2], DIVIDER[3], DIVIDER[4])
	line:Show()
end

-- The texts and the line that take the accent color.
local function Accented(t, accent)
	Recolor(t.title, accent)
	Recolor(t.raresLabel, accent)
	TopLine(t, accent)
end

-- A boss's portrait: a killed boss gets a small green tick in its corner instead of the red X
-- over it.
local function Portrait(f)
	if not f or not Fresh(f) then
		return
	end
	local x = f.x
	if not x then
		return
	end
	local texture = x:GetTexture()
	local width, height = x:GetSize()
	local points = {}
	for i = 1, x:GetNumPoints() do
		points[i] = { x:GetPoint(i) }
	end
	Remember(x, "tick", function()
		x:SetTexture(texture)
		x:SetSize(width, height)
		x:ClearAllPoints()
		for _, point in ipairs(points) do
			x:SetPoint(unpack(point))
		end
	end)
	x:SetTexture(KILLED)
	local size = math.floor((f:GetWidth() or 38) * 0.4 + 0.5)
	x:SetSize(size, size)
	x:ClearAllPoints()
	x:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 1, -1)
end

-- A row under the tracker (a group's bosses, a boss's loot), or the right-click menu.
local function Popup(frame)
	HideBackdrop(frame)
	Background(frame, POPUP, POPUP[4])
	ColorBorder(Border(frame, frame, "edge", false), POPUP_EDGE)
end

local function Menu(menu)
	if Fresh(menu) then
		Popup(menu)
		local item = menu.item
		if item then
			Font(item.text)
			Fade(item:GetHighlightTexture(), 0)
			local p = Pieces(item)
			if not p.highlight then
				p.highlight = item:CreateTexture(nil, "HIGHLIGHT")
				p.highlight:SetAllPoints(item)
			end
			p.highlight:SetColorTexture(HOVER[1], HOVER[2], HOVER[3], HOVER[4])
			p.highlight:Show()
		end
	end
	Snap(menu)
end

-- A row under the tracker: styled once, its lines kept one pixel wide.
local function Row(row)
	if not row then
		return
	end
	if Fresh(row) then
		Popup(row)
	end
	Snap(row)
	for _, f in ipairs(row.portraits or {}) do
		Portrait(f)
	end
end

local function Tracker(t)
	if Fresh(t) then
		local accent = Accent()
		HideBackdrop(t)
		Background(t, BACKGROUND, (ns.db.djTrackerBg or 0) / 100)
		if t.logo then
			ColorBorder(Border(t, t.logo, "logo", true, "ARTWORK"), ICON_EDGE)
		end
		Font(t.title)
		for _, key in ipairs({ "timeLabel", "xpLabel", "goldLabel" }) do
			Font(t[key], LABEL)
		end
		for _, key in ipairs({ "time", "xp", "gold", "sizeText", "raresLabel" }) do
			Font(t[key])
		end
		Accented(t, accent)
		Divider(t)
		if t.close then
			CloseButton(t.close)
		end
		if t.reset then
			ResetButton(t.reset)
		end
		if t.grip then
			Grip(t.grip)
		end
		local p = Pieces(t)
		if not p.menuHooked then
			p.menuHooked = true
			-- A right-click opens DungeonJournal's menu: styled as it opens.
			local function StyleMenu()
				local menu = _G[MENU]
				if menu and Styled() then
					Menu(menu)
				end
			end
			t:HookScript("OnMouseUp", StyleMenu)
			if t.handle then
				t.handle:HookScript("OnMouseUp", StyleMenu)
			end
		end
	end
	Snap(t)
	for _, f in ipairs(t.portraits or {}) do
		Portrait(f)
	end
	Row(t.groupRow)
	Row(t.lootRow)
	local menu = _G[MENU]
	if menu then
		Menu(menu)
	end
end

------------------------------------------------------------------------------

-- Puts back everything TimmyUI changed and hides its own pieces.
local function Restore()
	for _, list in pairs(undo) do
		for _, restore in pairs(list) do
			pcall(restore)
		end
	end
	wipe(undo)
	for _, own in pairs(texts) do
		own.color = nil -- noted afresh next time
	end
	for _, p in pairs(pieces) do
		p.glyph = nil -- the buttons' hover leaves DungeonJournal's art alone
		for _, key in ipairs({ "bg", "x", "highlight" }) do
			if p[key] then
				p[key]:Hide()
			end
		end
		for _, line in pairs(p.lines) do
			line:Hide()
		end
		for _, border in ipairs(p.borders or {}) do
			for _, edge in ipairs(border.edges) do
				edge:Hide()
			end
		end
	end
	generation = generation + 1
end

-- Styles the tracker as it is now, after each of DungeonJournal's redraws: every second while
-- it is up, and on every kill, loot, XP or money change (several times a second in a fight), so
-- whatever is styled already costs next to nothing. A hidden tracker waits until it shows.
local function Update()
	if broken or not On() then
		return
	end
	local t = _G[TRACKER]
	if type(t) ~= "table" or type(t.IsShown) ~= "function" or not t:IsShown() then
		return
	end
	local ok, err = pcall(Tracker, t)
	if not ok then
		-- Never an error every second in DungeonJournal's redraw: its own look comes back.
		broken = true
		Restore()
		geterrorhandler()(err)
	end
end

-- EllesmereUI's accent changed (it calls this on every step while its color picker is
-- dragged, without guarding against errors): the accent parts follow.
local function OnAccent()
	local t = _G[TRACKER]
	if not (Styled() and t and pieces[t] and done[t] == generation) then
		return
	end
	pcall(Accented, t, Accent())
end

-- Hooks DungeonJournal's redraws once it is loaded. True when hooked.
local function Hook()
	if hooked then
		return true
	end
	local FDJ = _G.ForeverDungeonJournal_NS
	if type(FDJ) ~= "table" or type(FDJ.UpdateRunTracker) ~= "function" then
		return false
	end
	hooked = true
	hooksecurefunc(FDJ, "UpdateRunTracker", Update)
	if type(FDJ.TrackerLootToggle) == "function" then
		hooksecurefunc(FDJ, "TrackerLootToggle", Update)
	end
	local E = EllesmereUI
	if type(E) == "table" and type(E.RegAccent) == "function" then
		pcall(E.RegAccent, { type = "callback", fn = OnAccent })
	end
	Update()
	return true
end

-- Whether DungeonJournal is loaded, so its tracker can be styled.
function JournalTracker.Available()
	return hooked
end

-- For tests: TimmyUI's own textures on `frame`.
function JournalTracker.Pieces(frame)
	return pieces[frame]
end

function JournalTracker.Init()
	if not Hook() then
		ns.RegisterEvent("ADDON_LOADED", function(name)
			if name == ADDON then
				Hook()
			end
		end)
	end
	ns.On("SETTING_CHANGED", function(key)
		if key == "djTracker" then
			if On() then
				broken = false
				generation = generation + 1
				Update()
			else
				Restore()
				-- DungeonJournal lays its texts out again in its own font (the title's width, the
				-- time's color) rather than in a second.
				local FDJ = _G.ForeverDungeonJournal_NS
				if type(FDJ) == "table" and type(FDJ.UpdateRunTracker) == "function" then
					pcall(FDJ.UpdateRunTracker)
				end
			end
		elseif key == "djTrackerBg" or key == "font" then
			generation = generation + 1
			Update()
		end
	end)
end
