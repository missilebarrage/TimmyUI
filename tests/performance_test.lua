-- Performance: the memory each installed addon uses, highest first.

local function Addons()
	return {
		{ name = "TimmyUI", title = "Grey Tools", loaded = true, kb = 1500 },
		{
			name = "BigBars",
			title = "|cff33ff99Big|r Bars |TInterface\\Icons\\Spell_Nature_Lightning:0|t",
			notes = "Action bars.",
			loaded = true,
			kb = 48000,
		},
		{ name = "TinyTweak", title = "Tiny Tweak", loaded = true, kb = 12.4 },
		{ name = "OldThing", title = "Old Thing", loaded = false, reason = "INTERFACE_VERSION" },
		{ name = "Archive", title = "Archive", loaded = false, reason = "DISABLED" },
		{ name = "Planner", title = "Planner", loaded = false, reason = "DEMAND_LOADED" },
		{ name = "Mystery", title = "Mystery", loaded = false, reason = "SOMETHING_NEW" },
	}
end

local function Page(w)
	OpenTab(w, "performance")
	return w.ns.Performance.Page()
end

-- The list as shown: "title = memory" for each row on the page.
local function Shown(ns)
	local out = {}
	for _, row in ipairs(ns.Performance.Rows()) do
		if row:IsShown() then
			out[#out + 1] = row.name:GetText() .. " = " .. row.memory:GetText()
		end
	end
	return out
end

local function Button(page, text)
	for _, child in ipairs(page.children) do
		if child.text == text then
			return child
		end
	end
end

test("performance: every installed addon, loaded ones by memory, highest first", function()
	local w, ns = load({ addons = Addons() })
	Page(w)
	same(Shown(ns), {
		"Big Bars = 46.9 MB",
		"Grey Tools = 1.5 MB",
		"Tiny Tweak = 12 KB",
		"Archive = Disabled",
		"Mystery = Not loaded",
		"Old Thing = Out of date",
		"Planner = Only loadable on demand",
	}, "then the others by title, saying why in the game's words")
	eq(ns.Performance.Summary(), "3 addons loaded, 48.4 MB in all")
	eq(ns.Performance.Rows()[4].name.textColor[1], 0.5, "not loaded: gray")
end)

test("performance: counts when the page opens and every 15 seconds while it stays open", function()
	local w, ns = load({ addons = Addons() })
	eq(w.memoryScans, 0, "nothing counted before the page opens")
	local page = Page(w)
	eq(w.memoryScans, 1)
	w:Advance(14.9)
	eq(w.memoryScans, 1, "not yet")
	w.addons[3].kb = 60000
	w:Advance(0.2)
	eq(w.memoryScans, 2)
	eq(Shown(ns)[1], "Tiny Tweak = 58.6 MB", "the list follows")
	page:Hide()
	w:Advance(60)
	eq(w.memoryScans, 2, "closed: no counting")
	page:Show()
	eq(w.memoryScans, 3, "an old count: counted again on opening")
	page:Hide()
	w:Advance(5)
	page:Show()
	eq(w.memoryScans, 3, "a count 5 seconds old is reused")
	w:Advance(10.1)
	eq(w.memoryScans, 4, "15 seconds after the last count")
	w:Advance(15.1)
	eq(w.memoryScans, 5, "one timer, not two")
end)

test("performance: Refresh counts at once", function()
	local w, ns = load({ addons = Addons() })
	local page = Page(w)
	w.addons[1].kb = 99999
	Button(page, "Refresh"):Click()
	eq(w.memoryScans, 2)
	eq(Shown(ns)[1], "Grey Tools = 97.7 MB")
	w:Advance(14.9)
	eq(w.memoryScans, 2, "the next count is 15 seconds after Refresh")
	w:Advance(0.2)
	eq(w.memoryScans, 3)
end)

test("performance: plain titles, bars to scale, the folder and notes on hover", function()
	local w, ns = load({ addons = Addons() })
	Page(w)
	local rows = ns.Performance.Rows()
	eq(rows[1].name:GetText(), "Big Bars", "colours and the icon left out")
	eq(rows[1].bar.w, 850, "the biggest spans the list")
	near(rows[2].bar.w, 1500 / 48000 * 850, "TimmyUI's next to it")
	ok(not rows[4].bar:IsShown(), "no bar for an addon that isn't loaded")
	w.tooltip = {}
	rows[1].scripts.OnEnter(rows[1])
	same(w.tooltip[2], { "SetText", "Big Bars" })
	same(w.tooltip[3], { "AddLine", "BigBars", 0.6, 0.6, 0.6 }, "its folder")
	same(w.tooltip[4], { "AddLine", "Action bars.", 1, 1, 1, true })
end)

test("performance: a page of its own, the last one under Interface", function()
	local w, ns = load()
	local group = ns.SettingsPages.GROUPS[#ns.SettingsPages.GROUPS]
	eq(group.name, "Interface")
	eq(group.pages[#group.pages], "performance")
	Page(w)
	eq(#ns.Window.Tabs(), 0, "no tabs: the page is the list")
	eq(ns.Performance.Summary(), "1 addon loaded, 1.5 MB in all")
	OpenTab(w, "alerts")
	eq(#ns.Window.Tabs(), 2, "Alerts has two")
	w.memoryScans = 0
	w:Advance(30)
	eq(w.memoryScans, 0, "another page: no counting")
end)
