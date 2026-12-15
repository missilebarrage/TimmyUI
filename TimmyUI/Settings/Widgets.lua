-- The settings window's controls, used by the window (Window.lua), the editors on its tabs and
-- the setup wizard: toggles, checkboxes, sliders with a value box, dropdowns and their menu,
-- buttons, text boxes, icon buttons (close, up, down), section titles, a scroll area with a
-- thin bar, and the help tooltip. EllesmereUI's look (Theme.lua), from plain frames and
-- textures: no Blizzard templates.
--
-- A setting control takes get() and set(value): set stores the value (TimmyUI checks it) and the
-- control then shows what was stored. Each has .kind, :Refresh() (reads the value again),
-- :GetValue() and :SetValue(value) (as if picked by hand).
local _, ns = ...
local L = ns.L
local Theme = ns.Theme
local COLORS = Theme.COLORS
local WHITE = Theme.WHITE

local Widgets = {}
ns.Widgets = Widgets

Widgets.WHEEL_STEP = 60 -- pixels a mouse wheel notch scrolls
Widgets.DISABLED_ALPHA = 0.4
local BAR = 4 -- the scroll bar's width
local MIN_THUMB = 30
local MENU_ROW = 26
local MENU_ROWS = 12 -- rows a menu shows before it scrolls
local TIP_WIDTH = 280
local VALUE_WIDTH = 64 -- a slider's value box

-- Controls dim while they can't be used.
local function Dims(frame)
	frame:HookScript("OnEnable", function(self)
		self:SetAlpha(1)
	end)
	frame:HookScript("OnDisable", function(self)
		self:SetAlpha(Widgets.DISABLED_ALPHA)
	end)
end

local function Value(value)
	if type(value) == "function" then
		return value()
	end
	return value
end

------------------------------------------------------------------------------
-- The help tooltip

local tip

local function Tip()
	if tip then
		return tip
	end
	tip = CreateFrame("Frame", "TimmyUISettingsTip", UIParent)
	tip:SetFrameStrata("TOOLTIP")
	tip:SetClampedToScreen(true)
	tip:Hide()
	Theme.Fill(tip, COLORS.tip)
	Theme.Border(tip, COLORS.tipBorder)
	tip.title = Theme.Text(tip, 13, WHITE.bright)
	tip.title:SetPoint("TOPLEFT", 10, -9)
	tip.body = Theme.Paragraph(tip, 12, 0.72)
	tip.body:SetPoint("TOPLEFT", tip.title, "BOTTOMLEFT", 0, -5)
	return tip
end

--- Shows `title` and `body` (text, or functions returning it) above `owner`.
function Widgets.ShowTip(owner, title, body)
	local t = Tip()
	title, body = Value(title), Value(body)
	t:SetScale(Theme.Scale())
	t.title:SetText(title or "")
	t.body:SetText(body or "")
	local hasBody = type(body) == "string" and body ~= ""
	t.body:SetShown(hasBody)
	t.title:SetWidth(0)
	t.body:SetWidth(0)
	local width = t.title:GetStringWidth()
	if hasBody then
		width = math.max(width, t.body:GetStringWidth())
	end
	width = math.max(80, math.min(TIP_WIDTH, width))
	t.title:SetWidth(width)
	t.body:SetWidth(width)
	local height = t.title:GetStringHeight()
	if hasBody then
		height = height + 5 + t.body:GetStringHeight()
	end
	t:SetSize(width + 20, height + 18)
	t:ClearAllPoints()
	t:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", 0, 6)
	t.owner = owner
	t:Show()
end

function Widgets.HideTip()
	if tip then
		tip:Hide()
		tip.owner = nil
	end
end

--- The help tooltip on `frame` while it is pointed at.
function Widgets.Tooltip(frame, title, body)
	frame:HookScript("OnEnter", function(self)
		Widgets.ShowTip(self, title, body)
	end)
	frame:HookScript("OnLeave", Widgets.HideTip)
end

