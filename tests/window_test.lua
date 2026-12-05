-- The settings window (/timmy): its look, sidebar, header, tabs, footer, combat and Escape.

local ACCENT = { 0.863, 0.655, 0.498 } -- EllesmereUI Forever's, without EllesmereUI

local function Special(w, name)
	for _, each in ipairs(w.env.UISpecialFrames) do
		if each == name then
			return true
		end
	end
	return false
end

test("window: /timmy opens it on the first page, sized as EllesmereUI's, a pixel a unit", function()
	local w, ns = load()
	ok(not ns.Window.IsShown(), "closed at first")
	w:Timmy("")
	local frame = ns.Window.Frame()
	ok(frame:IsShown())
	eq(frame:GetFrameStrata(), "DIALOG")
	same({ frame.w, frame.h }, { 1200, 920 })
	local list
	for _, child in ipairs({ frame:GetChildren() }) do
		list = list or child.list
	end
	-- The list of pages runs from under the fixed rows to 8 above the bottom.
	local top, bottom = -list.points[1][5], list.points[2][5]
	local expected = 0
	for _, group in ipairs(ns.SettingsPages.GROUPS) do
		expected = expected + 28 + #group.pages * 28 + 6
	end
	eq(list.contentHeight, expected, "a row for each group and page")
	-- Longer than the sidebar (here a shorter one, as on a small screen): the list scrolls, and a
	-- page opened shows its row.
	local view = frame.h - top - bottom - 200
	list.h = view
	list:Update()
	ok(list.contentHeight > view and list.range > 0, "the list scrolls")
	list.scripts.OnMouseWheel(list, -1)
	ok(list.offset > 0, "the wheel scrolls it")
	local function InView(key)
		local _, _, _, _, rowY = ns.Window.SidebarRow(key):GetPoint(1)
		return -rowY >= list.offset and -rowY + 28 <= list.offset + view
	end
	ns.Window.Open("performance")
	ok(InView("performance"), "the last page's row scrolled into view")
	ns.Window.Open("alerts")
	ok(InView("alerts"), "and back to the first one's")
	ns.Window.Close()
	near(frame.scale, 768 / 1440, "one unit one pixel on a 1440-pixel screen")
	w.screen = { 3840, 2160 }
	ns.Window.Close()
	w:Timmy("")
	near(frame.scale, 1.5 * 768 / 2160, "larger on a taller screen (2160 / 1440)")
	w.screen = { 1920, 1080 }
	ns.Window.Close()
	w:Timmy("")
	near(frame.scale, 768 / 1080, "never smaller than a pixel a unit")
	eq(ns.Window.Current(), "alerts", "the sidebar's first page")
	ok(Special(w, "TimmyUISettings"), "Escape closes it")
	ok(frame.movable, "it can be dragged")
	frame.scripts.OnDragStart(frame)
	ok(frame.moving)
	frame.scripts.OnDragStop(frame)
	ok(not frame.moving)
end)

test("window: the sidebar picks the page; the header names it; it opens where it was", function()
	local w, ns = load()
	ns.Window.Open()
	local row = ns.Window.SidebarRow("loot")
	eq(row.text:GetText(), "Loot")
	ok(not row.bar:IsShown(), "not picked")
	w:Hover(row)
	ok(row.bar:IsShown(), "pointed at: a pale bar")
	same(row.bar.color, { 1, 1, 1, 0.25 })
	row:Click()
	eq(ns.Window.Current(), "loot")
	same(row.bar.color, { ACCENT[1], ACCENT[2], ACCENT[3], 1 }, "picked: the accent bar")
	same(row.glow.gradient[2], w.env.CreateColor(ACCENT[1], ACCENT[2], ACCENT[3], 0.15), "and its glow")
	eq(row.text.textColor[4], 1, "in white")
	local alerts = ns.Window.SidebarRow("alerts")
	ok(not alerts.bar:IsShown(), "the page before isn't picked any more")
	eq(alerts.text.textColor[4], 0.6)
	ns.Window.Close()
	ns.Window.Open()
	eq(ns.Window.Current(), "loot", "back where it was")
	ns.Window.Open("Flight Path")
	eq(ns.Window.Current(), "flightPath", "by name too")
end)

