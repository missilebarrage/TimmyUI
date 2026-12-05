-- Loot > Loot filter: loot all leaves excluded items behind, their rolls are passed.

local CRATE = World.ItemLink(248685, "Waylaid Crate: Apprentice Curiosities", "ffffff")
local TEXTILES = World.ItemLink(248693, "Waylaid Crate: Expert Textiles", "ffffff")
local LINEN = World.ItemLink(2589, "Linen Cloth", "ffffff")
local SILK = World.ItemLink(4306, "Silk Cloth", "ffffff")
local EYE = World.ItemLink(7686, "Ironspine's Eye")
local MONEY = { money = true }

-- A world with the loot filter on (unless sv says otherwise) and `entries` on its list: item IDs
-- and words.
local function Filtered(entries, options, sv)
	sv = sv or {}
	if sv.lootFilter == nil then
		sv.lootFilter = true
	end
	sv.lootFilterItems, sv.lootFilterWords = {}, {}
	for _, entry in ipairs(entries or {}) do
		if type(entry) == "number" then
			sv.lootFilterItems[entry] = true
		else
			table.insert(sv.lootFilterWords, entry)
		end
	end
	return load(options, sv)
end

-- Shift + right-click on a corpse holding `slots`, then the server's answers. Returns whether
-- the game auto looted it.
local function LootAll(w, slots)
	w:Shift(true)
	local auto = w:OpenLoot(slots)
	w:Shift(false)
	w:Advance(0.5, 0.02)
	return auto
end

local function Key(w)
	return w.modifiedClicks.AUTOLOOTTOGGLE
end

local function Said(w, text)
	for _, line in ipairs(w.printed) do
		if line:find(text, 1, true) then
			return true
		end
	end
	return false
end

------------------------------------------------------------------------------
-- Looting

test("loot filter: off until switched on; the game's auto loot stays its own", function()
	local w, ns = load(nil, { lootFilterWords = { "Waylaid Crate" } })
	eq(ns.db.lootFilter, false)
	eq(Key(w), "SHIFT", "the game's auto loot key as it was")
	ok(LootAll(w, { LINEN, CRATE }), "the game auto loots")
	same(w.looted, { LINEN, CRATE }, "everything, as before")
	eq(ns.LootFilter.Taken(), nil)
end)

test("loot filter: Shift + right-click takes everything but the excluded items, then closes", function()
	local w, ns = Filtered({ "Waylaid Crate" })
	eq(Key(w), "NONE", "the game's own auto loot is off for the session")
	eq(w.savedBindings.AUTOLOOTTOGGLE, "SHIFT", "but not in your saved key bindings")
	eq(ns.LootFilter.Taken().key, "SHIFT", "TimmyUI reads your key")
	local auto = LootAll(w, { MONEY, LINEN, CRATE, TEXTILES })
	ok(not auto, "the game didn't auto loot")
	same(w.looted, { "money", LINEN }, "money and the cloth")
	same(w.lootCalls, { 1, 2 }, "each asked for once")
	same(w.gameLooted, {}, "nothing by the game")
	ok(not w.lootOpen, "the window closed with the crates in it")
	eq(w.lootCloses, 1)
end)

test("loot filter: a corpse with only excluded items closes at once", function()
	local w = Filtered({ "Waylaid Crate" })
	LootAll(w, { CRATE })
	same(w.looted, {})
	same(w.lootAsked, {}, "nothing asked for")
	ok(not w.lootOpen)
end)

test("loot filter: everything wanted is all taken, and the window closes by itself", function()
	local w = Filtered({ "Waylaid Crate" })
	LootAll(w, { MONEY, LINEN, SILK })
	same(w.looted, { "money", LINEN, SILK })
	ok(not w.lootOpen)
	eq(w.lootCloses, 0, "the game closed it: it was empty")
end)

test("loot filter: a right-click without Shift opens the window as always; a click still takes", function()
	local w = Filtered({ "Waylaid Crate" })
	ok(not w:OpenLoot({ LINEN, CRATE }))
	w:Advance(0.5, 0.02)
	same(w.lootAsked, {}, "nothing taken for you")
	ok(w.lootOpen, "the window stays")
	w.env.LootSlot(2) -- you click the crate
	w:Advance(0.2, 0.02)
	same(w.looted, { CRATE }, "it's yours")
	ok(w.lootOpen, "the window stays open with the cloth")
end)

