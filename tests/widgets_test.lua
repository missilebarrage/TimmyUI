-- The settings window's controls (Settings/Widgets.lua), on their own.

local ACCENT = { 0.863, 0.655, 0.498 }

-- A value the controls read and write, and how many times it was written.
local function Store(value)
	local store = { value = value, writes = 0 }
	function store.get()
		return store.value
	end
	function store.set(v)
		store.value = v
		store.writes = store.writes + 1
	end
	return store
end

local function Parent(w)
	return w.env.CreateFrame("Frame", nil, w.UIParent)
end

test("widgets: a toggle flips on a click, the accent when on", function()
	local w, ns = load()
	local store = Store(false)
	local toggle = ns.Widgets.Toggle(Parent(w), store.get, store.set)
	eq(toggle.kind, "toggle")
	same({ toggle.w, toggle.h }, { 40, 20 })
	same(toggle.track.color, { 0.267, 0.267, 0.267, 0.65 }, "off: grey")
	eq(toggle.knob.points[1][1], "LEFT")
	toggle:Click()
	eq(store.value, true)
	same(toggle.track.color, { ACCENT[1], ACCENT[2], ACCENT[3], 0.75 }, "on: the accent")
	eq(toggle.knob.points[1][1], "RIGHT", "the knob moves over")
	eq(toggle:GetValue(), true)
	store.value = false
	toggle:Refresh()
	eq(toggle.knob.points[1][1], "LEFT", "Refresh reads the value again")
	toggle:Disable()
	eq(toggle.alpha, 0.4, "dim while it can't be used")
	toggle:Enable()
	eq(toggle.alpha, 1)
end)

test("widgets: a checkbox ticks with an accent square", function()
	local w, ns = load()
	local store = Store(true)
	local box = ns.Widgets.Checkbox(Parent(w), store.get, store.set)
	ok(box.mark:IsShown())
	ok(box:GetChecked())
	box:Click()
	eq(store.value, false)
	ok(not box.mark:IsShown())
	ok(not box:GetChecked())
	w:Hover(box)
	same(box.edges[1].color, { 1, 1, 1, 0.30 }, "pointed at: a brighter edge")
	w:Hover(nil)
	same(box.edges[1].color, { 1, 1, 1, 0.14 })
end)

test("widgets: a slider snaps to its steps and stays in its range; its box takes a typed value", function()
	local w, ns = load()
	local store = Store(3)
	local slider = ns.Widgets.Slider(Parent(w), {
		get = store.get,
		set = store.set,
		min = 0.5,
		max = 10,
		step = 0.5,
		format = function(v)
			return ("%.1f s"):format(v)
		end,
	})
	eq(slider.box:GetText(), "3.0 s")
	eq(slider.slider:GetValue(), 3)
	slider.slider:Drag(4.3)
	eq(store.value, 4.5, "to the nearest step")
	eq(slider.box:GetText(), "4.5 s")
	slider:SetValue(50)
	eq(store.value, 10, "at most its maximum")
	slider:SetValue(-3)
	eq(store.value, 0.5, "at least its minimum")
	local writes = store.writes
	store.value = 7
	slider:Refresh()
	eq(store.writes, writes, "showing a value doesn't write it")
	eq(slider.slider:GetValue(), 7)
	slider.box:SetFocus()
	eq(slider.box:GetText(), "7", "the bare number while typing")
	slider.box:SetText("2.25")
	slider.box:ClearFocus()
	eq(store.value, 2.5, "typed, then snapped")
	eq(slider.box:GetText(), "2.5 s")
	slider.box:SetFocus()
	slider.box:SetText("abc")
	slider.box:ClearFocus()
	eq(store.value, 2.5, "not a number: unchanged")
	eq(slider.box:GetText(), "2.5 s")
	-- The fill reaches the thumb's middle: 2.5 of 0.5-10 on a 160 track with a 14 thumb.
	near(slider.fill.w, (2 / 9.5) * 146 + 7, "the fill")
end)

