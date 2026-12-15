-- TimmyUI's settings window (/timmy), in TimmyUI's flat look (Theme.lua). On the left a
-- sidebar: TimmyUI's name and the profile in use, three fixed rows (Setup Wizard, Move Frames,
-- Profiles), then the pages by group (Pages.lua). On the right the page's name and a line about
-- it, tabs for a page's editors (Settings | Messages...), the content, which scrolls, and a
-- footer with Reload UI and Close.
-- A page's settings sit two to a row in alternating bands, a help tooltip on each. Every
-- change applies at once. The window opens out of combat only and closes as combat starts;
-- Escape closes it; it can be dragged by its empty parts.
local _, ns = ...
local L = ns.L
local Theme = ns.Theme
local Widgets = ns.Widgets
local Pages = ns.SettingsPages
local COLORS = Theme.COLORS
local WHITE = Theme.WHITE

local Window = {}
ns.Window = Window

local WIDTH, HEIGHT = 1200, 920
local SIDEBAR = 260
local HEADER = 118
local TABS = 40
local FOOTER = 72
local PAD = 45
local ROW = 50
local CHECK_ROW = 36
local SIDEBAR_ROW = 28
local FIXED_ROW = 36
local CONTENT_WIDTH = WIDTH - SIDEBAR - 2 * PAD
local HALF = CONTENT_WIDTH / 2

local frame, sidebar, header, tabBar, content, footer
local brand, profileLine, title, description, closeButton
local groupHeads = {} -- the sections' names
local groups = {} -- the sidebar's sections: { head (its name's row), rows (its pages'), open }
local fixedRows = {}
local pageRows = {} -- page key -> its sidebar row
local tabButtons = {}
local built = {} -- page key -> the page as built: { spec, tabs, hosts, controls, buttons, defaults, list }
local current, currentTab -- what shows
local shownHost

------------------------------------------------------------------------------
-- The sidebar

local function PaintRow(row, selected)
	row.selected = selected
	row.hover:Hide()
	if selected then
		local r, g, b = Theme.Accent()
		row.bar:SetColorTexture(r, g, b, 1)
		row.bar:Show()
		row.glow:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0.15), CreateColor(r, g, b, 0))
		row.glow:Show()
		row.text:SetTextColor(1, 1, 1, WHITE.bright)
	else
		row.bar:Hide()
		row.glow:Hide()
		row.text:SetTextColor(1, 1, 1, WHITE.idle)
	end
end

local function SidebarRow(text, height, size, x, parent)
	local row = CreateFrame("Button", nil, parent or sidebar)
	row:SetHeight(height)
	row.glow = row:CreateTexture(nil, "BACKGROUND")
	row.glow:SetAllPoints()
	row.glow:SetColorTexture(1, 1, 1, 1)
	row.hover = Theme.Fill(row, COLORS.hover, "BORDER")
	row.bar = row:CreateTexture(nil, "ARTWORK")
	row.bar:SetPoint("TOPLEFT")
	row.bar:SetPoint("BOTTOMLEFT")
	row.bar:SetWidth(3)
	row.text = Theme.Text(row, size, WHITE.idle)
	row.text:SetPoint("LEFT", x, 0)
	row.text:SetPoint("RIGHT", -12, 0)
	row.text:SetText(text)
	row:SetScript("OnEnter", function(self)
		if not self.selected then
			self.hover:Show()
			self.bar:SetColorTexture(1, 1, 1, 0.25)
			self.bar:Show()
			self.text:SetTextColor(1, 1, 1, WHITE.hover)
		end
	end)
	row:SetScript("OnLeave", function(self)
		if not self.selected then
			PaintRow(self, false)
		end
	end)
	PaintRow(row, false)
	return row
end

local function OpenWizard()
	if ns.Wizard then
		ns.Wizard.Open()
	end
end