test("loot filter: Shift let go just before the window opens still counts; not long before", function()
	local w = Filtered({ "Waylaid Crate" })
	w:Shift(true)
	w:Shift(false)
	w:Advance(0.2)
	w:OpenLoot({ LINEN, CRATE })
	w:Advance(0.5, 0.02)
	same(w.looted, { LINEN }, "the click came with Shift held")
	ok(not w:OpenLoot({ SILK, CRATE }))
	w:Advance(0.5, 0.02)
	same(w.looted, { LINEN }, "a second later, a plain click")
	ok(w.lootOpen)
end)

test("loot filter: Shift held a while and let go as you click counts", function()
	local w = Filtered({ "Waylaid Crate" })
	w:Shift(true)
	w:Advance(2)
	w:Shift(false)
	w:Advance(0.2)
	w:OpenLoot({ LINEN, CRATE })
	w:Advance(0.5, 0.02)
	same(w.looted, { LINEN })
end)

test("loot filter: Alt as your auto loot key", function()
	local w = Filtered({ "Waylaid Crate" }, { autoLootKey = "ALT" })
	w.alt = true
	w:Fire("MODIFIER_STATE_CHANGED", "LALT", 1)
	w:OpenLoot({ LINEN, CRATE })
	w.alt = false
	w:Fire("MODIFIER_STATE_CHANGED", "LALT", 0)
	w:Advance(0.5, 0.02)
	same(w.looted, { LINEN })
end)

test("loot filter: only a locked item: loot all leaves the window open, as the game does", function()
	local w = Filtered({ "Waylaid Crate" })
	LootAll(w, { { link = EYE, locked = true } })
	ok(w.lootOpen)
	eq(w.lootCloses, 0)
end)

test("loot filter: words are plain text, not patterns", function()
	local w, ns = Filtered({ "Curiosities)", "Crate: (" })
	LootAll(w, { CRATE })
	same(w.looted, { CRATE }, "no match, no error")
	ok(ns.LootFilter.Excluded(nil, "Odd Crate: (Old)"))
end)

test("loot filter: a single item by ID leaves its look-alikes alone", function()
	local w = Filtered({ 248685 })
	LootAll(w, { CRATE, TEXTILES })
	same(w.looted, { TEXTILES })
	ok(not w.lootOpen)
end)

test("loot filter: words match any part of the name, in any case", function()
	local w = Filtered({ "waylaid CRATE" })
	LootAll(w, { TEXTILES, LINEN, CRATE })
	same(w.looted, { LINEN })
end)

test("loot filter: money is always taken, whatever the words", function()
	local w = Filtered({ "Copper", "Waylaid Crate" })
	LootAll(w, { MONEY, CRATE })
	same(w.looted, { "money" })
	ok(not w.lootOpen)
end)

test("loot filter: locked items aren't asked for; only they and excluded ones left: it closes", function()
	local w = Filtered({ "Waylaid Crate" })
	LootAll(w, { LINEN, { link = EYE, locked = true }, CRATE })
	same(w.lootAsked, { 1 }, "the cloth only")
	same(w.looted, { LINEN })
	ok(not w.lootOpen)
end)

test("loot filter: what couldn't be taken (bags full) keeps the window open", function()
	local w = Filtered({ "Waylaid Crate" })
	w.bagsFull = true
	LootAll(w, { LINEN, CRATE })
	same(w.looted, {})
	ok(w.lootOpen, "you see what's left")
	same(w:LootLeft(), { LINEN, CRATE })
	-- Room made, you click the cloth: then only the crate is left, and the window goes.
	w.bagsFull = false
	w.env.LootSlot(1)
	w:Advance(0.2, 0.02)
	same(w.looted, { LINEN })
	ok(not w.lootOpen)
end)