--- For tests: the tooltip's title and body while it shows, and what it is about.
function Widgets.TipShown()
	if tip and tip:IsShown() then
		return tip.title:GetText(), tip.body:IsShown() and tip.body:GetText() or nil, tip.owner
	end
	return nil
end

------------------------------------------------------------------------------
-- Glyphs

--- A chevron ("up", "down", "left" or "right") of two thin strokes, 10 by 6 (6 by 10 for left and right), in
--- a frame of its own.
function Widgets.Chevron(parent, direction, alpha)
	local holder = CreateFrame("Frame", nil, parent)
	local across = direction == "left" or direction == "right"
	holder:SetSize(across and 6 or 10, across and 10 or 6)
	holder.strokes = {}
	for index, side in ipairs({ -1, 1 }) do
		local stroke = holder:CreateTexture(nil, "ARTWORK")
		stroke:SetSize(6, 1.5)
		stroke:SetColorTexture(1, 1, 1, alpha or 1)
		local degrees
		if across then
			-- "<": "/" over "\"; ">" the other way round.
			stroke:SetPoint("CENTER", 0, side * 1.8)
			degrees = ((side > 0) == (direction == "left")) and 45 or -45
		else
			-- "^": "/" left and "\" right; "v" the other way round.
			stroke:SetPoint("CENTER", side * 1.8, 0)
			degrees = ((side < 0) == (direction == "up")) and 45 or -45
		end
		stroke:SetRotation(math.rad(degrees))
		holder.strokes[index] = stroke
	end
	return holder
end

--- A small button with a glyph: "close" (a thin X), "up" or "down". Dim until
--- pointed at.
function Widgets.IconButton(parent, kind, size)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(size or 20, size or 20)
	button.kind = kind
	if kind == "close" then
		ns.Popover.CloseGlyph(button)
	else
		local chevron = Widgets.Chevron(button, kind, 1)
		chevron:SetPoint("CENTER")
		chevron:SetAlpha(0.6)
		button:SetScript("OnEnter", function()
			chevron:SetAlpha(1)
		end)
		button:SetScript("OnLeave", function()
			chevron:SetAlpha(0.6)
		end)
		button.chevron = chevron
	end
	button:HookScript("OnEnable", function(self)
		self:SetAlpha(1)
	end)
	button:HookScript("OnDisable", function(self)
		self:SetAlpha(0.2)
	end)
	return button
end

------------------------------------------------------------------------------
-- Toggles and checkboxes

--- An on/off switch, 40 by 20: a square knob on a track, the accent when on.
function Widgets.Toggle(parent, get, set)
	local toggle = CreateFrame("Button", nil, parent)
	toggle:SetSize(40, 20)
	toggle.kind = "toggle"
	toggle.track = Theme.Fill(toggle, COLORS.toggleOff)
	toggle.knob = toggle:CreateTexture(nil, "ARTWORK")
	toggle.knob:SetSize(16, 16)
	toggle.knob:SetColorTexture(1, 1, 1, 1)
	function toggle.Refresh(self)
		self.on = get() == true
		self.knob:ClearAllPoints()
		if self.on then
			local r, g, b = Theme.Accent()
			self.track:SetColorTexture(r, g, b, 0.75)
			self.knob:SetPoint("RIGHT", -2, 0)
			self.knob:SetAlpha(1)
		else
			self.track:SetColorTexture(unpack(COLORS.toggleOff))
			self.knob:SetPoint("LEFT", 2, 0)
			self.knob:SetAlpha(0.8)
		end
	end
	function toggle.GetValue()
		return get() == true
	end
	function toggle.SetValue(self, value)
		set(value == true)
		self:Refresh()
	end
	toggle:SetScript("OnClick", function(self)
		self:SetValue(not self.on)
	end)
	Dims(toggle)
	toggle:Refresh()
	return toggle
end

