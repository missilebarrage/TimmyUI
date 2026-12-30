-- The setup wizard and a new install's defaults: every feature off but the minimap button, the wizard to
-- pick them.

local function Fresh(options)
	options = options or {}
	options.fresh = true
	return load(options)
end

local function State(ns)
	return ns.Wizard.State()
end

-- The card named `name` and its feature with ID `id` (its checkbox).
local function Card(ns, name)
	for _, card in ipairs(State(ns).cards) do
		if card.spec.name == name then
			return card
		end
	end
end

local function Box(ns, id)
	for _, card in ipairs(State(ns).cards) do
		for _, box in ipairs(card.boxes) do
			if box.feature.id == id then
				return box
			end
		end
	end
end

local function Next(ns, times)
	for _ = 1, times or 1 do
		State(ns).next:Click()
	end
end

test("new install: every feature off, the combat messages too; their settings as before", function()
	local w, ns = Fresh()
	for _, key in ipairs(World.FEATURES) do
		eq(ns.db[key], false, key)
	end
	for _, key in ipairs({ "killFeed", "muteErrors", "questAccept", "questComplete", "questShare" }) do
		eq(ns.db[key], false, key)
	end
	for _, key in ipairs({ "tipItem", "tipNPC", "wayShiftClick", "wayCorpse", "lootHistoryButton", "icons" }) do
		eq(ns.db[key], true, key .. " (applies once its feature is on)")
	end
	eq(#ns.Rules(), 2)
	ok(not ns.Rules()[1].enabled and not ns.Rules()[2].enabled, "+Combat and -Combat off")
	w:EnterCombat()
	same(w:FeedTexts(), {}, "nothing says combat started")
	w:LeaveCombat()
	for _, key in ipairs({ "listOverlay", "showCosts", "pricesTab", "cooldownAlerts", "cooldownsTab" }) do
		eq(ns.Craft.Database.Get(key), false, "Professions: " .. key)
	end
	eq(ns.db.setupDone, false, "the wizard is due")
end)

test("new install: Move Frames has nothing to move", function()
	local w, ns = Fresh()
	w:Advance(1)
	ns.Wizard.Skip()
	w.printed = {}
	w:Slash("move")
	ok(not ns.Mover.IsUnlocked())
	eq(w.printed[1], "|cff4fb3ffGrey Tools|r: " .. ns.L.MOVE_NOTHING)
	ok(not ns.Feed.Root().children[3]:IsShown(), "no empty box for the alerts feed")
	ns.UpdateRule(1, { enabled = true })
	w:Slash("move")
	ok(ns.Feed.Root().children[3]:IsShown(), "a message on: its feed moves")
end)

test("an install from before keeps its settings and gets no wizard", function()
	local w, ns = load(nil, { schema = 1, flightLabels = false, xpBar = true })
	eq(ns.db.setupDone, true)
	eq(ns.db.flightLabels, false)
	eq(ns.db.xpBar, true)
	w:Advance(5)
	w:LoadingScreen()
	w:Advance(5)
	ok(not ns.Wizard.IsShown(), "never shown")
	-- The Professions part may have saved first: no schema of TimmyUI's own yet is a new install.
	local w2, ns2 = load({ fresh = true }, { craft = { schema = 2, settings = {} } })
	eq(ns2.db.setupDone, false)
	eq(ns2.db.xpBar, false)
	w2:Advance(1)
	ok(ns2.Wizard.IsShown())
end)

test("wizard: half a second after the loading screen, not in combat", function()
	local w, ns = Fresh()
	w:Advance(0.4)
	ok(not ns.Wizard.IsShown(), "not yet")
	w:Advance(0.2)
	ok(ns.Wizard.IsShown())
	local dimmer = w.env.TimmyUISetup
	eq(dimmer:GetFrameStrata(), "FULLSCREEN_DIALOG")
	same(dimmer:GetRegions().color, { 0, 0, 0, 0.5 }, "the screen dimmed behind it")
	w:EnterCombat()
	ok(not ns.Wizard.IsShown(), "out of a fight's way")
	w:LeaveCombat()
	w:Advance(0.6)
	ok(ns.Wizard.IsShown(), "back after it")
	local w2, ns2 = load({ fresh = true, reload = true })
	w2:EnterCombat()
	w2:Advance(1)
	ok(not ns2.Wizard.IsShown(), "logged in during a fight: waits")
	w2:LeaveCombat()
	w2:Advance(0.6)
	ok(ns2.Wizard.IsShown())
end)

test("wizard: welcome, two pages of feature cards, then a summary; Back and Next", function()
	local w, ns = Fresh()
	w:Advance(1)
	local state = State(ns)
	eq(state.title, "Welcome to Grey Tools")
	ok(not state.back:IsShown(), "nothing to go back to")
	eq(state.next:GetText(), "Next")
	Next(ns)
	eq(State(ns).step, 2)
	eq(State(ns).title, "Pick your features")
	local names = {}
	for _, card in ipairs(state.cards) do
		names[#names + 1] = card.spec.name .. " " .. card.count:GetText()
	end
	same(names, {
		"Alerts & Combat 0 / 3",
		"Travel 0 / 3",
		"Questing 0 / 4",
		"Interface 1 / 5",
		"Dungeons & Raids 0 / 7",
		"Social 0 / 2",
		"Economy 0 / 6",
	}, "no Dungeon Tracker row without DungeonJournal; the minimap button starts on")
	-- Every card fits on its page (768 high, less the 150 of the header and the 96 of the footer).
	for _, card in ipairs(state.cards) do
		local top = -card.frame.points[1][5]
		ok(top + card.frame.h <= 768 - 150 - 96, card.spec.name .. " fits on its page")
	end
	ok(state.pages[2]:IsShown() and not state.pages[3]:IsShown())
	ok(state.back:IsShown())
	state.back:Click()
	eq(State(ns).step, 1)
	Box(ns, "minimapButton"):Click()
	Next(ns, 3)
	eq(State(ns).step, 4)
	eq(State(ns).next:GetText(), "Finish")
	eq(State(ns).summary, ns.L.WIZARD_DONE_NONE)
end)

test("wizard: Check All and Uncheck All a card; a click on a feature's name ticks it", function()
	local w, ns = Fresh({ dungeonJournal = true })
	w:Advance(1)
	local card = Card(ns, "Dungeons & Raids")
	eq(card.count:GetText(), "0 / 8", "with DungeonJournal, its tracker too")
	for _, each in ipairs(State(ns).cards) do
		ok(-each.frame.points[1][5] + each.frame.h <= 768 - 150 - 96, each.spec.name .. " fits on its page")
	end
	card.all:Click()
	eq(card.count:GetText(), "8 / 8")
	ok(Box(ns, "buffs"):GetChecked())
	ok(Box(ns, "lootCouncilRun"):GetChecked())
	card.none:Click()
	eq(card.count:GetText(), "0 / 8")
	local row = Box(ns, "lootRolls"):GetParent()
	row.scripts.OnMouseUp(row, "LeftButton")
	ok(Box(ns, "lootRolls"):GetChecked())
	eq(card.count:GetText(), "1 / 8")
	w:Hover(row)
	local title, body = ns.Widgets.TipShown()
	eq(title, "Loot roll panel")
	eq(body, ns.L.OPTION_LOOT_ROLLS_TOOLTIP, "what it does")
	eq(ns.db.lootRolls, false, "nothing changes before Finish")
end)

test("wizard: Finish switches the ticked features on at once", function()
	local w, ns = Fresh()
	w:Advance(1)
	for _, id in ipairs({ "combat", "flightLabels", "xpBar", "lootRolls", "pricesTab", "tipIDs" }) do
		Box(ns, id):Click()
	end
	Next(ns, 3)
	eq(
		State(ns).summary,
		"On after Finish: Combat messages, Flight path labels, XP bar, Minimap button, Tooltip IDs, Loot roll panel, Prices tab."
	)
	w.printed = {}
	Next(ns)
	ok(not ns.Wizard.IsShown())
	eq(ns.db.setupDone, true)
	for _, key in ipairs({ "flightLabels", "xpBar", "lootRolls", "tipIDs" }) do
		eq(ns.db[key], true, key)
	end
	eq(ns.db.waypoints, false, "unticked: still off")
	eq(ns.Craft.Database.Get("pricesTab"), true, "Professions too")
	ok(ns.Rules()[1].enabled and ns.Rules()[2].enabled, "both combat messages")
	eq(w.printed[1], "|cff4fb3ffGrey Tools|r: 7 features on. /grey opens the settings.")
	w:EnterCombat()
	same(w:FeedTexts(), { "+Combat" }, "on without a reload")
	w:LeaveCombat()
	w:LoadingScreen()
	w:Advance(5)
	ok(not ns.Wizard.IsShown(), "done: not again")
end)

test("wizard: Skip setup changes nothing and says how to come back", function()
	local w, ns = Fresh()
	w:Advance(1)
	eq(State(ns).skip.text:GetText(), "Skip setup")
	Box(ns, "xpBar"):Click()
	w.printed = {}
	State(ns).skip:Click()
	ok(not ns.Wizard.IsShown())
	eq(ns.db.setupDone, true)
	eq(ns.db.xpBar, false, "a tick without Finish changes nothing")
	eq(ns.db.minimapButton, true, "the way to the settings stays")
	eq(w.printed[1], "|cff4fb3ffGrey Tools|r: " .. ns.L.WIZARD_SKIPPED)
	w:LoadingScreen()
	w:Advance(5)
	ok(not ns.Wizard.IsShown())
end)

test("wizard: /timmy setup opens it ticked as things are, to switch features off too", function()
	local w, ns = load()
	w:Timmy("setup")
	ok(ns.Wizard.IsShown())
	ok(Box(ns, "flightLabels"):GetChecked(), "on: ticked")
	ok(Box(ns, "combat"):GetChecked())
	ok(not Box(ns, "killFeed"):GetChecked(), "off: not")
	eq(State(ns).skip.text:GetText(), "Cancel", "set up before: Cancel, not Skip")
	Box(ns, "flightLabels"):Click()
	Box(ns, "killFeed"):Click()
	Box(ns, "combat"):Click()
	Next(ns, 3)
	w.printed = {}
	Next(ns)
	eq(ns.db.flightLabels, false, "switched off")
	eq(ns.db.killFeed, true)
	ok(not ns.Rules()[1].enabled and not ns.Rules()[2].enabled, "combat messages off")
	w:Timmy("setup")
	State(ns).skip:Click()
	eq(#w.printed, 1, "Cancel says nothing")
	ok(not ns.Wizard.IsShown())
	w:EnterCombat()
	w.printed = {}
	w:Slash("setup")
	ok(not ns.Wizard.IsShown(), "not in combat")
	eq(w.printed[1], "|cff4fb3ffGrey Tools|r: The settings open after combat.")
end)

test("wizard: Combat messages brings back a deleted one; the settings window closes for it", function()
	local w, ns = load()
	ns.RemoveRule(2)
	ns.UpdateRule(1, { enabled = false })
	ns.Window.Open()
	w:Timmy("setup")
	ok(not ns.Window.IsShown(), "the window makes way")
	ok(not Box(ns, "combat"):GetChecked())
	Box(ns, "combat"):Click()
	ns.Wizard.Finish()
	eq(#ns.Rules(), 2)
	eq(ns.Rules()[2].event, "combatEnd", "-Combat is back")
	ok(ns.Rules()[1].enabled and ns.Rules()[2].enabled)
	local special = false
	for _, name in ipairs(w.env.UISpecialFrames) do
		special = special or name == "TimmyUISetup"
	end
	ok(special, "Escape puts it off")
end)
