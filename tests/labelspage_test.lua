-- Flight Path > Labels: your own flight path labels.

-- Shows the tab and returns its rows.
local function Open(w, ns)
	OpenTab(w, "flightPath", "labels")
	return ns.LabelsPage.Rows()
end

local function RowFor(ns, name)
	for _, row in ipairs(ns.LabelsPage.Rows()) do
		if row.name == name then
			return row
		end
	end
end

local function Type(row, text)
	row.box:SetFocus()
	row.box:SetText(text)
	row.box:ClearFocus()
end

local function Texts(labels)
	local out = {}
	for i, label in ipairs(labels) do
		out[i] = label.text
	end
	return out
end

local function Listed(rows)
	local out, count = {}, {}
	for _, row in ipairs(rows) do
		local key = row.name or ("# " .. row.header)
		out[#out + 1] = key
		count[key] = (count[key] or 0) + 1
	end
	return out, count
end

local function IndexOf(list, value)
	for i, v in ipairs(list) do
		if v == value then
			return i
		end
	end
end

test("labels page: a Flight Path tab, your faction's flight points by continent and zone", function()
	local w, ns = load()
	local listed, count = Listed(Open(w, ns))
	same({ ns.Window.Current() }, { "flightPath", "labels" })
	eq(ns.LabelsPage.Rows()[1].title:GetText(), "EASTERN KINGDOMS", "a section title")
	eq(listed[1], "# Eastern Kingdoms")
	eq(listed[2], "Refuge Pointe, Arathi", "zones in order: Arathi first")
	ok(IndexOf(listed, "# Kalimdor") > IndexOf(listed, "Stormwind, Elwynn"), "then Kalimdor")
	ok(IndexOf(listed, "Ratchet, The Barrens"), "neutral flight points too")
	ok(not IndexOf(listed, "Orgrimmar, Durotar"), "not the other faction's")
	eq(count["Booty Bay, Stranglethorn"], 1, "each place once")
	eq(listed[#listed], "Dun Baldar, Alterac Valley", "battlegrounds under Other")
end)

test("labels page: a Horde character sees Horde flight points", function()
	local w, ns = load()
	w.faction = "Horde"
	local listed = Listed(Open(w, ns))
	ok(IndexOf(listed, "Orgrimmar, Durotar"))
	ok(not IndexOf(listed, "Stormwind, Elwynn"))
end)

test("labels page: the default in gray; your label typed over it changes the map", function()
	local w, ns = load()
	Open(w, ns)
	local row = RowFor(ns, "Menethil Harbor, Wetlands")
	eq(row.box.Instructions.text, "WL", "the default")
	ok(row.box.Instructions:IsShown())
	w:OpenTaxi({ { "Stormwind, Elwynn", "CURRENT" }, { "Menethil Harbor, Wetlands" } })
	Type(row, "MH")
	eq(ns.db.flightLabelNames["Menethil Harbor, Wetlands"], "MH")
	ok(not row.box.Instructions:IsShown(), "the gray default hides behind your label")
	same(Texts(w:LabelsOn(w.env.TaxiFrame)), { "SW", "MH" }, "the open map at once")
	Type(row, "")
	eq(ns.db.flightLabelNames["Menethil Harbor, Wetlands"], nil, "cleared: the default again")
	same(Texts(w:LabelsOn(w.env.TaxiFrame)), { "SW", "WL" })
end)

test("labels page: Escape keeps the label you had", function()
	local w, ns = load()
	Open(w, ns)
	local row = RowFor(ns, "Gadgetzan, Tanaris")
	Type(row, "GZ")
	row.box:SetFocus()
	row.box:SetText("XYZ")
	row.box.scripts.OnEscapePressed(row.box)
	eq(ns.db.flightLabelNames["Gadgetzan, Tanaris"], "GZ")
	eq(row.box:GetText(), "GZ")
end)

test("your own labels: trimmed, no escape codes, at most 6 letters", function()
	local _, ns = load()
	local C = ns.CleanFlightLabel
	eq(C("  sw  "), "sw", "as typed, trimmed")
	eq(C("S|W"), "SW")
	eq(C("STORMWIND"), "STORMW")
	eq(C("Grünwald"), "Grünwa", "letters, not bytes")
	eq(C("   "), nil)
	eq(C(5), nil)
end)

test("your own labels and the defaults follow the flight point's ID, whatever the language", function()
	local w, ns = load()
	w:OpenTaxi({
		{ "Hurlevent, Elwynn", "CURRENT", id = 2 },
		{ "Baie-du-Butin, Strangleronce", nil, id = 19 },
	})
	same(Texts(w:LabelsOn(w.env.TaxiFrame)), { "SW", "BB" })
	ns.SetFlightLabel("Booty Bay, Stranglethorn", "BOOT")
	same(Texts(w:LabelsOn(w.env.TaxiFrame)), { "SW", "BOOT" })
	w:OpenFlightMap({ { "Baie-du-Butin, Strangleronce", "current", id = 18 } })
	w:Advance(0.05)
	same(Texts(w:LabelsOn(w.env.FlightMapFrame)), { "BOOT" }, "the Horde Booty Bay too: one place")
end)

test("labels page: Reset all labels goes back to the defaults", function()
	local w, ns = load()
	Open(w, ns)
	ns.SetFlightLabel("Stormwind, Elwynn", "STW")
	ns.SetFlightLabel("Ironforge, Dun Morogh", "IRON")
	eq(RowFor(ns, "Stormwind, Elwynn").box:GetText(), "STW", "the page shows labels set elsewhere")
	local reset = ns.LabelsPage.Page().reset
	eq(reset:GetText(), "Reset all labels")
	reset:Click()
	eq(next(ns.db.flightLabelNames), nil)
	eq(RowFor(ns, "Stormwind, Elwynn").box:GetText(), "")
end)

test("your own labels: saved ones are checked as the addon loads", function()
	local _, ns = load(nil, {
		flightLabelNames = {
			["Stormwind, Elwynn"] = "  STW ",
			["Ironforge, Dun Morogh"] = 5,
			["Darkshire, Duskwood"] = "",
			[3] = "X",
		},
	})
	local names = {}
	for name, label in pairs(ns.db.flightLabelNames) do
		names[#names + 1] = name .. "=" .. label
	end
	same(names, { "Stormwind, Elwynn=STW" })
end)

test("labels page: the Flight Path page's Customize opens the tab", function()
	local w, ns = load()
	PageButton(w, "flightPath", "Customize"):Click()
	same({ ns.Window.Current() }, { "flightPath", "labels" })
	ok(ns.LabelsPage.Page():IsVisible())
	ns.LabelsPage.Open()
	same({ ns.Window.Current() }, { "flightPath", "labels" }, "LabelsPage.Open too")
end)
