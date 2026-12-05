-- Loot > History button: the dice button above the loot roll panel's rows, and the popover it
-- opens: the gold each player earned from this instance's rolls, then the rolls themselves.

local PARTY = { { "Tim", "MAGE", true }, { "Grakkar", "WARRIOR" }, { "Velyndra", "PRIEST" } }
local TICK = "|A:lootroll-icon-checkmark:14:16:0:0|a "
local TIM = "|cff3fc7ebTim|r"
local GRAKKAR = "|cffc69b6dGrakkar|r"
local VELYNDRA = "|cffffffffVelyndra|r"
local LINE = 16 -- a loot row's line at the default text size
local RANK_LINE = 20

local function ItemName(id, name)
	return ("|T%d:14:14:0:0:64:64:5:59:5:59|t "):format(100000 + id) .. World.ItemLink(id, name)
end

-- A finished roll: Tim needs, Grakkar greeds, Velyndra passes; `winner` (Tim by default) wins.
local function Rolled(w, encounter, key, id, name, winner)
	w:Drop(encounter, key, id, name, PARTY)
	w:Choose(encounter, key, "Tim", "NeedMainSpec", 87)
	w:Choose(encounter, key, "Grakkar", "Greed", 45)
	w:Choose(encounter, key, "Velyndra", "Pass")
	w:EndRoll(encounter, key, winner or "Tim")
end

local function Button(ns)
	return ns.LootRolls.Button()
end

local function Open(ns)
	local button = Button(ns)
	button.scripts.OnClick(button)
	return ns.LootHistory.Shown()
end

local function Names(shown)
	local out = {}
	for i, row in ipairs(shown.rows) do
		out[i] = row.name
	end
	return out
end

local function Ranking(shown)
	local out = {}
	for i, row in ipairs(shown.ranking) do
		out[i] = table.concat({ row.rank, row.name, row.count, row.value }, " | ")
	end
	return out
end

-- Three rolls over two encounters, priced: the Cruel Barb is bind on pickup (a vendor's 15s,
-- whatever the auction house says), the Cape (8g 40s) and the Overshirt (4g) at auction.
local function Dungeon(w)
	w:InstallAuctionator({ [5191] = 999999, [5193] = 84000, [5202] = 40000 })
	w.itemInfo[5191] = { sell = 1500, bind = 1 }
	w.itemInfo[5193] = { sell = 2000, bind = 2 }
	w.itemInfo[5202] = { sell = 900, bind = 2 }
	w.encounterNames[3] = "Defias Pillager"
	w.encounterNames[7] = "Edwin VanCleef"
	Rolled(w, 3, 1, 5191, "Cruel Barb")
	w:Advance(30)
	Rolled(w, 7, 1, 5193, "Cape of the Brotherhood", "Grakkar")
	Rolled(w, 7, 2, 5202, "Corsair's Overshirt")
	w:Advance(21)
end