test("widgets: a dropdown shows the picked name; a list read when it opens", function()
	local w, ns = load()
	local store = Store("b")
	local list = { { "a", "Apple" }, { "b", "Banana" } }
	local dropdown = ns.Widgets.Dropdown(Parent(w), {
		get = store.get,
		set = store.set,
		choices = function()
			return list
		end,
	})
	eq(dropdown:GetText(), "Banana")
	list[3] = { "c", "Cherry" }
	dropdown:Click()
	eq(#ns.Widgets.MenuEntries(), 3, "the list as it is now")
	ns.Widgets.ClickMenu("Cherry")
	eq(store.value, "c", "picked by its name too")
	eq(dropdown:GetText(), "Cherry")
	store.value = "zz"
	dropdown:Refresh()
	eq(dropdown:GetText(), "zz", "a value it doesn't list shows as it is")
end)

test("widgets: a long menu scrolls, the picked entry in view", function()
	local w, ns = load()
	local list = {}
	for i = 1, 30 do
		list[i] = { i, "Entry " .. i }
	end
	local store = Store(25)
	local dropdown = ns.Widgets.Dropdown(Parent(w), { get = store.get, set = store.set, choices = list })
	dropdown:Click()
	local menu = w.env.TimmyUISettingsMenu
	eq(menu.h, 12 * 26 + 8, "twelve rows show")
	eq(menu.area.contentHeight, 30 * 26)
	ok(menu.area.offset > 0, "scrolled to the picked one")
	menu.area.scripts.OnMouseWheel(menu.area, 1)
	ok(menu.area.offset < (25 - 6) * 26, "the wheel scrolls it")
	ns.Widgets.CloseMenu()
	dropdown:Click()
	ns.Widgets.ClickMenu(3)
	eq(store.value, 3)
end)

test("widgets: buttons, plain and the accent one; dim while disabled", function()
	local w, ns = load()
	local plain = ns.Widgets.Button(Parent(w), "Reload UI", 160, 34)
	eq(plain:GetText(), "Reload UI")
	eq(plain.label:GetText(), "Reload UI", "the text is on its own font string")
	same(plain.label.textColor, { 1, 1, 1, 0.55 })
	w:Hover(plain)
	same(plain.label.textColor, { 1, 1, 1, 0.70 }, "brighter when pointed at")
	same(plain.edges[1].color, { 1, 1, 1, 0.45 })
	local primary = ns.Widgets.Button(Parent(w), "Close", 140, 34, true)
	same(primary.fill.color, { ACCENT[1], ACCENT[2], ACCENT[3], 0.85 }, "filled with the accent")
	primary:Disable()
	eq(primary.alpha, 0.4)
end)

test("widgets: a scroll area scrolls by the wheel within its content", function()
	local w, ns = load()
	local area = ns.Widgets.ScrollArea(Parent(w))
	area:SetSize(300, 200)
	area:SetContentHeight(500)
	eq(area.range, 300)
	ok(area.bar:IsShown(), "a bar when there is more than shows")
	eq(area.thumb.h, 80, "the thumb as tall as the share that shows")
	area.scripts.OnMouseWheel(area, -1)
	eq(area.offset, 60)
	eq(area:GetVerticalScroll(), 60)
	eq(area.thumb.points[1][5], -math.floor(120 * 60 / 300 + 0.5))
	for _ = 1, 10 do
		area.scripts.OnMouseWheel(area, -1)
	end
	eq(area.offset, 300, "not past the end")
	area:SetContentHeight(100)
	eq(area.offset, 0, "shorter content: back in range")
	ok(not area.bar:IsShown(), "no bar when it all shows")
end)

test("widgets: the help tooltip sizes itself to its text and goes with the pointer", function()
	local w, ns = load()
	local frame = Parent(w)
	frame:EnableMouse(true)
	ns.Widgets.Tooltip(frame, "Title", function()
		return "Body text"
	end)
	w:Hover(frame)
	local title, body, owner = ns.Widgets.TipShown()
	same({ title, body, owner }, { "Title", "Body text", frame })
	local tip = w.env.TimmyUISettingsTip
	eq(tip:GetFrameStrata(), "TOOLTIP")
	eq(tip.points[1][2], frame, "above what it is about")
	w:Hover(nil)
	ok(not tip:IsShown())
	ns.Widgets.ShowTip(frame, "Only a title")
	ok(not tip.body:IsShown(), "no body line without one")
end)

test("widgets: a text box's grey placeholder shows while it is empty; Escape cancels", function()
	local w, ns = load()
	local box = ns.Widgets.EditBox(Parent(w), 120, 26, "Type here")
	eq(box.Instructions:GetText(), "Type here")
	ok(box.Instructions:IsShown())
	w:Type(box, "abc")
	ok(not box.Instructions:IsShown(), "hidden behind what is typed")
	w:Type(box, "")
	ok(box.Instructions:IsShown(), "back when cleared")
	local committed = {}
	function box.OnCommit(self)
		committed[#committed + 1] = self.cancelled and "cancelled" or self:GetText()
		self.cancelled = nil
	end
	box:SetFocus()
	same(box.edges[1].color, { ACCENT[1], ACCENT[2], ACCENT[3], 1 }, "the accent edge while typing")
	w:Type(box, "kept")
	box.scripts.OnEnterPressed(box)
	box:SetFocus()
	box.scripts.OnEscapePressed(box)
	same(committed, { "kept", "cancelled" })
	same(box.edges[1].color, { 1, 1, 1, 0.14 })
end)
