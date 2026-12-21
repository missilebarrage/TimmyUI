-- Loot > Show loot rolls: a row per item with its choice counts, then its winner; click a row for
-- who rolled what.

local PARTY = { { "Tim", "MAGE", true }, { "Grakkar", "WARRIOR" }, { "Velyndra", "PRIEST" } }

local function Icon(state)
	return "|A:lootroll-icon-" .. state .. ":14:14:0:0|a"
end

local NEED, GREED, PASS = Icon("need"), Icon("greed"), Icon("pass")

local function Name(name, hex)
	return "|cff" .. hex .. name .. "|r"
end

local TIM = Name("Tim", "3fc7eb")
local GRAKKAR = Name("Grakkar", "c69b6d")
local VELYNDRA = Name("Velyndra", "ffffff")
local TICK = "|A:lootroll-icon-checkmark:14:16:0:0|a "
local H = 16 -- line height at the default text size (14)

local function Gold(n)
	return "|cffffd200" .. n .. "|r"
end

local function Gray(text)
	return "|cff9d9d9d" .. text .. "|r"
end

local function ItemName(id, name)
	return ("|T%d:14:14:0:0:64:64:5:59:5:59|t "):format(100000 + id) .. World.ItemLink(id, name)
end

local function SampleName(id, name)
	return ("|T%d:14:14:0:0:64:64:5:59:5:59|t "):format(100000 + id) .. "|cff0070dd[" .. name .. "]|r"
end

local function Lines(entry)
	local out = {}
	for i, line in ipairs(entry.lines) do
		out[i] = line[1] .. " | " .. line[2]
	end
	return out
end

local function MoverBox(ns)
	for _, child in ipairs(ns.LootRolls.Frame().children) do
		if child.spec then
			return child
		end
	end
end

local function Row(ns, i)
	return ns.LootRolls.Shown()[i].frame
end

