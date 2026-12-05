-- The event lane: combat messages, timing, stacking, layout and the preview.

local function LineFor(ns, text)
	for _, child in ipairs(ns.Feed.Root().children) do
		if child.text and child.text.text == text and child:IsShown() then
			return child
		end
	end
end

test("+Combat when combat starts, -Combat when it ends", function()
	local w = load()
	w:EnterCombat()
	same(w:FeedTexts(), { "+Combat" })
	w:Advance(1)
	w:LeaveCombat()
	same(w:FeedTexts(), { "-Combat", "+Combat" }, "newest first")
end)

test("messages hold for the set time, fade, then leave", function()
	local w, ns = load()
	ns.Set("hold", 2)
	ns.Set("fade", 1)
	w:EnterCombat()
	local line = LineFor(ns, "+Combat")
	w:Advance(1.9)
	near(line.alpha, 1, "still fully visible")
	w:Advance(0.6)
	ok(line.alpha < 0.6 and line.alpha > 0.4, "fading (" .. line.alpha .. ")")
	w:Advance(0.6)
	same(w:FeedTexts(), {}, "gone")
	ok(not line:IsShown(), "line hidden")
end)

test("the same message twice restarts instead of stacking", function()
	local w = load()
	w:EnterCombat()
	w:LeaveCombat()
	w:Advance(2)
	w:EnterCombat()
	same(w:FeedTexts(), { "+Combat", "-Combat" })
	w:Advance(2)
	same(w:FeedTexts(), { "+Combat" }, "the older -Combat expired first")
end)

test("at most six lines; the oldest goes first", function()
	local w, ns = load()
	for i = 1, 8 do
		ns.Feed.Show({ text = "m" .. i, r = 1, g = 1, b = 1 })
	end
	same(w:FeedTexts(), { "m8", "m7", "m6", "m5", "m4", "m3" })
end)

test("disabled combat messages stay quiet", function()
	local w, ns = load()
	ns.UpdateRule(1, { enabled = false })
	w:EnterCombat()
	same(w:FeedTexts(), {})
	w:LeaveCombat()
	same(w:FeedTexts(), { "-Combat" })
end)

test("event lane grows up from the centre line, or down", function()
	local w, ns = load()
	w:EnterCombat()
	w:LeaveCombat()
	local newest, older = LineFor(ns, "-Combat"), LineFor(ns, "+Combat")
	local h = ns.Feed.LineHeight()
	eq(newest.points[1][1], "BOTTOM")
	eq(newest.points[1][3], "CENTER")
	eq(newest.points[1][5], 2, "newest nearest the line")
	eq(older.points[1][5], 2 + h, "older above it")
	ns.Set("grow", "DOWN")
	eq(newest.points[1][1], "TOP")
	eq(newest.points[1][5], -2)
	eq(older.points[1][5], -2 - h)
end)

test("buff messages show their icon left of the text when icons are on", function()
	local _, ns = load()
	ns.Feed.Show(ns.MessageFor({ event = "buffExpired", spells = { 1459 }, text = "" }))
	local line = LineFor(ns, "-Arcane Intellect")
	ok(line.icon:IsShown(), "icon shown")
	eq(line.icon.texture, 135932)
	eq(line.text.points[1][4], (20 + 4) / 2, "text shifted right to centre the pair")
	ns.Set("icons", false)
	ns.Feed.Show(ns.MessageFor({ event = "buffExpired", spells = { 1459 }, text = "" }))
	ok(not line.icon:IsShown(), "icon hidden")
	eq(line.text.points[1][4], 0)
end)

test("font size and outline go to the shared font", function()
	local w, ns = load()
	local font = w.fonts.TimmyUIFont
	eq(font.size, 20)
	eq(font.flags, "OUTLINE")
	ns.Set("fontSize", 30)
	ns.Set("outline", "NONE")
	eq(font.size, 30)
	eq(font.flags, "")
	eq(ns.Feed.LineHeight(), 41)
end)

test("Test shows every enabled message in its lane", function()
	local w, ns = load()
	ns.AddRule({ event = "buffGained", spells = { 10060 }, text = "PI'd!" })
	ns.AddRule({ event = "buffExpired", spells = { 1459 }, text = "" })
	ns.Feed.Test()
	same(w:FeedTexts(), { "+Combat", "-Combat", "-Arcane Intellect" })
	local found = false
	local function walk(obj)
		if obj.kind == "FontString" and obj.text == "PI'd!" and obj:IsVisible() then
			found = true
		end
		for _, child in ipairs(obj.children) do
			walk(child)
		end
	end
	walk(ns.Feed.Root())
	ok(found, "gained preview row shown")
	w:Advance(5)
	same(w:FeedTexts(), {}, "samples fade like real messages")
end)

test("Test without buff-gained messages shows a sample", function()
	local _, ns = load()
	ns.Feed.Test()
	local found = false
	local function walk(obj)
		if obj.kind == "FontString" and obj.text == "+Power Infusion" and obj:IsVisible() then
			found = true
		end
		for _, child in ipairs(obj.children) do
			walk(child)
		end
	end
	walk(ns.Feed.Root())
	ok(found, "sample gained row")
end)

test("position: anchored to the screen centre, reset puts it back", function()
	local w, ns = load()
	local root = ns.Feed.Root()
	eq(root.points[1][1], "CENTER")
	eq(root.points[1][2], w.UIParent)
	eq(root.points[1][5], -120)
	ns.Feed.Nudge(5, -10)
	eq(root.points[1][4], 5)
	eq(root.points[1][5], -130)
	ns.Feed.ResetPosition()
	eq(root.points[1][4], 0)
	eq(root.points[1][5], -120)
end)