test("loot filter: with the game's Auto Loot on, a plain click loots all and Shift opens the window", function()
	local w, ns = Filtered({ "Waylaid Crate" }, { cvars = { autoLootDefault = true } })
	eq(w.cvars.autoLootDefault, false, "the game's Auto Loot off for the session")
	ok(ns.LootFilter.Taken().auto, "TimmyUI remembers it was on")
	ok(not w:OpenLoot({ LINEN, CRATE }))
	w:Advance(0.5, 0.02)
	same(w.looted, { LINEN })
	ok(not w.lootOpen)
	w:Shift(true)
	w:OpenLoot({ SILK })
	w:Shift(false)
	w:Advance(0.5, 0.02)
	same(w.looted, { LINEN }, "Shift: the window, nothing taken")
	ok(w.lootOpen)
	w:Fire("PLAYER_LOGOUT")
	eq(w.cvars.autoLootDefault, true, "back on as you log out")
end)

test("loot filter: the game keeping its auto loot: TimmyUI closes the window before it gets there", function()
	local w, ns = Filtered({ "Waylaid Crate" }, { modifiedClickRefused = true })
	local _, refused = ns.LootFilter.Taken()
	ok(refused)
	ok(LootAll(w, { LINEN, CRATE }), "the game auto loots")
	same(w.looted, { LINEN }, "the cloth taken at once, the window closed before the game's next pick")
	ok(not w.lootOpen)
	w:Slash("status")
	ok(Said(w, "the game kept its own auto loot"), "/tui status says so")
	-- A slow server: the game picks the crate before the cloth arrives (why TimmyUI switches it off).
	w.lootLatency = 0.25
	LootAll(w, { LINEN, CRATE })
	same(w.looted, { LINEN, LINEN, CRATE })
end)

------------------------------------------------------------------------------
-- The game's settings stay yours

test("loot filter: saving key bindings saves your key; TimmyUI's none comes back after", function()
	local w = Filtered({ "Waylaid Crate" })
	local saves = w.bindingSaves
	w.env.SaveBindings(1)
	eq(w.savedBindings.AUTOLOOTTOGGLE, "SHIFT", "saved as yours")
	eq(Key(w), "NONE", "off again for the session")
	eq(w.bindingSaves, saves + 2, "the game's save and TimmyUI's, no more")
	w.env.SaveBindings(1)
	eq(w.savedBindings.AUTOLOOTTOGGLE, "SHIFT", "and every time after")
end)

test("loot filter: the game's options show your key while open, and a new one is taken up", function()
	local w, ns = Filtered({ "Waylaid Crate" })
	w:OpenOptions()
	eq(Key(w), "SHIFT", "Options > Controls shows your own")
	w.env.SetModifiedClick("AUTOLOOTTOGGLE", "CTRL") -- you pick Ctrl there
	w:CloseOptions()
	eq(w.savedBindings.AUTOLOOTTOGGLE, "CTRL", "the game saved your choice")
	w:Advance(0.05)
	eq(Key(w), "NONE")
	eq(ns.LootFilter.Taken().key, "CTRL")
	w:Ctrl(true)
	w:OpenLoot({ LINEN, CRATE })
	w:Ctrl(false)
	w:Advance(0.5, 0.02)
	same(w.looted, { LINEN }, "Ctrl loots all now")
end)

test("loot filter: the game's menu (Esc) has your key while open, and Options from it too", function()
	local w = Filtered({ "Waylaid Crate" })
	local menu = w.env.GameMenuFrame
	menu:Show()
	eq(Key(w), "SHIFT", "before Options could read it")
	menu:Hide()
	w:Advance(0.05)
	eq(Key(w), "NONE", "back to TimmyUI once the menu closed")
	-- Esc > Options: the menu goes as Options opens, and comes back as it closes.
	menu:Show()
	menu:Hide()
	w:OpenOptions()
	w:Advance(0.05)
	eq(Key(w), "SHIFT", "still yours with Options open")
	w:CloseOptions()
	menu:Show()
	w:Advance(0.05)
	eq(Key(w), "SHIFT", "the menu again")
	menu:Hide()
	w:Advance(0.05)
	eq(Key(w), "NONE")
	eq(w.savedBindings.AUTOLOOTTOGGLE, "SHIFT")
end)