--- A checkbox, 18 by 18: an accent square inside when ticked.
function Widgets.Checkbox(parent, get, set)
	local box = CreateFrame("Button", nil, parent)
	box:SetSize(18, 18)
	box.kind = "check"
	Theme.Fill(box, COLORS.box)
	box.edges = Theme.Border(box, COLORS.edge)
	box.mark = box:CreateTexture(nil, "ARTWORK")
	box.mark:SetPoint("TOPLEFT", 3, -3)
	box.mark:SetPoint("BOTTOMRIGHT", -3, 3)
	function box.Refresh(self)
		self.on = get() == true
		self.mark:SetColorTexture(Theme.Accent())
		self.mark:SetShown(self.on)
	end
	function box.GetValue()
		return get() == true
	end
	function box.GetChecked(self)
		return self.on == true
	end
	function box.SetValue(self, value)
		set(value == true)
		self:Refresh()
	end
	box:SetScript("OnClick", function(self)
		self:SetValue(not self.on)
	end)
	box:SetScript("OnEnter", function(self)
		Theme.Recolor(self.edges, unpack(COLORS.edgeHover))
	end)
	box:SetScript("OnLeave", function(self)
		Theme.Recolor(self.edges, unpack(COLORS.edge))
	end)
	Dims(box)
	box:Refresh()
	return box
end

------------------------------------------------------------------------------
-- Text boxes

--- A one-line text box, `width` by `height` (26): the editor's callbacks are fields on it:
--- box:OnCommit() as typing ends (Enter, a click elsewhere; Escape first sets box.cancelled),
--- box:OnFocus(), box:OnChange(userInput). box.Instructions is the grey text shown while empty.
function Widgets.EditBox(parent, width, height, placeholder)
	local box = CreateFrame("EditBox", nil, parent)
	box:SetSize(width, height or 26)
	box:SetAutoFocus(false)
	box:SetFontObject(Theme.Font(13))
	box:SetTextColor(1, 1, 1, 1)
	box:SetTextInsets(8, 8, 0, 0)
	box.fill = Theme.Fill(box, COLORS.input)
	box.edges = Theme.Border(box, COLORS.edge)
	box.Instructions = Theme.Text(box, 13, WHITE.faint)
	box.Instructions:SetPoint("LEFT", 8, 0)
	box.Instructions:SetPoint("RIGHT", -8, 0)
	box.Instructions:SetText(placeholder or "")
	box:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)
	box:SetScript("OnEscapePressed", function(self)
		self.cancelled = true
		self:ClearFocus()
	end)
	box:SetScript("OnEditFocusGained", function(self)
		Theme.Recolor(self.edges, Theme.Accent())
		if self.OnFocus then
			self:OnFocus()
		end
	end)
	box:SetScript("OnEditFocusLost", function(self)
		Theme.Recolor(self.edges, unpack(COLORS.edge))
		if self.OnCommit then
			self:OnCommit()
		else
			self.cancelled = nil
		end
	end)
	box:SetScript("OnTextChanged", function(self, userInput)
		self.Instructions:SetShown(self:GetText() == "")
		if self.OnChange then
			self:OnChange(userInput)
		end
	end)
	return box
end

------------------------------------------------------------------------------
-- Sliders