-- A section's heading: its name in the accent colour, an arrow at the right saying whether its pages show. A
-- click shows or hides them (GroupClick).
local function GroupHead(name, parent)
	local head = CreateFrame("Button", nil, parent)
	head:SetHeight(SIDEBAR_ROW)
	head.hover = Theme.Fill(head, COLORS.hover, "BORDER")
	head.hover:Hide()
	head.bar = head:CreateTexture(nil, "ARTWORK")
	head.bar:SetPoint("TOPLEFT")
	head.bar:SetPoint("BOTTOMLEFT")
	head.bar:SetWidth(3)
	head.text = Theme.Text(head, 15, 1)
	head.text:SetPoint("LEFT", 20, 0)
	head.text:SetPoint("RIGHT", -30, 0)
	head.text:SetText(name)
	head.shut = Widgets.Chevron(head, "right", 0.5)
	head.shut:SetPoint("RIGHT", -16, 0)
	head.open = Widgets.Chevron(head, "down", 0.5)
	head.open:SetPoint("RIGHT", -14, 0)
	head:SetScript("OnEnter", function(self)
		self.hover:Show()
	end)
	head:SetScript("OnLeave", function(self)
		self.hover:Hide()
	end)
	return head
end

-- Places the sections in the sidebar's list: each heading, and under an open one its pages. A shut section
-- holding the page that shows is marked as a selected page is.
local function LayoutSidebar()
	local y = 0
	local r, g, b = Theme.Accent()
	for _, group in ipairs(groups) do
		local head, holds = group.head, false
		head:ClearAllPoints()
		head:SetPoint("TOPLEFT", 0, -y)
		head:SetPoint("RIGHT")
		group.top = y
		y = y + SIDEBAR_ROW
		for _, row in ipairs(group.rows) do
			holds = holds or row.key == current
			row:SetShown(group.open)
			if group.open then
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", 0, -y)
				row:SetPoint("RIGHT")
				y = y + SIDEBAR_ROW
			end
		end
		group.bottom = y
		head.shut:SetShown(not group.open)
		head.open:SetShown(group.open)
		head.bar:SetColorTexture(r, g, b, 1)
		head.bar:SetShown(holds and not group.open)
		y = y + (group.open and 6 or 0)
	end
	sidebar.list:SetContentHeight(y)
end

-- A click on a section's heading: its pages show or hide; opened past the sidebar's end, it scrolls into view.
local function GroupClick(group)
	group.open = not group.open
	LayoutSidebar()
	local list = sidebar.list
	local view = list:GetHeight() or 0
	if group.open and view > 0 and group.bottom > list.offset + view then
		list:ScrollTo(math.min(group.top, group.bottom - view))
	end
end