test("loot filter: the game shut down before your key was back: it comes back", function()
	-- TimmyUI's none still set, your Shift remembered in the saved variables, the filter now off.
	local w, ns = load({ autoLootKey = "NONE" }, { lootFilterYours = { key = "SHIFT", auto = false } })
	eq(Key(w), "SHIFT", "yours again")
	eq(ns.db.lootFilterYours, nil, "forgotten once back")
	-- Auto Loot was on: on again.
	w = load({ autoLootKey = "NONE" }, { lootFilterYours = { key = "SHIFT", auto = true } })
	eq(w.cvars.autoLootDefault, true)
	-- Nothing that holds up: left as it is, forgotten.
	w, ns = load({ autoLootKey = "NONE" }, { lootFilterYours = { key = "" } })
	eq(Key(w), "NONE")
	eq(ns.db.lootFilterYours, nil)
	-- The filter on: none stays, and Shift is still what TimmyUI reads.
	w, ns = Filtered({ "Waylaid Crate" }, { autoLootKey = "NONE" }, { lootFilterYours = { key = "SHIFT" } })
	eq(Key(w), "NONE")
	eq(ns.LootFilter.Taken().key, "SHIFT")
	eq(ns.db.lootFilterYours.key, "SHIFT", "still remembered")
	LootAll(w, { LINEN, CRATE })
	same(w.looted, { LINEN })
end)

test("loot filter: your key really none: it stays none, and nothing is looted for you", function()
	local w, ns = Filtered({ "Waylaid Crate" }, { autoLootKey = "NONE" })
	eq(ns.LootFilter.Taken().key, "NONE")
	LootAll(w, { LINEN, CRATE })
	same(w.looted, {}, "Shift isn't your loot-all key")
	w:Slash("status")
	ok(Said(w, "you never loot everything at once"))
	ns.Set("lootFilter", false)
	eq(Key(w), "NONE")
	eq(ns.db.lootFilterYours, nil)
end)

test("loot filter: key bindings loaded again: your key comes back and goes off again", function()
	local w, ns = Filtered({ "Waylaid Crate" })
	w.env.LoadBindings(1)
	eq(Key(w), "NONE")
	eq(ns.LootFilter.Taken().key, "SHIFT")
	-- In a fight: after it.
	w:EnterCombat()
	w.env.LoadBindings(1)
	eq(Key(w), "SHIFT")
	w:LeaveCombat()
	eq(Key(w), "NONE")
	-- The game's menu open: it keeps yours.
	w.env.GameMenuFrame:Show()
	w.env.LoadBindings(1)
	eq(Key(w), "SHIFT")
	w.env.GameMenuFrame:Hide()
	w:Advance(0.05)
	eq(Key(w), "NONE")
	-- The filter off: nothing of TimmyUI's.
	ns.Set("lootFilter", false)
	w.env.LoadBindings(1)
	eq(Key(w), "SHIFT")
end)

test("loot filter: off, an empty list or logging out gives the game its auto loot back", function()
	local w, ns = Filtered({ "Waylaid Crate" })
	ns.Set("lootFilter", false)
	eq(Key(w), "SHIFT")
	eq(ns.LootFilter.Taken(), nil)
	eq(ns.db.lootFilterYours, nil, "nothing remembered")
	ns.Set("lootFilter", true)
	eq(Key(w), "NONE")
	ns.LootFilter.RemoveWords("Waylaid Crate")
	eq(Key(w), "SHIFT", "nothing to leave behind: the game's own")
	ns.LootFilter.Add(CRATE)
	eq(Key(w), "NONE")
	w:Fire("PLAYER_LOGOUT")
	eq(Key(w), "SHIFT")
	eq(w.savedBindings.AUTOLOOTTOGGLE, "SHIFT")
end)

test("loot filter: switched on in combat, the game's auto loot goes off once combat ends", function()
	local w, ns = Filtered({ "Waylaid Crate" }, nil, { lootFilter = false })
	w:EnterCombat()
	ns.Set("lootFilter", true)
	eq(Key(w), "SHIFT")
	w:Slash("status")
	ok(Said(w, "waiting for combat to end"))
	ok(not w:OpenLoot({ LINEN, CRATE }))
	w:Advance(0.5, 0.02)
	same(w.looted, {}, "a plain click meanwhile takes nothing")
	w.env.CloseLoot()
	w:LeaveCombat()
	eq(Key(w), "NONE")
end)