--- A slider with an editable value box on its right. spec = { get, set, min, max, step,
--- format = function(value) -> text, width = the track's width }.
function Widgets.Slider(parent, spec)
	local get, set = spec.get, spec.set
	local width = spec.width or 160
	local format = spec.format or tostring
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(width + 10 + VALUE_WIDTH, 26)
	holder.kind = "slider"
	holder.min, holder.max, holder.step = spec.min, spec.max, spec.step

	local slider = CreateFrame("Slider", nil, holder)
	slider:SetOrientation("HORIZONTAL")
	slider:SetSize(width, 14)
	slider:SetPoint("LEFT")
	slider:SetMinMaxValues(spec.min, spec.max)
	slider:SetValueStep(spec.step)
	slider:SetObeyStepOnDrag(true)
	slider:SetHitRectInsets(0, 0, -8, -8)
	local track = slider:CreateTexture(nil, "BACKGROUND")
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetHeight(4)
	track:SetColorTexture(unpack(COLORS.track))
	local fill = slider:CreateTexture(nil, "BORDER")
	fill:SetPoint("LEFT", track, "LEFT")
	fill:SetHeight(4)
	local thumb = slider:CreateTexture(nil, "OVERLAY")
	thumb:SetSize(14, 14)
	slider:SetThumbTexture(thumb)
	holder.slider, holder.fill, holder.thumb = slider, fill, thumb

	local box = Widgets.EditBox(holder, VALUE_WIDTH, 26)
	box:SetPoint("LEFT", slider, "RIGHT", 10, 0)
	box:SetJustifyH("CENTER")
	box:SetMaxLetters(10)
	holder.box = box

	-- The nearest step within the range.
	local function Snap(value)
		local steps = math.floor((value - spec.min) / spec.step + 0.5)
		return math.min(spec.max, math.max(spec.min, spec.min + steps * spec.step))
	end

	function holder.Format(_, value)
		return format(value)
	end
	function holder.Refresh(self)
		local value = get()
		if type(value) ~= "number" then
			return
		end
		local r, g, b = Theme.Accent()
		fill:SetColorTexture(r, g, b, 0.9)
		thumb:SetColorTexture(r, g, b, 1)
		self.updating = true
		slider:SetValue(value)
		self.updating = false
		local share = spec.max > spec.min and (value - spec.min) / (spec.max - spec.min) or 0
		-- To the thumb's middle (the thumb travels inside the track).
		fill:SetWidth(math.max(1, share * (width - 14) + 7))
		if not box:HasFocus() then
			box:SetText(format(value))
		end
	end
	function holder.GetValue()
		return get()
	end
	function holder.SetValue(self, value)
		if type(value) == "number" then
			set(Snap(value))
		end
		self:Refresh()
	end
	slider:SetScript("OnValueChanged", function(_, value)
		if not holder.updating then
			holder:SetValue(value)
		end
	end)
	-- Typing a value: the bare number while editing, the formatted one otherwise.
	function box.OnFocus(self)
		self:SetText(tostring(get()))
		self:HighlightText()
	end
	function box.OnCommit(self)
		if self.cancelled then
			self.cancelled = nil
		else
			local number = tonumber((self:GetText():gsub(",", ".")):match("%-?%d+%.?%d*") or "")
			if number then
				set(Snap(number))
			end
		end
		holder:Refresh()
	end
	holder:Refresh()
	return holder
end

------------------------------------------------------------------------------
-- Menus and dropdowns

local menu, catcher

-- What a menu entry shows: { value, label }, { title = text } or { divider = true }.
local function MenuRow(index)
	local row = menu.rows[index]
	if row then
		return row
	end
	row = CreateFrame("Button", nil, menu.area.child)
	row:SetHeight(MENU_ROW)
	row:SetPoint("TOPLEFT", 0, -(index - 1) * MENU_ROW)
	row:SetPoint("RIGHT", menu.area.child, "RIGHT")
	row.hover = Theme.Fill(row, COLORS.hover)
	row.hover:Hide()
	row.mark = row:CreateTexture(nil, "ARTWORK")
	row.mark:SetPoint("TOPLEFT", 0, -6)
	row.mark:SetPoint("BOTTOMLEFT", 0, 6)
	row.mark:SetWidth(2)
	row.text = Theme.Text(row, 13, WHITE.hover)
	row.text:SetPoint("LEFT", 12, 0)
	row.text:SetPoint("RIGHT", -10, 0)
	row.line = row:CreateTexture(nil, "ARTWORK")
	row.line:SetHeight(1)
	row.line:SetPoint("LEFT", 8, 0)
	row.line:SetPoint("RIGHT", -8, 0)
	row.line:SetColorTexture(1, 1, 1, 0.1)
	row:SetScript("OnEnter", function(self)
		self.hover:SetShown(self.entry ~= nil and self.entry.title == nil and not self.entry.divider)
	end)
	row:SetScript("OnLeave", function(self)
		self.hover:Hide()
	end)
	row:SetScript("OnClick", function(self)
		local entry, pick = self.entry, menu.onPick
		if not entry or entry.title or entry.divider then
			return
		end
		Widgets.CloseMenu()
		if pick then
			pick(entry[1], entry)
		end
	end)
	menu.rows[index] = row
	return row
end

local function Menu()
	if menu then
		return menu
	end
	-- A click anywhere else closes the menu.
	catcher = CreateFrame("Button", nil, UIParent)
	catcher:SetAllPoints(UIParent)
	catcher:SetFrameStrata("FULLSCREEN_DIALOG")
	catcher:RegisterForClicks("AnyUp")
	catcher:SetScript("OnClick", function()
		Widgets.CloseMenu()
	end)
	catcher:Hide()
	menu = CreateFrame("Frame", "TimmyUISettingsMenu", UIParent)
	menu:SetFrameStrata("FULLSCREEN_DIALOG")
	menu:SetFrameLevel(catcher:GetFrameLevel() + 10)
	menu:SetClampedToScreen(true)
	menu:EnableMouse(true)
	menu:Hide()
	Theme.Fill(menu, { 0.102, 0.094, 0.086, 0.98 })
	Theme.Border(menu, COLORS.edgeHover)
	menu.area = Widgets.ScrollArea(menu)
	menu.area:SetPoint("TOPLEFT", 1, -4)
	menu.area:SetPoint("BOTTOMRIGHT", -1, 4)
	menu.area.bar:ClearAllPoints()
	menu.area.bar:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -3, -4)
	menu.area.bar:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -3, 4)
	menu.rows = {}
	menu:SetScript("OnHide", function()
		catcher:Hide()
		menu.owner, menu.onPick, menu.entries = nil, nil, nil
	end)
	-- Escape closes it.
	if type(UISpecialFrames) == "table" then
		table.insert(UISpecialFrames, "TimmyUISettingsMenu")
	end
	return menu