local function BuildSidebar()
	sidebar = CreateFrame("Frame", nil, frame)
	sidebar:SetPoint("TOPLEFT")
	sidebar:SetPoint("BOTTOMLEFT")
	sidebar:SetWidth(SIDEBAR)
	Theme.Fill(sidebar, COLORS.sidebar)
	Theme.Line(sidebar, "RIGHT", COLORS.line)
	brand = Theme.Text(sidebar, 26, 1)
	brand:SetPoint("TOPLEFT", 24, -28)
	brand:SetText(L.TITLE)
	local version = Theme.Text(sidebar, 12, WHITE.dim)
	version:SetPoint("TOPLEFT", brand, "BOTTOMLEFT", 1, -6)
	local number = ns.VERSION
	version:SetText(type(number) == "string" and not number:find("^@") and L.WINDOW_VERSION:format(number) or "")
	profileLine = Theme.Text(sidebar, 12, WHITE.dim)
	profileLine:SetPoint("TOPLEFT", version, "BOTTOMLEFT", 0, -4)
	profileLine:SetPoint("RIGHT", -12, 0)

	local y = 98
	for _, fixed in ipairs({
		{ L.WINDOW_SETUP, OpenWizard },
		{ L.WINDOW_MOVE, Pages.MoveFrames },
		{
			L.WINDOW_PROFILES,
			function()
				Window.Open("profiles")
			end,
			"profiles",
		},
	}) do
		local row = SidebarRow(fixed[1], FIXED_ROW, 14, 24)
		row:SetPoint("TOPLEFT", 0, -y)
		row:SetPoint("RIGHT")
		row:SetScript("OnClick", fixed[2])
		row.key = fixed[3]
		fixedRows[#fixedRows + 1] = row
		y = y + FIXED_ROW
	end
	local rule = sidebar:CreateTexture(nil, "BORDER")
	rule:SetColorTexture(unpack(COLORS.line))
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT", 20, -(y + 8))
	rule:SetPoint("RIGHT", -20, 0)
	y = y + 18

	-- The pages by section, in a list that scrolls when it is longer than the sidebar; every section shut to
	-- begin with (until a click on its name, or one of its pages opens).
	local list = Widgets.ScrollArea(sidebar)
	list:SetPoint("TOPLEFT", 0, -y)
	list:SetPoint("BOTTOMRIGHT", -12, 8)
	list.child:SetWidth(SIDEBAR - 12)
	sidebar.list = list
	for _, spec in ipairs(Pages.GROUPS) do
		local rows = {}
		for _, key in ipairs(spec.pages) do
			local page = Pages.Find(key)
			if page then
				local row = SidebarRow(page.name, SIDEBAR_ROW, 14, 36, list.child)
				row:SetScript("OnClick", function()
					Window.Open(page.key)
				end)
				row.key = page.key
				pageRows[page.key] = row
				rows[#rows + 1] = row
			end
		end
		if #rows > 0 then
			local group = { head = GroupHead(spec.name, list.child), rows = rows, open = false }
			group.head:SetScript("OnClick", function()
				GroupClick(group)
			end)
			groups[#groups + 1] = group
			groupHeads[#groupHeads + 1] = group.head.text
		end
	end
	LayoutSidebar()
end

------------------------------------------------------------------------------
-- A page's settings

local function Control(cell, item)
	local get = item.get or function()
		return ns.Get(item.key)
	end
	local set = item.set or function(value)
		ns.Set(item.key, value)
	end
	if item.type == "toggle" then
		return Widgets.Toggle(cell, get, set)
	elseif item.type == "check" then
		return Widgets.Checkbox(cell, get, set)
	elseif item.type == "slider" then
		return Widgets.Slider(cell, {
			get = get,
			set = set,
			min = item.min,
			max = item.max,
			step = item.step,
			format = item.format,
			width = 140,
		})
	elseif item.type == "dropdown" then
		return Widgets.Dropdown(cell, { get = get, set = set, choices = item.choices, width = 180 })
	elseif item.type == "button" then
		local button = Widgets.Button(cell, item.text, 150, 30)
		button:SetScript("OnClick", function(self)
			item.onClick(self)
		end)
		return button
	end
	error("unknown kind of setting: " .. tostring(item.type))
end

-- One setting, `width` wide at `x` in its row: its name on the left and its control on the
-- right (a checkbox: on the left, its name after it; a click on the name ticks it too).
local function Cell(page, row, item, x, width)
	local cell = CreateFrame("Frame", nil, row)
	cell:SetPoint("TOPLEFT", x, 0)
	cell:SetSize(width, row:GetHeight())
	cell:EnableMouse(true)
	local control = Control(cell, item)
	local label = Theme.Text(cell, 14, WHITE.label)
	label:SetWordWrap(true)
	label:SetText(item.label)
	if item.type == "check" then
		control:SetPoint("LEFT", 20, 0)
		label:SetPoint("LEFT", control, "RIGHT", 12, 0)
		label:SetPoint("RIGHT", -20, 0)
		cell:SetScript("OnMouseUp", function(_, button)
			if button == "LeftButton" and control:IsEnabled() then
				control:Click()
			end
		end)
	else
		control:SetPoint("RIGHT", -20, 0)
		label:SetPoint("LEFT", 20, 0)
		label:SetPoint("RIGHT", control, "LEFT", -14, 0)
	end
	-- A setting that can't be used now (item.disabled() says why): dimmed, and its tooltip says why.
	local tooltip = item.tooltip
	if item.disabled then
		local refresh = control.Refresh
		function control.Refresh(self)
			if refresh then
				refresh(self)
			end
			self:SetEnabled(not item.disabled())
		end
		control:Refresh()
		tooltip = function()
			return item.disabled() or item.tooltip
		end
	end
	if tooltip then
		Widgets.Tooltip(cell, item.label, tooltip)
		-- A slider's own frame takes no mouse: its track does.
		Widgets.Tooltip(control.slider or control, item.label, tooltip)
	end
	control.item, control.labelText, control.cell = item, label, cell
	page.list[#page.list + 1] = control
	if item.key then
		page.controls[item.key] = control
	end
	if item.type == "button" then
		page.buttons[item.text] = control
	end
	return cell
end

-- What a setting goes back to with Defaults: its own default (the Professions page's), else TimmyUI's; nil: it
-- isn't a setting (a button).
local function Default(item)
	if item.default ~= nil then
		return item.default
	end
	return item.key and ns.DEFAULTS[item.key]
end

-- The section under the header at `index`: its settings, and the positions its Reset position buttons put
-- back; nil without settings (a section of buttons).
local function SectionOf(items, index)
	local settings, resets = {}, {}
	for at = index + 1, #items do
		local item = items[at]
		if item.type == "header" then
			break
		end
		if Default(item) ~= nil then
			settings[#settings + 1] = item
		end
		resets[#resets + 1] = item.reset
	end
	return #settings > 0 and { settings = settings, resets = resets } or nil
end

-- Asks, then puts every setting of `section` (titled `name`) back to its default, and its frame to its usual
-- place.
local function AskDefaults(name, section)
	Widgets.Confirm(frame, {
		title = L.DEFAULTS_TITLE:format(name),
		text = #section.resets > 0 and L.DEFAULTS_TEXT_POSITION or L.DEFAULTS_TEXT,
		confirm = L.BUTTON_DEFAULTS,
		onConfirm = function()
			for _, item in ipairs(section.settings) do
				if item.default ~= nil then
					item.set(item.default)
				else
					ns.Set(item.key, ns.DEFAULTS[item.key])
				end
			end
			for _, reset in ipairs(section.resets) do
				reset()
			end
		end,
	})
end

-- The settings in `host`: section titles, and rows of two settings each in alternating bands
-- (each section starts with a light one); a section's Defaults link sits at its title's right end.
local function Rows(page, host, items)
	local area = Widgets.ScrollArea(host)
	area:SetPoint("TOPLEFT", PAD, -24)
	area:SetPoint("BOTTOMRIGHT", -PAD, 16)
	local child = area.child
	child:SetWidth(CONTENT_WIDTH)
	local y, band, index = 0, 0, 1
	while index <= #items do
		local item = items[index]
		if item.type == "header" then
			if y > 0 then
				y = y + 26
			end
			local section = Widgets.Section(child, item.text, CONTENT_WIDTH)
			section:SetPoint("TOPLEFT", 0, -y)
			local settings = SectionOf(items, index)
			if settings then
				-- Level with the title, its text ending where the rule does.
				local link = Widgets.Link(child, L.BUTTON_DEFAULTS, function()
					AskDefaults(item.text, settings)
				end)
				link:SetPoint("RIGHT", section, "LEFT", CONTENT_WIDTH, 0)
				link.text:ClearAllPoints()
				link.text:SetPoint("RIGHT")
				page.defaults[item.text] = link
			end
			y = y + 30
			band = 0
			index = index + 1
		else
			local partner = items[index + 1]
			if partner and partner.type == "header" then
				partner = nil
			end
			local checks = item.type == "check" and (not partner or partner.type == "check")
			local height = checks and CHECK_ROW or ROW
			band = band + 1
			local row = CreateFrame("Frame", nil, child)
			row:SetPoint("TOPLEFT", 0, -y)
			row:SetSize(CONTENT_WIDTH, height)
			Theme.Fill(row, band % 2 == 1 and COLORS.bandOdd or COLORS.bandEven)
			Cell(page, row, item, 0, HALF)
			if partner then
				Cell(page, row, partner, HALF, HALF)
			end
			y = y + height
			index = index + (partner and 2 or 1)
		end
	end
	area:SetContentHeight(y + 12)
	page.area = area
end

local function Refresh(page)
	for _, control in ipairs(page and page.list or {}) do
		if control.Refresh then
			control:Refresh()
		end
	end
end

-- What shows takes a changed setting.
local function RefreshShown()
	if frame and frame:IsShown() and current then
		Refresh(built[current])
	end
end

------------------------------------------------------------------------------
-- Pages and tabs

local function Build(spec)
	local page = { spec = spec, tabs = {}, hosts = {}, controls = {}, buttons = {}, defaults = {}, list = {} }
	if spec.rows then
		page.tabs[1] = {
			key = "settings",
			name = L.TAB_SETTINGS,
			build = function(host)
				Rows(page, host, spec.rows())
			end,
		}
	end
	if spec.canvas then
		page.tabs[#page.tabs + 1] = { key = "page", name = spec.name, build = spec.canvas }
	end
	for _, tab in ipairs(spec.tabs or {}) do
		page.tabs[#page.tabs + 1] = { key = tab.key, name = tab.name, build = tab.attach }
	end
	built[spec.key] = page
	return page
end

-- Tab `tab`'s frame, built the first time it shows.
local function Host(page, tab)
	local host = page.hosts[tab.key]
	if not host then
		host = CreateFrame("Frame", nil, content)
		host:SetAllPoints(content)
		host:Hide()
		page.hosts[tab.key] = host
		tab.build(host)
	end
	return host
end

local function TabButton(index)
	local tab = tabButtons[index]
	if tab then
		return tab
	end
	tab = CreateFrame("Button", nil, tabBar)
	tab:SetHeight(TABS)
	tab.text = Theme.Text(tab, 16, WHITE.idle, "CENTER")
	tab.text:SetPoint("CENTER", 0, 1)
	tab.line = tab:CreateTexture(nil, "ARTWORK")
	tab.line:SetHeight(2)
	tab.line:SetPoint("BOTTOMLEFT")
	tab.line:SetPoint("BOTTOMRIGHT")
	tab:SetScript("OnEnter", function(self)
		if not self.active then
			self.text:SetTextColor(1, 1, 1, WHITE.hover)
		end
	end)
	tab:SetScript("OnLeave", function(self)
		if not self.active then
			self.text:SetTextColor(1, 1, 1, WHITE.idle)
		end
	end)
	tab:SetScript("OnClick", function(self)
		Window.Open(current, self.key)
	end)
	tabButtons[index] = tab
	return tab
end

local function LayoutTabs(page)
	local x = PAD - 12
	local r, g, b = Theme.Accent()
	for index, each in ipairs(page.tabs) do
		local tab = TabButton(index)
		tab.key = each.key
		tab.active = each.key == currentTab
		tab.text:SetText(each.name)
		tab:SetWidth(math.max(70, tab.text:GetStringWidth() + 24))
		tab:ClearAllPoints()
		tab:SetPoint("BOTTOMLEFT", x, 0)
		tab.text:SetTextColor(1, 1, 1, tab.active and WHITE.bright or WHITE.idle)
		tab.line:SetColorTexture(r, g, b, 1)
		tab.line:SetShown(tab.active)
		tab:Show()
		x = x + tab:GetWidth() + 8
	end
	for index = #page.tabs + 1, #tabButtons do
		tabButtons[index]:Hide()
	end
end

-- Shows page `spec` on tab `tabKey`; without one, on the tab it was on last. `reveal`: its section opens in
-- the sidebar.
local function Select(spec, tabKey, reveal)
	local page = built[spec.key] or Build(spec)
	tabKey = tabKey or page.lastTab
	local tab
	for _, each in ipairs(page.tabs) do
		if each.key == tabKey then
			tab = each
		end
	end
	tab = tab or page.tabs[1]
	page.lastTab = tab.key
	Widgets.CloseMenu()
	Widgets.HideTip()
	Widgets.CloseConfirm(frame)
	current, currentTab = spec.key, tab.key
	title:SetText(spec.name)
	description:SetText(spec.description or "")
	for key, row in pairs(pageRows) do
		PaintRow(row, key == current)
	end
	for _, group in ipairs(reveal and groups or {}) do
		for _, row in ipairs(group.rows) do
			group.open = group.open or row.key == current
		end
	end
	LayoutSidebar()
	-- The page's row in view: the list scrolls once it is longer than the sidebar.
	local pageRow, list = pageRows[current], sidebar and sidebar.list
	local view = list and list:GetHeight() or 0
	if pageRow and pageRow:IsShown() and view > 0 then
		local _, _, _, _, y = pageRow:GetPoint(1)
		local top = -(y or 0)
		if top < list.offset then
			list:ScrollTo(top)
		elseif top + SIDEBAR_ROW > list.offset + view then
			list:ScrollTo(top + SIDEBAR_ROW - view)
		end
	end
	for _, row in ipairs(fixedRows) do
		if row.key then
			PaintRow(row, row.key == current)
		end
	end
	local tabs = #page.tabs > 1
	tabBar:SetShown(tabs)
	if tabs then
		LayoutTabs(page)
	end
	local above = tabs and tabBar or header
	content:ClearAllPoints()
	content:SetPoint("TOPLEFT", above, "BOTTOMLEFT")
	content:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT")
	content:SetPoint("BOTTOMLEFT", footer, "TOPLEFT")
	content:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT")
	local host = Host(page, tab)
	if shownHost and shownHost ~= host then
		shownHost:Hide()
	end
	Refresh(page)
	shownHost = host
	host:Show()
end

------------------------------------------------------------------------------
-- The window

local function Create()
	if frame then
		return
	end
	frame = CreateFrame("Frame", "TimmyUISettings", UIParent)
	frame:SetScale(Theme.Scale()) -- before anything measures its pixels
	frame:SetSize(WIDTH, HEIGHT)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:SetDontSavePosition(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self)
		self:StartMoving()
	end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
	end)
	frame:SetScript("OnHide", function()
		Widgets.CloseMenu()
		Widgets.HideTip()
	end)
	frame:Hide()
	Theme.Fill(frame, COLORS.base)
	-- Escape closes it, as it does the game's own windows.
	if type(UISpecialFrames) == "table" then
		table.insert(UISpecialFrames, "TimmyUISettings")
	end

	BuildSidebar()

	header = CreateFrame("Frame", nil, frame)
	header:SetPoint("TOPLEFT", SIDEBAR, 0)
	header:SetPoint("TOPRIGHT")
	header:SetHeight(HEADER)
	Theme.Fill(header, COLORS.header)
	Theme.Line(header, "BOTTOM", COLORS.line)
	title = Theme.Text(header, 32, 1)
	title:SetPoint("TOPLEFT", PAD, -28)
	description = Theme.Paragraph(header, 14, WHITE.dim, WIDTH - SIDEBAR - 2 * PAD)
	description:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)

	tabBar = CreateFrame("Frame", nil, frame)
	tabBar:SetPoint("TOPLEFT", header, "BOTTOMLEFT")
	tabBar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT")
	tabBar:SetHeight(TABS)
	Theme.Fill(tabBar, COLORS.header)
	Theme.Line(tabBar, "BOTTOM", COLORS.line)
	tabBar:Hide()

	footer = CreateFrame("Frame", nil, frame)
	footer:SetPoint("BOTTOMLEFT", SIDEBAR, 0)
	footer:SetPoint("BOTTOMRIGHT")
	footer:SetHeight(FOOTER)
	Theme.Fill(footer, COLORS.footer)
	Theme.Line(footer, "TOP", COLORS.line)
	-- The game lets addon code reload only inside a click.
	local reload = Widgets.Button(footer, L.BUTTON_RELOAD, 160, 34)
	reload:SetPoint("LEFT", PAD, 0)
	reload:SetScript("OnClick", function()
		ReloadUI()
	end)
	closeButton = Widgets.Button(footer, L.BUTTON_CLOSE, 140, 34, true)
	closeButton:SetPoint("RIGHT", -PAD, 0)
	closeButton:SetScript("OnClick", function()
		Window.Close()
	end)
	frame.reload, frame.close = reload, closeButton

	content = CreateFrame("Frame", nil, frame)
	Theme.Fill(content, COLORS.content)

	local x = Widgets.IconButton(frame, "close", 24)
	x:SetPoint("TOPRIGHT", -12, -12)
	x:SetFrameLevel(header:GetFrameLevel() + 5)
	x:SetScript("OnClick", function()
		Window.Close()
	end)
	frame.x = x

	-- The window's 1px black edge, over its parts.
	local edge = CreateFrame("Frame", nil, frame)
	edge:SetAllPoints()
	edge:SetFrameLevel(frame:GetFrameLevel() + 30)
	Theme.Border(edge, COLORS.outline)

	local r, g, b = Theme.Accent()
	brand:SetTextColor(r, g, b, 1)
	for _, head in ipairs(groupHeads) do
		head:SetTextColor(r, g, b, 1)
	end
	Theme.OnAccent(Window.Repaint)
	Window.ShowProfile()
end

--- The sidebar names the profile in use.
function Window.ShowProfile()
	if profileLine and ns.Profiles then
		profileLine:SetText(L.WINDOW_PROFILE:format((ns.Profiles.Current())))
	end
end

--- EllesmereUI's accent changed: everything in it follows.
function Window.Repaint()
	if not frame then
		return
	end
	local r, g, b = Theme.Accent()
	brand:SetTextColor(r, g, b, 1)
	for _, head in ipairs(groupHeads) do
		head:SetTextColor(r, g, b, 1)
	end
	for key, row in pairs(pageRows) do
		PaintRow(row, key == current)
	end
	for _, row in ipairs(fixedRows) do
		if row.key then
			PaintRow(row, row.key == current)
		end
	end
	LayoutSidebar()
	closeButton:Paint(false)
	if current and built[current] and #built[current].tabs > 1 then
		LayoutTabs(built[current])
	end
	RefreshShown()
end

--- Opens the window on page `key` (its key, such as "flightPath", or its name), on tab `tab`
--- ("settings", or an editor's: "messages", "labels", "lists"); without them, where it was.
--- Not in combat. Returns whether it opened.
function Window.Open(key, tab)
	if InCombatLockdown() then
		ns.Print(L.OPTIONS_IN_COMBAT)
		return false
	end
	Create()
	local spec = (key and Pages.Find(key)) or (current and Pages.Find(current)) or Pages.Ordered()[1]
	if not spec then
		return false
	end
	frame:SetScale(Theme.Scale())
	frame:Show()
	Select(spec, tab, key ~= nil)
	return true
end

function Window.Close()
	if frame and frame:IsShown() then
		frame:Hide()
	end
end

function Window.Toggle()
	if Window.IsShown() then
		Window.Close()
	else
		Window.Open()
	end
end

function Window.IsShown()
	return frame ~= nil and frame:IsShown()
end

--- The page and tab showing (or last shown).
function Window.Current()
	return current, currentTab
end

--- For tests: the window, a built page, its control for setting `settingKey`, its button
--- with text `text`, the Defaults button of its section `title`, the sidebar row of page `key`, the sidebar's
--- sections ({ name, open, rows, head }) and the tab buttons.
function Window.Frame()
	return frame
end

function Window.Page(key)
	local spec = Pages.Find(key)
	return spec and built[spec.key]
end

function Window.Control(key, settingKey)
	local page = Window.Page(key)
	return page and page.controls[settingKey]
end

function Window.Button(key, text)
	local page = Window.Page(key)
	return page and page.buttons[text]
end

function Window.DefaultsButton(key, section)
	local page = Window.Page(key)
	return page and page.defaults[section]
end

function Window.SidebarRow(key)
	return pageRows[key]
end

function Window.Groups()
	local out = {}
	for index, group in ipairs(groups) do
		out[index] = { name = group.head.text:GetText(), open = group.open, rows = group.rows, head = group.head }
	end
	return out
end

function Window.FixedRows()
	return fixedRows
end

function Window.Tabs()
	local list = {}
	for _, tab in ipairs(tabButtons) do
		if tab:IsVisible() then
			list[#list + 1] = tab
		end
	end
	return list
end

function Window.Init()
	-- It closes as combat starts (the game won't let it open again until combat ends).
	ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
		if Window.IsShown() then
			Window.Close()
			ns.Print(L.OPTIONS_CLOSED_FOR_COMBAT)
		end
	end)
	ns.On("SETTING_CHANGED", RefreshShown)
	ns.On("RULES_CHANGED", RefreshShown)
	ns.On("PROFILE_CHANGED", function()
		Window.ShowProfile()
		RefreshShown()
	end)
	if ns.Craft and ns.Craft.Events then
		ns.Craft.Events.On("CF_SETTINGS_CHANGED", RefreshShown)
	end
	local function Rescale()
		if frame then
			frame:SetScale(Theme.Scale())
		end
	end
	ns.RegisterEvent("UI_SCALE_CHANGED", Rescale)
	ns.RegisterEvent("DISPLAY_SIZE_CHANGED", Rescale)
end