test("loot filter: a profile without it gives the game its auto loot back", function()
	local w, ns = Filtered({ "Waylaid Crate" })
	ns.Profiles.New("Plain")
	ns.Set("lootFilter", false)
	eq(Key(w), "SHIFT")
	ok(ns.Profiles.Use("Default") or ns.Profiles.Use(ns.Profiles.Names()[1]))
	eq(ns.db.lootFilter, true)
	eq(Key(w), "NONE", "switching back takes it over again")
end)

test("loot filter: EllesmereUI's Quick Loot on: chat says it takes excluded items too, once", function()
	local w, ns = Filtered({ "Waylaid Crate" }, nil, { lootFilter = false })
	w.env.EllesmereUIDB = { quickLoot = true }
	ns.Set("lootFilter", true)
	ok(Said(w, "EllesmereUI's Quick Loot is on"))
	local count = #w.printed
	ns.Set("lootFilter", false)
	ns.Set("lootFilter", true)
	eq(#w.printed, count, "once a session")
end)

------------------------------------------------------------------------------
-- Rolls

test("loot filter: a roll on an excluded item is passed, and chat says so; others are yours", function()
	local w = Filtered({ "Waylaid Crate" })
	local popup = w:StartRoll(1, CRATE, { bop = false })
	w:Advance(0.05)
	eq(w.rolled[1], 0, "passed")
	ok(not popup:IsShown(), "its popup gone")
	ok(Said(w, "Passed on " .. CRATE .. " (loot filter)."))
	local other = w:StartRoll(2, EYE)
	w:Advance(0.05)
	eq(w.rolled[2], nil, "left to you")
	ok(other:IsShown())
end)

test("loot filter: with Pass on their rolls off, or the filter off, rolls are yours", function()
	local w, ns = Filtered({ "Waylaid Crate" }, nil, { lootFilterRolls = false })
	w:StartRoll(1, CRATE, { bop = false })
	w:Advance(0.05)
	eq(w.rolled[1], nil)
	ns.Set("lootFilterRolls", true)
	ns.Set("lootFilter", false)
	w:StartRoll(2, TEXTILES, { bop = false })
	w:Advance(0.05)
	eq(w.rolled[2], nil)
end)

------------------------------------------------------------------------------
-- The list

test("loot filter list: items by link or ID, words; repeats and unknown IDs refused; removing", function()
	local _, ns = Filtered()
	local Filter = ns.LootFilter
	same({ Filter.Add(CRATE) }, { "item", 248685 })
	eq(ns.db.lootFilterItems[248685], "Waylaid Crate: Apprentice Curiosities", "with its name")
	same({ Filter.Add(" 248685 ") }, { nil, "KNOWN" })
	same({ Filter.Add("999999") }, { nil, "NO_ITEM" })
	same({ Filter.Add(4306) }, { "item", 4306 })
	eq(ns.db.lootFilterItems[4306], "Silk Cloth", "its name kept for when the game doesn't know it")
	same({ Filter.Add("  Waylaid   Crate ") }, { "words", "Waylaid Crate" })
	same({ Filter.Add("waylaid crate") }, { nil, "KNOWN" })
	same({ Filter.Add("   ") }, { nil, "EMPTY" })
	eq(Filter.Count(), 3)
	local names = {}
	for _, entry in ipairs(Filter.Entries()) do
		names[#names + 1] = entry.name or entry.text
	end
	same(names, { "Silk Cloth", "Waylaid Crate", "Waylaid Crate: Apprentice Curiosities" }, "by name")
	ok(Filter.Excluded(248685) and Filter.Excluded(nil, "Waylaid Crate: Expert Textiles"))
	ok(not Filter.Excluded(2589, "Linen Cloth"))
	same({ Filter.Remove(CRATE) }, { "item", "Waylaid Crate: Apprentice Curiosities" })
	same({ Filter.Remove("WAYLAID crate") }, { "words", "Waylaid Crate" })
	eq(Filter.Remove("Waylaid Crate"), nil, "not on it any more")
	eq(Filter.Count(), 1)
	Filter.Add("Junk")
	eq(Filter.RemoveWords(""), nil)
	eq(Filter.RemoveWords("junk"), "Junk")
	ok(Filter.RemoveItem(4306))
	ok(not Filter.RemoveItem(4306), "not twice")
	-- An item and words with the same name: the words first.
	Filter.Add(SILK)
	Filter.Add("silk cloth")
	local entries = Filter.Entries()
	same({ entries[1].kind, entries[2].kind }, { "words", "item" })
end)

test("loot filter list: saved data that doesn't hold up goes", function()
	local _, ns = load(nil, {
		lootFilterItems = {
			[248685] = "Waylaid Crate: Apprentice Curiosities",
			[0] = true,
			[1.5] = true,
			x = true,
			[7] = 3,
		},
		lootFilterWords = { "Waylaid Crate", " waylaid  crate ", 5, "", "Gr|cffaaaaaaey|r Junk" },
	})
	eq(ns.db.lootFilterItems[248685], "Waylaid Crate: Apprentice Curiosities")
	eq(ns.db.lootFilterItems[7], true, "an item whose name wasn't saved")
	eq(ns.db.lootFilterItems[0], nil)
	eq(ns.db.lootFilterItems.x, nil)
	same(ns.db.lootFilterWords, { "Waylaid Crate", "Grcffaaaaaaeyr Junk" }, "once each, plain text")
end)

test("loot filter list: an item the game didn't know shows its name once it arrives", function()
	local w, ns = Filtered()
	same({ ns.LootFilter.Add(248698) }, { "item", 248698 })
	eq(ns.LootFilter.ItemName(248698), "Item 248698")
	w:Fire("ITEM_DATA_LOAD_RESULT", 248698, true)
	eq(ns.db.lootFilterItems[248698], true, "no name yet: it stays")
	w:Fire("ITEM_DATA_LOAD_RESULT", 2589, true)
	eq(ns.db.lootFilterItems[2589], nil, "another item's name doesn't put it on the list")
	-- Dropped or Shift-clicked, an item the game hasn't loaded keeps the name its link shows.
	ns.LootFilter.RemoveItem(248698)
	ns.LootFilter.Add(World.ItemLink(248698, "Waylaid Crate: Artisan Textiles"))
	eq(ns.db.lootFilterItems[248698], "Waylaid Crate: Artisan Textiles")
	eq(ns.LootFilter.ItemName(248698), "Waylaid Crate: Artisan Textiles")
	ns.db.lootFilterItems[248698] = true
	w.itemCache[248698] = true
	w:Fire("ITEM_DATA_LOAD_RESULT", 248698, true)
	eq(ns.db.lootFilterItems[248698], "Waylaid Crate: Artisan Textiles", "kept for later")
end)

------------------------------------------------------------------------------
-- Settings

local function Tab(w)
	OpenTab(w, "loot", "filter")
	return w.ns.LootFilterPage
end

test("loot filter tab: drop an item, type words, Shift-click an item; ✕ takes one off", function()
	local w, ns = Filtered()
	local page = Tab(w)
	local controls = page.Controls()
	ok(controls.empty:IsShown(), "nothing yet")
	w.cursorItem = { id = 248685 }
	controls.drop:Click()
	eq(w.cursorItem, nil, "the cursor is free again")
	ok(Said(w, "Waylaid Crate: Apprentice Curiosities is on your loot filter"))
	controls.box:SetFocus()
	controls.box:SetText("Waylaid Crate")
	controls.box.scripts.OnEnterPressed(controls.box)
	eq(controls.box:GetText(), "", "the box empties")
	ok(Said(w, 'Items whose name has "Waylaid Crate" are on your loot filter'))
	w.env.ChatFrameUtil.InsertLink(SILK)
	ok(not ns.LootFilter.Excluded(4306), "Shift-clicked with the box not active: nothing")
	controls.box:SetFocus()
	w.env.ChatFrameUtil.InsertLink(SILK)
	ok(ns.LootFilter.Excluded(4306), "Shift-clicked while the box is active")
	w.env.ChatFrameUtil.InsertLink("|cff71d5ff|Hspell:133|h[Fireball]|h|r")
	eq(ns.LootFilter.Count(), 3, "a spell link isn't an item")
	controls.box:ClearFocus()
	local rows = page.Rows()
	eq(rows[1].name:GetText(), "Silk Cloth")
	eq(rows[1].kind:GetText(), "This item")
	eq(rows[2].name:GetText(), "Waylaid Crate")
	eq(rows[2].kind:GetText(), "Any item whose name has these words")
	ok(rows[2].badge:IsShown() and not rows[2].icon:IsShown(), "words wear a badge")
	ok(not controls.empty:IsShown())
	rows[2].remove:Click()
	ok(not ns.LootFilter.Excluded(nil, "Waylaid Crate: Expert Textiles"))
	eq(rows[2].name:GetText(), "Waylaid Crate: Apprentice Curiosities", "the list closes up")
	ok(not rows[3]:IsShown())
	controls.box:SetFocus()
	controls.box:SetText("Silk Cloth")
	controls.add:Click()
	ok(Said(w, 'Items whose name has "Silk Cloth"'), "typed words, even an item's name")
	controls.box:SetText("silk cloth")
	controls.add:Click()
	ok(Said(w, "That's on your loot filter already."))
	eq(controls.box:GetText(), "silk cloth", "kept to fix")
	-- An item's name in its quality colour.
	ns.LootFilter.Add(EYE)
	local eye
	for _, row in ipairs(page.Rows()) do
		if row:IsShown() and row.name:GetText() == "Ironspine's Eye" then
			eye = row
		end
	end
	local r, g, b = eye.name:GetTextColor()
	same({ r, g, b }, { 0, 0.44, 0.87 }, "rare: blue")
end)

test("loot filter: the Loot page's switches and Edit list; /tui loot", function()
	local w, ns = Filtered(nil, nil, { lootFilter = false })
	eq(Option(w, "loot", "lootFilter").kind, "toggle")
	eq(Option(w, "loot", "lootFilterRolls").kind, "toggle")
	PageButton(w, "loot", "Edit list"):Click()
	same({ ns.Window.Current() }, { "loot", "filter" })
	ns.Window.Close()
	w:Slash("loot add " .. TEXTILES)
	ok(Said(w, "Waylaid Crate: Expert Textiles is on your loot filter"))
	w:Slash("loot add Waylaid Crate")
	w:Slash("loot remove waylaid crate")
	ok(Said(w, '"Waylaid Crate" is off your loot filter.'))
	w:Slash("loot remove Linen Cloth")
	ok(Said(w, '"Linen Cloth" isn\'t on your loot filter.'))
	w:Slash("loot delete 248693")
	ok(Said(w, "Waylaid Crate: Expert Textiles is off your loot filter."))
	w:Slash("loot add 999999")
	ok(Said(w, "No item has the ID 999999."))
	w:Slash("loot add")
	ok(Said(w, "Type words or an item ID first"))
	ns.Window.Open("mail")
	w:Slash("loot")
	same({ ns.Window.Current() }, { "loot", "filter" })
	w:Slash("status")
	ok(Said(w, "loot filter: off; 0 on the list; 0 left behind this session"))
end)

test("loot filter: /tui status says how loot all works and what was left", function()
	local w = Filtered({ "Waylaid Crate" })
	LootAll(w, { LINEN, CRATE, TEXTILES })
	w:Slash("status")
	ok(Said(w, "loot filter: on, TimmyUI loots everything when SHIFT is held; 1 on the list; 2 left behind"))
end)

test("loot filter: the removed loot-at-the-cursor settings leave the saved profiles", function()
	local w, ns = load(nil, { lootToast = true, lootToastTime = 3 })
	eq(ns.db.lootToast, nil)
	eq(ns.db.lootToastTime, nil)
	for name, profile in pairs(w.env.TimmyUIDB.profiles) do
		ok(profile.lootToast == nil and profile.lootToastTime == nil, name)
	end
	eq(ns.LootToast, nil, "the part is gone")
end)