test("loot history: a dice button sits above the panel's rows, with rolls or without", function()
	local w, ns = load()
	local button = Button(ns)
	local panel = ns.LootRolls.Panel()
	ok(button:IsShown(), "shown while the panel is empty")
	same(
		{ button.points[1][1], button.points[1][3], button.points[1][4], button.points[1][5] },
		{ "TOP", "TOP", 0, 0 },
		"top middle of a panel that grows down"
	)
	eq(button.points[1][2], ns.LootRolls.Frame())
	eq(#button.children, 1, "the dice alone, no box behind it")
	eq(button.icon.atlas, "lootroll-icon-need")
	eq(button:GetAlpha(), 0.5, "half see-through")
	w.tooltip = {}
	button.scripts.OnEnter(button)
	eq(button:GetAlpha(), 1, "whole under the mouse")
	same(w.tooltip, {}, "no tooltip")
	button.scripts.OnLeave(button)
	eq(button:GetAlpha(), 0.5)
	Rolled(w, 7, 1, 5191, "Cruel Barb")
	ok(button:IsShown(), "still there while a roll shows")
	same({ button.points[1][1], button.points[1][3], button.points[1][5] }, { "TOP", "TOP", 0 }, "where it was")
	same({ panel.points[1][1], panel.points[1][5] }, { "TOP", -28 }, "the rows start under it")
	w:Advance(21)
	ok(button:IsShown(), "and once the row has left")
	ns.Set("lootGrow", "UP")
	same({ button.points[1][1], button.points[1][3] }, { "BOTTOM", "BOTTOM" }, "where a panel that grows up starts")
	eq(panel.points[1][5], 0, "growing up, the rows start at the bottom")
	Rolled(w, 7, 2, 5193, "Cape of the Brotherhood")
	same({ button.points[1][1], button.points[1][3], button.points[1][5] }, { "BOTTOM", "TOP", 4 }, "on the newest row")
	eq(button.points[1][2], panel)
	ns.Set("lootHistoryButton", false)
	ok(not button:IsShown(), "switched off")
	ns.Set("lootGrow", "DOWN")
	eq(panel.points[1][5], 0, "without it the rows start at the top")
	eq(Option(w, "loot", "lootHistoryButton").kind, "toggle")
end)

test("loot history: the gold each player earned, most to least, then the rolls", function()
	local w, ns = load()
	Dungeon(w)
	local shown = Open(ns)
	ok(shown.shown, "open")
	same(shown.sections, { "GOLD EARNED", "LOOT" })
	same(Ranking(shown), {
		"1 | " .. GRAKKAR .. " | 1 item | 8g 40s",
		"2 | " .. TIM .. " | 2 items | 4g 15s",
		"3 | " .. VELYNDRA .. " | 0 items | 0c",
	}, "bind on pickup at the vendor's price, the rest at auction")
	same(shown.headers, { "Edwin VanCleef", "Defias Pillager" }, "the newest first")
	same(Names(shown), {
		ItemName(5193, "Cape of the Brotherhood"),
		ItemName(5202, "Corsair's Overshirt"),
		ItemName(5191, "Cruel Barb"),
	})
	eq(shown.rows[1].winner, TICK .. GRAKKAR, "its winner, as in the panel")
	eq(shown.subtitle, "3 items")
	eq(shown.empty, nil)
end)

test("loot history: a player's line shows what they won and its worth", function()
	local w, ns = load()
	Dungeon(w)
	local tim = Open(ns).ranking[2].frame
	w.tooltip = {}
	tim.scripts.OnEnter(tim)
	local calls = w.tooltip
	same({ calls[1][1], calls[1][2] }, { "SetOwner", tim })
	same({ calls[2][1], calls[2][2] }, { "SetText", TIM })
	same(
		{ calls[3][1], calls[3][2], calls[3][3] },
		{ "AddDoubleLine", World.ItemLink(5202, "Corsair's Overshirt"), "4g" }
	)
	same({ calls[4][1], calls[4][2], calls[4][3] }, { "AddDoubleLine", World.ItemLink(5191, "Cruel Barb"), "15s" })
	ok(calls[5][2]:find("auction price", 1, true), "what the worth is")
end)

-- How many times the item's data was asked for.
local function Asked(w, id)
	local count = 0
	for _, asked in ipairs(w.itemRequests) do
		count = count + (asked == id and 1 or 0)
	end
	return count
end

test("loot history: an item's worth counts once its data arrives; each item is asked for once", function()
	local w, ns = load()
	w:InstallAuctionator({})
	Rolled(w, 7, 1, 5191, "Cruel Barb")
	Rolled(w, 7, 2, 5193, "Cape of the Brotherhood", "Grakkar")
	w:Advance(21)
	local shown = Open(ns)
	same(Ranking(shown), {
		"1 | " .. GRAKKAR .. " | 1 item | 0c",
		"2 | " .. TIM .. " | 1 item | 0c",
		"3 | " .. VELYNDRA .. " | 0 items | 0c",
	}, "not known yet: a tie, by name")
	w.itemInfo[5191] = { sell = 1500, bind = 1 }
	w:Advance(3)
	eq(ns.LootHistory.Shown().ranking[1].value, "15s", "counted once its data arrived")
	eq(Asked(w, 5191), 1)
	eq(Asked(w, 5193), 1, "the cape's data never comes: not asked again and again")
end)

test("loot history: the reset button starts Gold earned again; the rolls stay", function()
	local w, ns = load()
	Dungeon(w)
	local shown = Open(ns)
	local reset = shown.reset
	ok(reset:IsShown(), "next to Gold earned")
	same({ reset.points[1][1], reset.points[1][3] }, { "LEFT", "RIGHT" }, "right of the section's title")
	eq(reset.icon.atlas, "uitools-icon-refresh", "an icon alone")
	reset.scripts.OnClick(reset)
	shown = ns.LootHistory.Shown()
	same(shown.ranking, {}, "what was won until now no longer counts")
	eq(shown.nothing, "Nothing rolled since the reset.")
	same(shown.sections, { "GOLD EARNED", "LOOT" }, "the section and its button stay")
	eq(#shown.rows, 3, "the rolls stay")
	Rolled(w, 9, 1, 5195, "Thief's Blade", "Velyndra")
	w.itemInfo[5195] = { sell = 500, bind = 2 }
	w:Advance(1)
	shown = ns.LootHistory.Shown()
	same(Ranking(shown), {
		"1 | " .. VELYNDRA .. " | 1 item | 5s",
		"2 | " .. GRAKKAR .. " | 0 items | 0c",
		"3 | " .. TIM .. " | 0 items | 0c",
	}, "a roll after the reset counts")
	eq(shown.nothing, nil)
	eq(#shown.rows, 4)
	local bare, bareNs = load({ noAtlases = true })
	Dungeon(bare)
	eq(Open(bareNs).reset.icon.texture, "Interface\\Buttons\\UI-RefreshButton", "the game's arrow without the atlas")
end)

test("loot history: a reset holds after a reload, for this character only", function()
	local w, ns = load()
	Dungeon(w)
	local shown = Open(ns)
	shown.reset.scripts.OnClick(shown.reset)
	local guid = w.env.UnitGUID("player")
	local reset = w.env.TimmyUIDB.lootGoldReset[guid]
	eq(reset["7:1"], World.ItemLink(5193, "Cape of the Brotherhood"), "the drops then, remembered")
	local again, againNs = load(nil, w.env.TimmyUIDB)
	Dungeon(again)
	same(Open(againNs).ranking, {}, "the same drops still don't count")
	local other, otherNs = load(nil, { lootGoldReset = { ["Player-1-OTHER"] = reset } })
	Dungeon(other)
	eq(#Open(otherNs).ranking, 3, "another character's reset doesn't count here")
	-- The next dungeon: the game's history starts again, and a drop may come back under the
	-- same key with another item; it counts.
	again:ClearLootHistory()
	again.itemInfo[5195] = { sell = 500, bind = 2 }
	Rolled(again, 7, 1, 5195, "Thief's Blade", "Velyndra")
	local after = againNs.LootHistory.Shown()
	eq(after.ranking[1].name, VELYNDRA)
	eq(after.ranking[1].value, "5s", "a new drop under an old key counts")
end)

test("loot history: in EllesmereUI's look; the X, the button and Escape close it", function()
	local w, ns = load()
	Dungeon(w)
	local shown = Open(ns)
	eq(shown.title, "Loot rolls")
	local close = shown.close
	eq(close.strokes[1].atlas, "uitools-icon-close", "EllesmereUI's thin X")
	same(w.env.UISpecialFrames, { "TimmyUILootHistory" }, "Escape closes it")
	close.scripts.OnClick(close)
	ok(not ns.LootHistory.Shown().shown, "closed by its X")
	Open(ns)
	Open(ns)
	ok(not ns.LootHistory.Shown().shown, "the button closes it too")
end)

test("loot history: a click on an item opens who rolled what, pushing the rest down", function()
	local w, ns = load()
	Rolled(w, 7, 1, 5191, "Cruel Barb")
	Rolled(w, 7, 2, 5193, "Cape of the Brotherhood")
	w:Advance(21)
	local shown = Open(ns)
	local first, second = shown.rows[1], shown.rows[2]
	eq(second.y - first.y, -(LINE + 2), "one row apart")
	eq(first.y, -(20 + 3 * RANK_LINE + 12 + 20 + LINE), "under the ranking and the encounter's name")
	first.frame.scripts.OnMouseDown(first.frame, "LeftButton")
	first.frame.scripts.OnMouseUp(first.frame, "LeftButton")
	shown = ns.LootHistory.Shown()
	eq(#shown.rows[1].lines, 3, "everyone's choice and roll")
	eq(shown.rows[2].y - shown.rows[1].y, -(4 * LINE + 2), "the next row moved down")
	ok(not ns.LootRolls.Panel():IsShown(), "the panel stays empty")
end)

test("loot history: opens towards the side of the screen with room", function()
	local w, ns = load()
	Open(ns)
	local frame = ns.LootHistory.Shown().frame
	local point, owner, relative = frame:GetPoint(1)
	eq(owner, Button(ns))
	eq(point .. " " .. relative, "TOPRIGHT BOTTOMRIGHT", "top right of the screen: down and to the left")
	Open(ns)
	ns.Set("lootX", -600)
	ns.Set("lootY", -300)
	Open(ns)
	point, owner, relative = frame:GetPoint(1)
	eq(owner, Button(ns))
	eq(point .. " " .. relative, "BOTTOMLEFT TOPLEFT", "bottom left: up and to the right")
	eq(w.env.TimmyUILootHistory.clamped, true, "kept on the screen")
end)

test("loot history: a long list scrolls with the mouse wheel", function()
	local w, ns = load()
	for key = 1, 30 do
		Rolled(w, 7, key, 5191, "Cruel Barb")
	end
	w:Advance(21)
	local shown = Open(ns)
	eq(#shown.rows, 30)
	ok(shown.range > 0, "taller than the popover")
	local scroll = shown.scroll
	scroll.scripts.OnMouseWheel(scroll, -1)
	eq(ns.LootHistory.Shown().offset, 48, "three lines a notch")
	scroll.scripts.OnMouseWheel(scroll, 1)
	scroll.scripts.OnMouseWheel(scroll, 1)
	eq(ns.LootHistory.Shown().offset, 0, "not past the top")
	for _ = 1, 50 do
		scroll.scripts.OnMouseWheel(scroll, -1)
	end
	eq(ns.LootHistory.Shown().offset, shown.range, "not past the bottom")
end)

test("loot history: it follows new rolls while open, and empties with the game's history", function()
	local w, ns = load()
	local shown = Open(ns)
	eq(shown.empty, "No loot rolls in this instance yet.")
	same(shown.sections, {})
	eq(shown.subtitle, "")
	w:Drop(7, 1, 5191, "Cruel Barb", PARTY)
	shown = ns.LootHistory.Shown()
	ok(shown.shown, "stays open while a roll starts")
	same(Names(shown), { ItemName(5191, "Cruel Barb") })
	eq(shown.subtitle, "1 item")
	w:Choose(7, 1, "Tim", "NeedMainSpec", 87)
	w:EndRoll(7, 1, "Tim")
	eq(ns.LootHistory.Shown().rows[1].winner, TICK .. TIM)
	w:ClearLootHistory()
	shown = ns.LootHistory.Shown()
	eq(#shown.rows, 0)
	same(shown.ranking, {})
	eq(shown.empty, "No loot rolls in this instance yet.")
end)

local DEADMINES = { name = "The Deadmines", type = "party", map = 36 }
local STOCKADE = { name = "The Stockade", type = "party", map = 34 }

local function HideDice(w, ns)
	local button = Button(ns)
	button.scripts.OnClick(button, "RightButton")
	return w.menu
end

test("loot history: a right-click offers to hide the dice until the next dungeon or raid", function()
	local w, ns = load()
	local button = Button(ns)
	local menu = HideDice(w, ns)
	eq(menu.owner, button)
	eq(#menu.buttons, 1)
	eq(menu.buttons[1].text, "Hide until the next dungeon or raid")
	ok(not ns.LootHistory.Shown().shown, "a right-click doesn't open the loot rolls")
	menu.buttons[1].callback()
	ok(not button:IsShown(), "hidden")
	Rolled(w, 7, 1, 5191, "Cruel Barb")
	w:Advance(21)
	ok(not button:IsShown(), "still hidden once the rolls leave the panel")
	w:Zone(nil)
	ok(not button:IsShown(), "a loading screen out in the world doesn't bring it back")
	w:Zone({ name = "Molten Core", type = "raid", map = 409 })
	ok(button:IsShown(), "back in the next raid")
end)

test("loot history: hidden in a dungeon, the dice stays hidden for the rest of that run", function()
	local w, ns = load()
	w:Zone(DEADMINES)
	local button = Button(ns)
	HideDice(w, ns).buttons[1].callback()
	ok(not button:IsShown())
	w:Zone(nil) -- a wipe: out at the graveyard...
	w:Advance(120)
	w:Zone(DEADMINES) -- ...and back in
	ok(not button:IsShown(), "the same run")
	local again, againNs = load(nil, w.env.TimmyUIDB)
	again:Zone(DEADMINES)
	ok(not Button(againNs):IsShown(), "still hidden after a /reload")
	w:Zone(nil)
	w:Advance(16 * 60)
	w:Zone(DEADMINES)
	ok(button:IsShown(), "back after a quarter of an hour away: a new run")
	HideDice(w, ns).buttons[1].callback()
	w:Zone(nil)
	w:Zone(STOCKADE)
	ok(button:IsShown(), "back at once in another dungeon")
end)

test("loot history: an item counts at a vendor's price when the vendor pays more", function()
	local w, ns = load()
	w:InstallAuctionator({ [5191] = 30000 })
	w.itemInfo[5191] = { sell = 50000, bind = 2 }
	Rolled(w, 7, 1, 5191, "Cruel Barb")
	w:Advance(21)
	eq(Open(ns).ranking[1].value, "5g", "the better of the two")
end)