test("window: tabs for pages with an editor, the active one underlined", function()
	local w, ns = load()
	ns.Window.Open("pvp")
	eq(#ns.Window.Tabs(), 0, "PvP: no tabs")
	ns.Window.Open("buffs")
	local tabs = ns.Window.Tabs()
	eq(#tabs, 2)
	eq(tabs[1].text:GetText(), "Settings")
	eq(tabs[2].text:GetText(), "Lists")
	ok(tabs[1].line:IsShown() and not tabs[2].line:IsShown(), "Settings first")
	tabs[2]:Click()
	same({ ns.Window.Current() }, { "buffs", "lists" })
	ok(tabs[2].line:IsShown() and not tabs[1].line:IsShown())
	ok(ns.BuffsPage.Page():IsVisible())
	ok(not ns.Window.Control("buffs", "buffs"):IsVisible(), "the settings tab hides")
	ns.Window.Open("loot")
	ok(not ns.BuffsPage.Page():IsVisible(), "another page: the editor hides")
	ns.Window.Open("buffs")
	same({ ns.Window.Current() }, { "buffs", "lists" }, "the page opens on the tab it was on")
	OpenTab(w, "buffs", "settings")
	ok(ns.Window.Control("buffs", "buffs"):IsVisible())
end)

test("window: settings two to a row in bands, each with a help tooltip", function()
	local w, ns = load()
	local hold = Option(w, "alerts", "hold")
	local fade = Option(w, "alerts", "fade")
	eq(hold.cell:GetParent(), fade.cell:GetParent(), "side by side")
	eq(fade.cell.points[1][4], 425, "the right half")
	eq(hold.labelText:GetText(), "Show for (seconds)")
	w:Hover(hold.cell)
	local title, body = ns.Widgets.TipShown()
	eq(title, "Show for (seconds)")
	eq(body, ns.L.OPTION_HOLD_TOOLTIP)
	w:Hover(nil)
	eq(ns.Widgets.TipShown(), nil, "gone with the pointer")
	w:Hover(hold.slider)
	eq(ns.Widgets.TipShown(), "Show for (seconds)", "on the control too")
	local icons = Option(w, "alerts", "icons")
	local grow = Option(w, "alerts", "grow")
	eq(icons.cell:GetParent(), grow.cell:GetParent())
	ok(icons.cell:GetParent() ~= hold.cell:GetParent(), "a new section, new rows")
	-- A lone setting takes the left half; a section starts with a light band.
	local reset = Option(w, "dungeons", "announceReset")
	eq(reset.cell.w, 425)
	local band = reset.cell:GetParent():GetRegions()
	same(band.color, { 0, 0, 0, 0.10 })
end)

test("window: it won't open in combat and closes as combat starts", function()
	local w, ns = load()
	w:EnterCombat()
	w.printed = {}
	w:Timmy("")
	ok(not ns.Window.IsShown())
	eq(w.printed[1], "|cff4fb3ffTimmyUI|r: The settings open after combat.")
	w:LeaveCombat()
	w:Timmy("")
	ok(ns.Window.IsShown())
	w.printed = {}
	w:EnterCombat()
	ok(not ns.Window.IsShown(), "closed for the fight")
	eq(w.printed[1], "|cff4fb3ffTimmyUI|r: The settings closed for combat. /timmy opens them again afterwards.")
	w:LeaveCombat()
	w:Timmy("")
	ok(ns.Window.IsShown(), "and opens again after")
end)

test("window: Reload UI reloads; Close and the X close", function()
	local w, ns = load()
	ns.Window.Open()
	local frame = ns.Window.Frame()
	eq(frame.reload:GetText(), "Reload UI")
	frame.reload:Click()
	eq(w.reloads, 1, "inside the click, as the game allows")
	eq(frame.close:GetText(), "Close")
	frame.close:Click()
	ok(not ns.Window.IsShown())
	ns.Window.Open()
	frame.x:Click()
	ok(not ns.Window.IsShown())
end)

test("window: Move Frames closes it and unlocks the frames; Setup Wizard opens the wizard", function()
	local w, ns = load()
	ns.Window.Open()
	local rows = ns.Window.FixedRows()
	eq(rows[1].text:GetText(), "Setup Wizard")
	eq(rows[2].text:GetText(), "Move Frames")
	rows[2]:Click()
	ok(not ns.Window.IsShown())
	ok(ns.Mover.IsUnlocked())
	ns.Mover.Lock()
	ns.Window.Open()
	rows[1]:Click()
	ok(not ns.Window.IsShown(), "it makes way")
	ok(ns.Wizard.IsShown())
	eq(#w.errors, 0)
end)

test("window: a dropdown's menu lists its choices, the picked one marked; a click elsewhere closes it", function()
	local w, ns = load()
	local outline = Option(w, "alerts", "outline")
	eq(outline:GetText(), "Thin")
	outline:Click()
	local entries = ns.Widgets.MenuEntries()
	same({ entries[1][2], entries[2][2], entries[3][2] }, { "None", "Thin", "Thick" })
	ok(Special(w, "TimmyUISettingsMenu"), "Escape closes it")
	local menu = w.env.TimmyUISettingsMenu
	eq(menu:GetFrameStrata(), "FULLSCREEN_DIALOG", "above the window")
	ok(menu.rows[2].mark:IsShown() and not menu.rows[1].mark:IsShown(), "Thin is marked")
	same(menu.rows[2].text.textColor, { ACCENT[1], ACCENT[2], ACCENT[3], 1 })
	ns.Widgets.ClickMenu("THICKOUTLINE")
	eq(ns.db.outline, "THICKOUTLINE")
	eq(outline:GetText(), "Thick")
	eq(ns.Widgets.MenuEntries(), nil, "closed by the pick")
	outline:Click()
	outline:Click()
	eq(ns.Widgets.MenuEntries(), nil, "a second click on it closes it")
	outline:Click()
	local catcher
	for _, frame in ipairs(w.frames) do
		if frame.allPoints == w.UIParent and frame.kind == "Button" then
			catcher = frame
		end
	end
	ok(catcher:IsShown(), "a click anywhere else...")
	eq(catcher:GetFrameStrata(), "FULLSCREEN_DIALOG")
	catcher:Click()
	eq(ns.Widgets.MenuEntries(), nil, "...closes it")
	ok(not catcher:IsShown())
	eq(ns.db.outline, "THICKOUTLINE", "without a pick")
	outline:Click()
	ns.Window.Close()
	eq(ns.Widgets.MenuEntries(), nil, "closing the window closes it")
end)

test("window: the font is EllesmereUI's Expressway when it shares it, else TimmyUI's", function()
	local w, ns = load()
	ns.Window.Open()
	local font = w.fonts.TimmyUISettingsFont14
	eq(font.path, "Fonts\\FRIZQT__.TTF", "TimmyUI's font: the game's by default")
	ns.Set("font", "game:ARIALN")
	eq(font.path, "Fonts\\ARIALN.TTF", "it follows TimmyUI's font")
	local path = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\EUI Highway.ttf"
	local w2, ns2 = load({ lsm = { Expressway = path } })
	ns2.Window.Open()
	eq(w2.fonts.TimmyUISettingsFont14.path, path, "Expressway")
	ns2.Set("font", "game:ARIALN")
	eq(w2.fonts.TimmyUISettingsFont14.path, path, "still Expressway")
	eq(w2.fonts.TimmyUISettingsFont14.flags, "", "no outline")
end)

test("window: EllesmereUI's accent, followed as it changes", function()
	local accent = { 0.2, 0.6, 1 }
	local listeners = {}
	local w, ns = load()
	w.env.EllesmereUI = {
		GetAccentColor = function()
			return accent[1], accent[2], accent[3]
		end,
		RegAccent = function(entry)
			listeners[#listeners + 1] = entry.fn
		end,
	}
	ns.Window.Open("loot")
	eq(#listeners, 1, "it asks to hear of changes")
	local row = ns.Window.SidebarRow("loot")
	same(row.bar.color, { 0.2, 0.6, 1, 1 })
	local toggle = Option(w, "loot", "lootRolls")
	same(toggle.track.color, { 0.2, 0.6, 1, 0.75 }, "a toggle that is on")
	accent = { 0.9, 0.1, 0.1 }
	for _, fn in ipairs(listeners) do
		fn()
	end
	same(row.bar.color, { 0.9, 0.1, 0.1, 1 }, "followed")
	same(toggle.track.color, { 0.9, 0.1, 0.1, 0.75 })
	same(ns.Window.Frame().close.fill.color, { 0.9, 0.1, 0.1, 0.85 }, "the Close button's fill")
end)

test("window: a page whose part didn't load is left out", function()
	local w, ns = load()
	ns.XPBar = nil
	ns.Window.Open()
	eq(ns.Window.SidebarRow("xpBar"), nil)
	ok(ns.Window.SidebarRow("quests"))
	eq(ns.SettingsPages.Find("xpBar"), nil)
	eq(#w.errors, 0)
end)

test("window: Esc > Options > AddOns > TimmyUI opens it", function()
	local w, ns = load()
	local category = w.settings.categories[1]
	eq(category.name, "TimmyUI")
	ok(category.registered, "in the AddOns list")
	local panel, open = ns.Options.Stub()
	eq(category.frame, panel)
	eq(open:GetText(), "Open TimmyUI")
	w.settingsPanelShown = true
	open:Click()
	ok(not w.settingsPanelShown, "the game's options make way")
	ok(ns.Window.IsShown())
end)