end

--- Opens a menu under `owner`: entries { value, label } (or { title = text }, { divider =
--- true }); `current` shows as picked; onPick(value, entry) on a click.
function Widgets.OpenMenu(owner, entries, current, onPick, width)
	local m = Menu()
	Widgets.HideTip()
	m.owner, m.onPick, m.entries = owner, onPick, entries
	m:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale())
	local r, g, b = Theme.Accent()
	local widest = 0
	for index, entry in ipairs(entries) do
		local row = MenuRow(index)
		row.entry = entry
		row.hover:Hide()
		row.line:SetShown(entry.divider == true)
		row.text:SetShown(not entry.divider)
		row.mark:Hide()
		if entry.title then
			row.text:SetFontObject(Theme.Font(12))
			row.text:SetText(entry.title:upper())
			row.text:SetTextColor(1, 1, 1, WHITE.muted)
		elseif not entry.divider then
			row.text:SetFontObject(Theme.Font(13))
			row.text:SetText(entry[2] or tostring(entry[1]))
			if current ~= nil and entry[1] == current then
				row.text:SetTextColor(r, g, b, 1)
				row.mark:SetColorTexture(r, g, b, 1)
				row.mark:Show()
			else
				row.text:SetTextColor(1, 1, 1, WHITE.hover)
			end
			widest = math.max(widest, row.text:GetStringWidth())
		end
		row:Show()
	end
	for index = #entries + 1, #m.rows do
		m.rows[index].entry = nil
		m.rows[index]:Hide()
	end
	local listHeight = #entries * MENU_ROW
	local menuWidth = math.max(width or owner:GetWidth(), widest + 40)
	m:SetSize(menuWidth, math.min(#entries, MENU_ROWS) * MENU_ROW + 8)
	m.area.child:SetWidth(menuWidth - 2)
	m.area:SetContentHeight(listHeight)
	m.area:ScrollTo(0)
	-- The picked entry in view.
	for index, entry in ipairs(entries) do
		if current ~= nil and entry[1] == current and index > MENU_ROWS then
			m.area:ScrollTo((index - MENU_ROWS / 2) * MENU_ROW)
		end
	end
	m:ClearAllPoints()
	m:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
	catcher:Show()
	m:Show()
	return m
end

function Widgets.CloseMenu()
	if menu and menu:IsShown() then
		menu:Hide()
	end
end

--- The open menu's owner, or nil.
function Widgets.MenuOwner()
	return menu and menu:IsShown() and menu.owner or nil
end

--- For tests: the open menu's entries, and a click on the one with value (or label) `which`.
function Widgets.MenuEntries()
	return menu and menu:IsShown() and menu.entries or nil
end

function Widgets.ClickMenu(which)
	assert(menu and menu:IsShown(), "no menu open")
	for _, row in ipairs(menu.rows) do
		local entry = row.entry
		if row:IsShown() and entry and (entry[1] == which or entry[2] == which) then
			row:Click()
			return
		end
	end
	error("no menu entry " .. tostring(which))
end

--- A dropdown, `width` (200) by 30: the picked entry's name and a chevron; a click opens its
--- menu. spec = { get, set, choices = a list of { value, label } (or a function returning one,
--- read on each opening), width }.
function Widgets.Dropdown(parent, spec)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(spec.width or 200, 30)
	button.kind = "dropdown"
	Theme.Fill(button, COLORS.field)
	button.edges = Theme.Border(button, COLORS.edge)
	button.text = Theme.Text(button, 13, WHITE.label)
	button.text:SetPoint("LEFT", 10, 0)
	button.text:SetPoint("RIGHT", -28, 0)
	button.arrow = Widgets.Chevron(button, "down", 1)
	button.arrow:SetPoint("RIGHT", -12, 0)
	button.arrow:SetAlpha(0.6)
	function button.Choices()
		return Value(spec.choices) or {}
	end
	function button.Refresh(self)
		local value, label = spec.get(), nil
		for _, choice in ipairs(self:Choices()) do
			if choice[1] == value then
				label = choice[2]
			end
		end
		self.text:SetText(label or (value ~= nil and tostring(value) or ""))
	end
	function button.GetValue()
		return spec.get()
	end
	function button.SetValue(self, value)
		spec.set(value)
		self:Refresh()
	end
	button.Pick = button.SetValue
	-- What it shows: the picked entry's name.
	function button.GetText(self)
		return self.text:GetText()
	end
	button:SetScript("OnClick", function(self)
		if Widgets.MenuOwner() == self then
			Widgets.CloseMenu()
			return
		end
		Widgets.OpenMenu(self, self:Choices(), spec.get(), function(value)
			self:SetValue(value)
		end)
	end)
	button:SetScript("OnEnter", function(self)
		Theme.Recolor(self.edges, unpack(COLORS.edgeHover))
		self.arrow:SetAlpha(1)
	end)
	button:SetScript("OnLeave", function(self)
		Theme.Recolor(self.edges, unpack(COLORS.edge))
		self.arrow:SetAlpha(0.6)
	end)
	Dims(button)
	button:Refresh()
	return button
end

------------------------------------------------------------------------------
-- Buttons

local function Paint(button, hover)
	local label = button.label
	if button.primary then
		local r, g, b = Theme.Accent()
		button.fill:SetColorTexture(r, g, b, hover and 1 or 0.85)
		Theme.Recolor(button.edges, r, g, b, 1)
		label:SetTextColor(COLORS.dark[1], COLORS.dark[2], COLORS.dark[3], 1)
	else
		button.fill:SetColorTexture(unpack(COLORS.button))
		Theme.Recolor(button.edges, 1, 1, 1, hover and 0.45 or 0.30)
		label:SetTextColor(1, 1, 1, hover and 0.70 or 0.55)
	end
end

--- A button, `width` (200) by `height` (32), its text centred; `primary`: filled with the
--- accent (the main action). button:Paint() takes a new accent.
function Widgets.Button(parent, text, width, height, primary)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(width or 200, height or 32)
	button.kind = "button"
	button.primary = primary == true
	button.fill = Theme.Fill(button, COLORS.button)
	button.edges = Theme.Border(button, COLORS.edge)
	button.label = Theme.Text(button, 13, 0.55, "CENTER")
	button.label:SetPoint("LEFT", 6, 0)
	button.label:SetPoint("RIGHT", -6, 0)
	button:SetFontString(button.label)
	button.Paint = Paint
	button:SetScript("OnEnter", function(self)
		Paint(self, true)
	end)
	button:SetScript("OnLeave", function(self)
		Paint(self, false)
	end)
	Dims(button)
	Paint(button, false)
	button:SetText(text or "")
	return button
end

--- A quiet text button: `text` in dim white (12), in the accent colour while pointed at; `onClick(self)`.
function Widgets.Link(parent, text, onClick)
	local link = CreateFrame("Button", nil, parent)
	link.kind = "link"
	link.text = Theme.Text(link, 12, WHITE.dim)
	link.text:SetPoint("CENTER")
	link.text:SetText(text)
	link:SetSize(link.text:GetStringWidth() + 6, 18)
	link:SetScript("OnEnter", function(self)
		self.text:SetTextColor(Theme.Accent())
	end)
	link:SetScript("OnLeave", function(self)
		self.text:SetTextColor(1, 1, 1, WHITE.dim)
	end)
	link:SetScript("OnClick", onClick)
	return link
end

------------------------------------------------------------------------------
-- Scroll areas

--- A scroll frame with its child (area.child, which its user sizes and fills) and a thin bar
--- on its right whose thumb can be dragged; the mouse wheel scrolls it. area:SetContentHeight(h)
--- after filling it; area:ScrollTo(y).
function Widgets.ScrollArea(parent)
	local area = CreateFrame("ScrollFrame", nil, parent)
	area.offset, area.range, area.contentHeight = 0, 0, 0
	area.child = CreateFrame("Frame", nil, area)
	area.child:SetSize(1, 1)
	area:SetScrollChild(area.child)
	area:EnableMouseWheel(true)

	-- The bar sits right of the area, outside it (only the child is clipped).
	local bar = CreateFrame("Frame", nil, area)
	bar:SetWidth(BAR)
	bar:SetPoint("TOPLEFT", area, "TOPRIGHT", 8, 0)
	bar:SetPoint("BOTTOMLEFT", area, "BOTTOMRIGHT", 8, 0)
	bar.track = Theme.Fill(bar, { 1, 1, 1, 0.06 })
	local thumb = CreateFrame("Button", nil, bar)
	thumb:SetWidth(BAR)
	thumb.fill = Theme.Fill(thumb, { 1, 1, 1, 0.27 })
	area.bar, area.thumb = bar, thumb

	function area.ScrollTo(self, value)
		self.offset = math.max(0, math.min(self.range, value or 0))
		self:SetVerticalScroll(self.offset)
		local shown = self.range > 0
		bar:SetShown(shown)
		if shown then
			local view = self:GetHeight()
			local height = math.max(MIN_THUMB, math.min(view, view * view / math.max(1, self.contentHeight)))
			thumb:SetHeight(height)
			thumb:ClearAllPoints()
			thumb:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -math.floor((view - height) * self.offset / self.range + 0.5))
		end
	end
	function area.Update(self)
		self.range = math.max(0, self.contentHeight - self:GetHeight())
		self:ScrollTo(self.offset)
	end
	function area.SetContentHeight(self, height)
		self.contentHeight = height
		self.child:SetHeight(math.max(1, height))
		self:Update()
	end
	function area.ScrollToEnd(self)
		self:ScrollTo(self.range)
	end
	area:SetScript("OnMouseWheel", function(self, delta)
		self:ScrollTo(self.offset - delta * Widgets.WHEEL_STEP)
	end)
	area:SetScript("OnSizeChanged", function(self)
		self:Update()
	end)

	-- Dragging the thumb.
	thumb:SetScript("OnEnter", function(self)
		self.fill:SetColorTexture(1, 1, 1, 0.45)
	end)
	thumb:SetScript("OnLeave", function(self)
		if not self.drag then
			self.fill:SetColorTexture(1, 1, 1, 0.27)
		end
	end)
	thumb:SetScript("OnMouseDown", function(self)
		local _, y = GetCursorPosition()
		self.drag = { y = y / self:GetEffectiveScale(), offset = area.offset }
		self:SetScript("OnUpdate", function()
			local _, now = GetCursorPosition()
			local travel = area:GetHeight() - self:GetHeight()
			if self.drag and travel > 0 then
				local moved = self.drag.y - now / self:GetEffectiveScale()
				area:ScrollTo(self.drag.offset + moved * area.range / travel)
			end
		end)
	end)
	thumb:SetScript("OnMouseUp", function(self)
		self:SetScript("OnUpdate", nil)
		self.drag = nil
		if not self:IsMouseOver() then
			self.fill:SetColorTexture(1, 1, 1, 0.27)
		end
	end)
	bar:Hide()
	return area
end

------------------------------------------------------------------------------
-- Section titles

--- A section's title: small capitals, dim, over a 1px rule `width` wide. Returns the title
--- (its rule is title.rule).
function Widgets.Section(parent, text, width)
	local title = Theme.Text(parent, 12, WHITE.muted)
	title:SetText((text or ""):upper())
	local rule = parent:CreateTexture(nil, "BORDER")
	rule:SetColorTexture(1, 1, 1, 0.07)
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
	if width then
		rule:SetWidth(width)
	end
	title.rule = rule
	return title
end

------------------------------------------------------------------------------
-- Asking first

--- Asks before something that can't be undone, over `owner` (the settings window): a dimmed
--- cover and a box with spec.title, spec.text, a spec.confirm button (spec.onConfirm) and
--- Cancel; a click beside the box cancels. Returns the cover (cover.ok, cover.cancel).
function Widgets.Confirm(owner, spec)
	local cover = owner.confirmCover
	if not cover then
		cover = CreateFrame("Button", nil, owner)
		cover:SetAllPoints(owner)
		cover:SetFrameLevel(owner:GetFrameLevel() + 40)
		cover:RegisterForClicks("AnyUp")
		Theme.Fill(cover, { 0, 0, 0, 0.55 })
		cover:SetScript("OnClick", function(self)
			self:Hide()
		end)
		local box = CreateFrame("Frame", nil, cover)
		box:SetSize(460, 200)
		box:SetPoint("CENTER")
		box:EnableMouse(true)
		Theme.Fill(box, COLORS.wizard)
		Theme.Border(box, COLORS.edgeHover)
		cover.title = Theme.Text(box, 17, 1)
		cover.title:SetPoint("TOPLEFT", 24, -24)
		cover.title:SetPoint("RIGHT", -24, 0)
		cover.text = Theme.Paragraph(box, 13, WHITE.dim, 412)
		cover.text:SetPoint("TOPLEFT", cover.title, "BOTTOMLEFT", 0, -12)
		cover.ok = Widgets.Button(box, "", 140, 32, true)
		cover.ok:SetPoint("BOTTOMRIGHT", -24, 22)
		cover.cancel = Widgets.Button(box, L.CANCEL, 120, 32)
		cover.cancel:SetPoint("RIGHT", cover.ok, "LEFT", -10, 0)
		cover.cancel:SetScript("OnClick", function()
			cover:Hide()
		end)
		cover.box = box
		owner.confirmCover = cover
	end
	Widgets.CloseMenu()
	Widgets.HideTip()
	cover.title:SetText(spec.title)
	cover.text:SetText(spec.text)
	cover.ok:SetText(spec.confirm)
	cover.ok:Paint(false)
	cover.ok:SetScript("OnClick", function()
		cover:Hide()
		spec.onConfirm()
	end)
	cover:Show()
	return cover
end

--- Closes `owner`'s question, if one is open.
function Widgets.CloseConfirm(owner)
	if owner and owner.confirmCover then
		owner.confirmCover:Hide()
	end
end