-- A click on row `i` (the cursor doesn't move).
local function Click(ns, i, button)
	local row = Row(ns, i)
	row.scripts.OnMouseDown(row, button or "LeftButton")
	row.scripts.OnMouseUp(row, button or "LeftButton")
end

local function Rolled(w)
	w:Drop(7, 1, 5191, "Cruel Barb", PARTY)
	w:Choose(7, 1, "Tim", "NeedMainSpec", 87)
	w:Choose(7, 1, "Grakkar", "Greed", 45)
	w:Choose(7, 1, "Velyndra", "Pass")
end

test("loot rolls: on by default, rows closed, growing down; a page of their own", function()
	local w, ns = load()
	eq(ns.db.lootRolls, true)
	eq(ns.db.lootDetails, false)
	eq(ns.db.lootGrow, "DOWN")
	eq(ns.db.lootHide, 20)
	eq(Option(w, "loot", "lootRolls").kind, "toggle")
	eq(Option(w, "loot", "lootDetails").kind, "toggle")
	local grow = Option(w, "loot", "lootGrow")
	eq(grow.kind, "dropdown")
	local choices = grow:Choices()
	eq(#choices, 2)
	eq(choices[1][2], "Grows down")
	eq(choices[2][2], "Grows up")
	eq(grow:GetText(), "Grows down")
	grow:Click()
	ns.Widgets.ClickMenu("UP")
	eq(ns.db.lootGrow, "UP", "picked from its menu")
	eq(grow:GetText(), "Grows up")
	ns.Set("lootGrow", "DOWN")
	local slider = Option(w, "loot", "lootHide")
	eq(slider.kind, "slider")
	eq(slider.min, 5)
	eq(slider.max, 120)
	eq(slider:Format(20), "20 s")
	ok(PageButton(w, "loot", "Move") and PageButton(w, "loot", "Reset") and PageButton(w, "loot", "Test"))
	ok(not ns.LootRolls.Panel():IsShown(), "nothing to show yet")
	ok(not ns.Set("lootGrow", "LEFT"), "only up or down")
end)

test("loot rolls: a row per item with how many picked each choice, then who won it", function()
	local w, ns = load()
	w:Drop(7, 1, 5191, "Cruel Barb", PARTY)
	local shown = ns.LootRolls.Shown()
	eq(#shown, 1)
	eq(shown[1].name, ItemName(5191, "Cruel Barb"), "icon and link")
	eq(shown[1].result, Gray("..."), "nobody has chosen yet")
	same(Lines(shown[1]), {}, "closed")
	ok(ns.LootRolls.Panel():IsVisible())
	w:Choose(7, 1, "Grakkar", "Greed")
	w:Choose(7, 1, "Velyndra", "Greed")
	w:Choose(7, 1, "Tim", "NeedMainSpec")
	eq(ns.LootRolls.Shown()[1].result, "1x" .. NEED .. " 2x" .. GREED)
	w:Choose(7, 1, "Velyndra", "Pass")
	w:Choose(7, 1, "Tim", "NeedMainSpec", 87)
	w:Choose(7, 1, "Grakkar", "Greed", 45)
	eq(ns.LootRolls.Shown()[1].result, "1x" .. NEED .. " 1x" .. GREED .. " 1x" .. PASS, "all rolled")
	eq(ns.LootRolls.Shown()[1].winner, nil, "no winner yet")
	w:EndRoll(7, 1, "Tim")
	eq(ns.LootRolls.Shown()[1].winner, TICK .. TIM, "over: a check and the winner's name")
	eq(ns.LootRolls.Shown()[1].result, "1x" .. NEED .. " 1x" .. GREED .. " 1x" .. PASS, "the counts stay")
	same(Lines(ns.LootRolls.Shown()[1]), {}, "still one row")
end)

test("loot rolls: clicking a row opens who rolled what; clicking again closes it", function()
	local w, ns = load()
	w:Drop(7, 1, 5191, "Cruel Barb", PARTY)
	w:Choose(7, 1, "Grakkar", "Greed", 45)
	ok(Row(ns, 1):IsMouseEnabled(), "rows take the mouse")
	Click(ns, 1)
	same(Lines(ns.LootRolls.Shown()[1]), {
		GREED .. " " .. GRAKKAR .. " | 45",
		Gray("Waiting: Tim, Velyndra") .. " | ",
	}, "who chose what so far, and who is still choosing")
	w:Choose(7, 1, "Tim", "NeedMainSpec", 87)
	w:Choose(7, 1, "Velyndra", "Pass")
	w:EndRoll(7, 1, "Tim")
	same(Lines(ns.LootRolls.Shown()[1]), {
		NEED .. " " .. TIM .. " | " .. TICK .. Gold(87),
		GREED .. " " .. GRAKKAR .. " | 45",
		PASS .. " " .. VELYNDRA .. " | ",
	}, "best first, the winner ticked; stays open as it updates")
	Click(ns, 1)
	same(Lines(ns.LootRolls.Shown()[1]), {}, "closed")
end)

test("loot rolls: a drag or a right-click doesn't open a row", function()
	local w, ns = load()
	Rolled(w)
	local row = Row(ns, 1)
	row.scripts.OnMouseDown(row, "LeftButton")
	w.cursor = { 540, 380 }
	row.scripts.OnMouseUp(row, "LeftButton")
	same(Lines(ns.LootRolls.Shown()[1]), {}, "the cursor moved: a drag, not a click")
	Click(ns, 1, "RightButton")
	same(Lines(ns.LootRolls.Shown()[1]), {}, "left button only")
	w.shift = true
	Click(ns, 1)
	eq(#ns.LootRolls.Shown()[1].lines, 3, "a click with Shift held opens it too")
end)

test("loot rolls: Show all rolls opens every row; a click still closes one", function()
	local w, ns = load(nil, { lootDetails = true })
	Rolled(w)
	eq(#ns.LootRolls.Shown()[1].lines, 3, "open from the start")
	Click(ns, 1)
	eq(#ns.LootRolls.Shown()[1].lines, 0, "closed by hand")
	w:Drop(7, 2, 5193, "Cape of the Brotherhood", PARTY)
	eq(#ns.LootRolls.Shown()[2].lines, 1, "the next one opens (who is choosing)")
	ns.Set("lootDetails", false)
	eq(#ns.LootRolls.Shown()[2].lines, 0, "switching it off closes rows not set by hand")
	ns.Set("lootDetails", true)
	eq(#ns.LootRolls.Shown()[1].lines, 0, "the one closed by hand stays closed")
	eq(#ns.LootRolls.Shown()[2].lines, 1)
end)

test("loot rolls: a row leaves 20 seconds after its roll ends, its last second fading", function()
	local w, ns = load()
	Rolled(w)
	w:Advance(40)
	eq(#ns.LootRolls.Shown(), 1, "stays while the roll is on")
	w:EndRoll(7, 1, "Tim")
	w:Advance(18.9)
	near(ns.LootRolls.Shown()[1].alpha, 1, "fully shown", 0.01)
	w:Advance(0.6)
	local alpha = ns.LootRolls.Shown()[1].alpha
	ok(alpha > 0.3 and alpha < 0.7, "fading in its last second (" .. alpha .. ")")
	w:Advance(0.6)
	eq(#ns.LootRolls.Shown(), 0, "gone")
	ok(not ns.LootRolls.Panel():IsShown(), "the panel hides when empty")
end)

test("loot rolls: everyone passed", function()
	local w, ns = load()
	w:Drop(7, 2, 5193, "Cape of the Brotherhood", PARTY)
	for _, p in ipairs(PARTY) do
		w:Choose(7, 2, p[1], "Pass")
	end
	w:EndRoll(7, 2)
	eq(ns.LootRolls.Shown()[1].result, "3x" .. PASS)
	w:Advance(20.1)
	eq(#ns.LootRolls.Shown(), 0)
end)

test("loot rolls: how long an ended roll stays is a setting", function()
	local w, ns = load(nil, { lootHide = 5 })
	Rolled(w)
	w:EndRoll(7, 1, "Tim")
	w:Advance(4.5)
	eq(#ns.LootRolls.Shown(), 1)
	w:Advance(0.6)
	eq(#ns.LootRolls.Shown(), 0)
	ns.Set("lootHide", 2)
	eq(ns.db.lootHide, 5, "at least 5 seconds")
end)

test("loot rolls: growing down, new rows go below and an opened row pushes the rest down", function()
	local w, ns = load()
	Rolled(w)
	w:Advance(10)
	w:Drop(7, 2, 5193, "Cape of the Brotherhood", PARTY)
	local panel = ns.LootRolls.Panel()
	eq(panel.points[1][1], "TOP", "hangs from its position")
	local shown = ns.LootRolls.Shown()
	eq(shown[1].name, ItemName(5191, "Cruel Barb"))
	eq(shown[2].name, ItemName(5193, "Cape of the Brotherhood"))
	eq(shown[1].frame.points[1][1], "TOPLEFT")
	eq(shown[1].y, 0)
	eq(shown[2].y, -(H + 2), "one row below")
	Click(ns, 1)
	eq(ns.LootRolls.Shown()[2].y, -(4 * H + 2), "below the opened row's lines")
	eq(panel:GetHeight(), 4 * H + 2 + H, "the panel fits its rows")
	w:EndRoll(7, 1, "Tim")
	w:Advance(20.1)
	shown = ns.LootRolls.Shown()
	eq(#shown, 1)
	eq(shown[1].name, ItemName(5193, "Cape of the Brotherhood"))
	eq(shown[1].y, 0, "moved up to the top")
end)

test("loot rolls: growing up, new rows go above and an opened row pushes the rest up", function()
	local w, ns = load(nil, { lootGrow = "UP" })
	Rolled(w)
	w:Drop(7, 2, 5193, "Cape of the Brotherhood", PARTY)
	local panel = ns.LootRolls.Panel()
	eq(panel.points[1][1], "BOTTOM", "rises from its position")
	local shown = ns.LootRolls.Shown()
	eq(shown[1].name, ItemName(5191, "Cruel Barb"), "the first item at the bottom")
	eq(shown[1].frame.points[1][1], "BOTTOMLEFT")
	eq(shown[1].y, 0)
	eq(shown[2].y, H + 2, "the next one above it")
	Click(ns, 1)
	eq(#ns.LootRolls.Shown()[1].lines, 3, "its lines under its row")
	eq(ns.LootRolls.Shown()[2].y, 4 * H + 2, "above the opened row")
	ns.Set("lootGrow", "DOWN")
	eq(panel.points[1][1], "TOP", "switches at once")
	eq(ns.LootRolls.Shown()[2].y, -(4 * H + 2))
end)

test("loot rolls: hovering a row shows the item's tooltip with what a click does", function()
	local w, ns = load()
	Rolled(w)
	local row = Row(ns, 1)
	row.scripts.OnEnter(row)
	local calls = {}
	for _, call in ipairs(w.tooltip) do
		calls[#calls + 1] = call[1]
	end
	same(calls, { "SetOwner", "SetHyperlink", "AddLine", "Show" })
	eq(w.tooltip[2][2], World.ItemLink(5191, "Cruel Barb"))
	ok(w.tooltip[3][2]:find("Click", 1, true), "the hint")
	eq(w.tooltip[1][3], "ANCHOR_LEFT", "towards the middle: the panel is right of it")
	row.scripts.OnLeave(row)
	eq(w.tooltip[#w.tooltip][1], "Hide")
	ns.Set("lootX", -1300)
	w.tooltip = {}
	row.scripts.OnEnter(row)
	eq(w.tooltip[1][3], "ANCHOR_RIGHT", "a panel on the left opens its tooltips to the right")
end)

test("loot rolls: Shift-drag moves the panel; letting go of Shift ends the drag", function()
	local w, ns = load()
	local frame = ns.LootRolls.Frame()
	eq(frame.points[1][4], 360)
	eq(frame.points[1][5], 120, "default right of the middle")
	Rolled(w)
	local row = Row(ns, 1)
	row.scripts.OnDragStart(row)
	ok(not frame.moving, "no drag without Shift")
	w:Shift(true)
	row.scripts.OnMouseDown(row, "LeftButton")
	row.scripts.OnDragStart(row)
	ok(frame.moving, "dragging")
	frame.center = { 960 + 420, 540 + 60 }
	row.scripts.OnDragStop(row)
	row.scripts.OnMouseUp(row, "LeftButton")
	eq(ns.db.lootX, 420)
	eq(ns.db.lootY, 60)
	eq(frame.points[1][4], 420, "anchored where it was dropped")
	same(Lines(ns.LootRolls.Shown()[1]), {}, "a drag doesn't open the row")
	row.scripts.OnDragStart(row)
	frame.center = { 960 + 100, 540 - 20 }
	w:Shift(false)
	ok(not frame.moving)
	eq(ns.db.lootX, 100)
	eq(ns.db.lootY, -20)
	PageButton(w, "loot", "Reset"):Click()
	eq(ns.db.lootX, 360)
	eq(ns.db.lootY, 120)
end)

test("loot rolls: switched off, nothing shows and the panel empties", function()
	local w, ns = load()
	Rolled(w)
	ns.Set("lootRolls", false)
	eq(#ns.LootRolls.Shown(), 0, "emptied")
	ok(not ns.LootRolls.Frame():IsShown())
	w:Drop(7, 2, 5193, "Cape of the Brotherhood", PARTY)
	ns.LootRolls.Test()
	eq(#ns.LootRolls.Shown(), 0, "nothing while off")
	ns.Set("lootRolls", true)
	w:Choose(7, 2, "Tim", "Greed", 3)
	eq(#ns.LootRolls.Shown(), 1, "back on with the next update")
end)

test("loot rolls: Test and /grey test show two samples, the second open, that leave like real ones", function()
	local w, ns = load()
	PageButton(w, "loot", "Test"):Click()
	local shown = ns.LootRolls.Shown()
	eq(#shown, 2)
	eq(shown[1].name, SampleName(5191, "Cruel Barb"))
	eq(shown[1].winner, TICK .. TIM, "won")
	eq(shown[1].result, "1x" .. NEED .. " 1x" .. GREED .. " 1x" .. PASS)
	same(Lines(shown[1]), {})
	eq(shown[2].name, SampleName(5193, "Cape of the Brotherhood"))
	eq(shown[2].winner, TICK .. GRAKKAR)
	eq(shown[2].result, "2x" .. GREED .. " 1x" .. PASS)
	same(Lines(shown[2]), {
		GREED .. " " .. GRAKKAR .. " | " .. TICK .. Gold(72),
		GREED .. " " .. TIM .. " | 30",
		PASS .. " " .. VELYNDRA .. " | ",
	})
	w:Slash("test")
	eq(#ns.LootRolls.Shown(), 2, "the samples once each")
	w:Advance(20.1)
	eq(#ns.LootRolls.Shown(), 0)
end)

test("loot rolls: a roll that never ends leaves after five minutes without news", function()
	local w, ns = load()
	w:Drop(7, 1, 5191, "Cruel Barb", PARTY)
	w:Advance(200)
	w:Choose(7, 1, "Tim", "Greed", 8)
	w:Advance(250)
	eq(#ns.LootRolls.Shown(), 1, "news 250 s ago")
	w:Advance(60)
	eq(#ns.LootRolls.Shown(), 0)
end)

test("loot rolls: the winner is ticked even when only the drop names them", function()
	local w, ns = load(nil, { lootDetails = true })
	local drop = w:Drop(7, 1, 5191, "Cruel Barb", PARTY)
	w:Choose(7, 1, "Tim", "Greed", 30)
	w:Choose(7, 1, "Grakkar", "Greed", 72)
	drop.winner = { playerName = "Grakkar" }
	w:Fire("LOOT_HISTORY_UPDATE_DROP", 7, 1)
	eq(ns.LootRolls.Shown()[1].lines[1][2], TICK .. Gold(72))
	eq(ns.LootRolls.Shown()[1].winner, TICK .. GRAKKAR, "and on the row")
end)

test("loot rolls: the row's winner without their realm, from the drop alone, or none", function()
	local w, ns = load()
	w:Drop(7, 1, 5191, "Cruel Barb", { { "Tim", "MAGE", true }, { "Grakkar-Stormrage", "WARRIOR" } })
	w:Choose(7, 1, "Tim", "Greed", 30)
	w:Choose(7, 1, "Grakkar-Stormrage", "Greed", 72)
	w:EndRoll(7, 1, "Grakkar-Stormrage")
	eq(ns.LootRolls.Shown()[1].winner, TICK .. GRAKKAR, "the realm left out")
	local cape = w:Drop(7, 2, 5193, "Cape of the Brotherhood", PARTY)
	cape.winner = { playerName = "Velyndra", playerClass = "PRIEST" }
	w:Fire("LOOT_HISTORY_UPDATE_DROP", 7, 2)
	eq(ns.LootRolls.Shown()[2].winner, TICK .. VELYNDRA, "only the drop names them: ticked all the same")
	local barb = w:Drop(7, 3, 5004, "Item 4", PARTY)
	w:Choose(7, 3, "Tim", "Greed", 5)
	barb.winner = { playerName = World.SECRET }
	w:Fire("LOOT_HISTORY_UPDATE_DROP", 7, 3)
	eq(ns.LootRolls.Shown()[3].winner, nil, "a hidden name: no winner shown")
	eq(ns.LootRolls.Shown()[3].result, "1x" .. GREED, "the counts as ever")
	eq(#w.errors, 0)
end)

test("loot rolls: 340 pixels wide by default; the item makes room for the winner", function()
	local w, ns = load()
	Rolled(w)
	local row = Row(ns, 1)
	eq(row.w, 340, "room for an item, its winner and its counts")
	eq(ns.LootRolls.Panel().w, 340)
	local _, rel = row.name:GetPoint(2)
	eq(rel, row.result, "while rolling, the item reaches the counts")
	w:EndRoll(7, 1, "Tim")
	_, rel = row.name:GetPoint(2)
	eq(rel, row.winner, "then the winner")
	_, rel = row.winner:GetPoint(1)
	eq(rel, row.result, "who stands just left of the counts")
end)

test("loot rolls: hidden values are left out", function()
	local w, ns = load()
	local drop = w:Drop(7, 1, 5191, "Cruel Barb", PARTY)
	drop.rollInfos[2].playerName = World.SECRET
	drop.rollInfos[2].state = World.ROLL_STATE.Greed
	w:Choose(7, 1, "Tim", "Greed", 8)
	Click(ns, 1)
	same(Lines(ns.LootRolls.Shown()[1]), {
		GREED .. " " .. TIM .. " | 8",
		Gray("Waiting: Velyndra") .. " | ",
	})
	w.drops["7:3"] = { itemHyperlink = World.SECRET, rollInfos = {}, allPassed = false }
	w:Fire("LOOT_HISTORY_UPDATE_DROP", 7, 3)
	eq(#ns.LootRolls.Shown(), 1, "an item without a readable link isn't shown")
	drop.itemHyperlink = World.SECRET
	w:Choose(7, 1, "Tim", "Greed", 9)
	eq(ns.LootRolls.Shown()[1].lines[1][2], "8", "an unreadable update changes nothing")
	w:Fire("LOOT_HISTORY_UPDATE_DROP", World.SECRET, 1)
	eq(#w.errors, 0)
end)

test("loot rolls: at most eight rows, the oldest ended one goes first", function()
	local w, ns = load()
	for i = 1, 8 do
		w:Drop(7, i, 5000 + i, "Item " .. i, PARTY)
	end
	w:EndRoll(7, 3, "Tim")
	w:Drop(7, 9, 5009, "Item 9", PARTY)
	local shown = ns.LootRolls.Shown()
	eq(#shown, 8)
	eq(shown[3].name, ItemName(5004, "Item 4"), "item 3 (ended) made room")
	eq(shown[8].name, ItemName(5009, "Item 9"))
	w:Drop(7, 10, 5010, "Item 10", PARTY)
	eq(ns.LootRolls.Shown()[1].name, ItemName(5002, "Item 2"), "then the oldest")
end)

test("loot rolls: a mover box in Edit Mode while the panel is on, following the direction", function()
	local w, ns = load()
	local box = MoverBox(ns)
	ok(box, "box")
	ok(not box:IsShown())
	w:Trigger("EditMode.Enter")
	ok(box:IsShown(), "shows in Edit Mode")
	eq(box.label.text, "Loot Rolls")
	eq(box.samples[1].block.name.text, SampleName(5191, "Cruel Barb"))
	eq(box.h, 24 + 4 + H + 2 + 4 * H + 8, "room for the dice button and the samples: one closed, one open")
	eq(box.points[1][1], "TOP")
	eq(box.samples[1].block.points[1][5], -28, "the samples under the dice, as on the panel")
	ns.Set("lootHistoryButton", false)
	eq(box.h, H + 2 + 4 * H + 8, "no room for a dice that's off")
	eq(box.samples[1].block.points[1][5], 0)
	ns.Set("lootHistoryButton", true)
	ok(not box.samples[1].block:IsMouseEnabled(), "the box itself is what you drag")
	ns.Set("lootGrow", "UP")
	eq(box.points[1][1], "BOTTOM", "rises from the position when growing up")
	eq(box.samples[1].block.points[1][1], "BOTTOMLEFT")
	box.scripts.OnDragStart(box)
	ns.LootRolls.Frame().center = { 960 - 300, 540 + 10 }
	box.scripts.OnDragStop(box)
	eq(ns.db.lootX, -300)
	eq(ns.db.lootY, 10)
	ns.Set("lootRolls", false)
	ok(not box:IsVisible(), "not while off")
	w:Trigger("EditMode.Exit")
	eq(#w.errors, 0)
end)

test("loot rolls: the text size is a setting; rows and icons follow at once, the width stays", function()
	local w, ns = load()
	eq(ns.db.lootTextSize, 14, "a bit bigger than it was (12)")
	local slider = Option(w, "loot", "lootTextSize")
	eq(slider.kind, "slider")
	eq(slider.min, 10)
	eq(slider.max, 20)
	Rolled(w)
	w:Drop(7, 2, 5193, "Cape of the Brotherhood", PARTY)
	Click(ns, 1)
	local font = w.fonts.TimmyUILootFont
	eq(font.size, 14)
	ns.Set("lootTextSize", 18)
	eq(font.size, 18, "the font")
	local shown = ns.LootRolls.Shown()
	eq(
		shown[1].result,
		"1x|A:lootroll-icon-need:18:18:0:0|a 1x|A:lootroll-icon-greed:18:18:0:0|a 1x|A:lootroll-icon-pass:18:18:0:0|a",
		"the icons"
	)
	eq(shown[1].frame.h, 4 * 20, "its lines 20 pixels tall")
	eq(shown[2].y, -(4 * 20 + 2), "the next row below them")
	eq(shown[1].frame.w, 340, "as wide as before: the width has its own setting")
	eq(ns.LootRolls.Panel().w, 340)
	ok(not ns.Set("lootTextSize", 30) or ns.db.lootTextSize == 20, "at most 20")
end)

test("loot rolls: the width is a setting (200-600 pixels); rows, the panel and the mover follow", function()
	local w, ns = load()
	eq(ns.db.lootWidth, 340)
	local slider = Option(w, "loot", "lootWidth")
	eq(slider.kind, "slider")
	eq(slider.min, 200)
	eq(slider.max, 600)
	eq(slider:Format(340), "340 px")
	Rolled(w)
	Click(ns, 1)
	ns.Set("lootWidth", 420)
	local shown = ns.LootRolls.Shown()
	eq(shown[1].frame.w, 420, "the row, at once")
	eq(ns.LootRolls.Panel().w, 420, "the panel")
	eq(ns.LootRolls.Frame().w, 420, "its anchor")
	eq(#shown[1].lines, 3, "still open")
	w:Trigger("EditMode.Enter")
	eq(MoverBox(ns).w, 428, "the mover box")
	ns.Set("lootWidth", 345)
	eq(ns.db.lootWidth, 350, "in steps of 10")
	ns.Set("lootWidth", 5000)
	eq(ns.db.lootWidth, 600, "at most 600")
	ns.Set("lootWidth", 50)
	eq(ns.db.lootWidth, 200, "at least 200")
	w:Trigger("EditMode.Exit")
	eq(#w.errors, 0)
end)
