-- The settings window, the mover and slash commands.

test("settings: a window with the pages by group, Messages on an Alerts tab", function()
	local w, ns = load()
	ok(ns.Window.Open())
	local groups = {}
	for _, group in ipairs(ns.SettingsPages.GROUPS) do
		groups[#groups + 1] = group.name
	end
	same(groups, { "Alerts & Combat", "Travel", "Questing", "Dungeons & Raids", "Social", "Economy", "Interface" })
	for _, key in ipairs({
		"alerts",
		"pvp",
		"flightPath",
		"waypoints",
		"quests",
		"xpBar",
		"dungeons",
		"buffs",
		"loot",
		"guild",
		"professions",
		"mail",
		"general",
		"tooltips",
		"misc",
		"performance",
	}) do
		ok(ns.Window.SidebarRow(key), key .. " in the sidebar")
	end
	eq(ns.Window.Current(), "alerts", "it opens on the first page")
	local hold = Option(w, "alerts", "hold")
	eq(hold.kind, "slider")
	eq(hold:Format(2.5), "2.5 s")
	eq(Option(w, "alerts", "icons").kind, "toggle")
	eq(#Option(w, "alerts", "outline"):Choices(), 3)
	local tabs = {}
	for _, tab in ipairs(ns.Window.Tabs()) do
		tabs[#tabs + 1] = tab.text:GetText()
	end
	same(tabs, { "Settings", "Messages" })
	ok(PageButton(w, "alerts", "Move") and PageButton(w, "alerts", "Reset") and PageButton(w, "alerts", "Test"))
	ok(Option(w, "general", "font"), "the font on General")
	ok(Option(w, "pvp", "killFeed"), "kill feed on PvP")
	ok(Option(w, "flightPath", "flightLabels"), "flight labels on Flight Path")
	ok(Option(w, "professions", "showCosts"), "the former Craft Forever settings on Professions")
	eq(ns.Craft.TITLE, "Professions")
	ok(Option(w, "misc", "muteErrors"), "muting on Misc")
	ok(Option(w, "quests", "questShare"), "auto share on Quests")
end)

test("settings: values go through validation; changes made elsewhere show at once", function()
	local w, ns = load()
	local size = Option(w, "alerts", "fontSize")
	size:SetValue(28)
	eq(ns.db.fontSize, 28)
	size:SetValue(500)
	eq(ns.db.fontSize, 48, "clamped")
	size.slider:Drag(30)
	eq(ns.db.fontSize, 30, "dragged")
	local hold = Option(w, "alerts", "hold")
	ns.Set("hold", 6)
	eq(hold.box:GetText(), "6.0 s", "the window shows the new value")
	eq(hold.slider:GetValue(), 6)
	hold.box:SetFocus()
	hold.box:SetText("2,5")
	hold.box:ClearFocus()
	eq(ns.db.hold, 2.5, "a value typed in its box")
	hold.box:SetFocus()
	hold.box:SetText("7")
	hold.box.scripts.OnEscapePressed(hold.box)
	eq(ns.db.hold, 2.5, "Escape keeps the value")
	eq(hold.box:GetText(), "2.5 s")
end)

test("Move button and /stf move unlock the feed; right-click locks it", function()
	local w, ns = load()
	local box = ns.Feed.Root().children[3]
	ok(not box:IsShown(), "hidden at first")
	PageButton(w, "alerts", "Move"):Click()
	ok(box:IsShown(), "shown")
	ok(ns.Mover.IsUnlocked())
	ok(not ns.Window.IsShown(), "the settings make way")
	box.scripts.OnMouseUp(box, "RightButton")
	ok(not box:IsShown(), "locked")
	w:Slash("move")
	ok(box:IsShown())
	w:Slash("lock")
	ok(not box:IsShown())
end)

test("Blizzard's Edit Mode shows the mover while it is open", function()
	local w, ns = load()
	ok(w.callbacks["EditMode.Enter"], "listens for Edit Mode")
	local box = ns.Feed.Root().children[3]
	w:Trigger("EditMode.Enter")
	ok(box:IsShown(), "shown in Edit Mode")
	box.scripts.OnMouseUp(box, "RightButton")
	ok(box:IsShown(), "right-click doesn't lock Edit Mode")
	w:Trigger("EditMode.Exit")
	ok(not box:IsShown(), "hidden after")
end)

test("dragging saves the new spot as an offset from the screen centre", function()
	local _, ns = load()
	local root = ns.Feed.Root()
	local box = root.children[3]
	ns.Mover.Unlock()
	box.scripts.OnDragStart(box)
	ok(root.moving, "moving")
	root.center = { 960 + 140, 540 + 75.4 }
	box.scripts.OnDragStop(box)
	eq(ns.db.x, 140)
	eq(ns.db.y, 75)
	eq(root.points[1][4], 140, "re-anchored to the centre")
	eq(box.coords.text, "140, 75")
end)

test("arrow keys nudge the feed while pointed at, not in combat", function()
	local w, ns = load()
	local box = ns.Feed.Root().children[3]
	ns.Mover.Unlock()
	box.scripts.OnEnter(box)
	ok(box.keyboard, "keyboard on")
	box.scripts.OnKeyDown(box, "UP")
	eq(ns.db.y, -119)
	eq(box.propagate, false, "arrow keys kept")
	w.shift = true
	box.scripts.OnKeyDown(box, "LEFT")
	eq(ns.db.x, -10)
	box.scripts.OnKeyDown(box, "W")
	eq(box.propagate, true, "other keys pass on")
	box.scripts.OnKeyDown(box, "UP")
	eq(box.propagate, false)
	w:EnterCombat()
	eq(box.keyboard, false, "capture ends as combat starts, so no keys get stuck")
	box.scripts.OnLeave(box)
	box.scripts.OnEnter(box)
	eq(box.keyboard, false, "and stays off in combat")
	w:LeaveCombat()
	box.scripts.OnEnter(box)
	eq(box.keyboard, true, "back after combat")
end)

test("mover samples show where each lane is", function()
	local _, ns = load()
	ns.AddRule({ event = "buffGained", spells = { 10060 }, text = "PI'd!" })
	ns.Mover.Unlock()
	local box = ns.Feed.Root().children[3]
	eq(box.eventRow.text.text, "+Combat")
	eq(box.gainedRow.text.text, "PI'd!")
	eq(box.eventRow.points[1][1], "BOTTOM", "events above")
	eq(box.gainedRow.points[1][1], "TOP", "gained below")
	ns.Set("grow", "DOWN")
	eq(box.eventRow.points[1][1], "TOP")
	eq(box.gainedRow.points[1][1], "BOTTOM")
end)

test("/stf add, list and remove", function()
	local w, ns = load()
	w:Slash("add gained 10060 PI'd!")
	eq(#ns.Rules(), 3)
	eq(ns.Rules()[3].event, "buffGained")
	same(ns.Rules()[3].spells, { 10060 })
	eq(ns.Rules()[3].text, "PI'd!")
	w:Slash("add expired 1459, 10157")
	same(ns.Rules()[4].spells, { 1459, 10157 })
	eq(ns.Rules()[4].text, "")
	w:Slash("add sometimes 5")
	eq(#ns.Rules(), 4, "bad kind refused")
	w.printed = {}
	w:Slash("list")
	eq(#w.printed, 5, "header + 4")
	ok(w.printed[5]:find("Arcane Intellect", 1, true), "default text listed")
	w:Slash("remove 3")
	eq(#ns.Rules(), 3)
	w:Slash("remove 99")
	ok(w.printed[#w.printed]:find("No message number 99", 1, true))
end)

test("/stf buffs lists buffs with IDs, but not in combat", function()
	local w = load()
	w:GainAura(10060)
	w:GainAura(1459)
	w.printed = {}
	w:Slash("buffs")
	same(w.printed, {
		"|cff4fb3ffGrey Tools|r: Your buffs (spell ID - name):",
		"  10060 - Power Infusion",
		"  1459 - Arcane Intellect",
	})
	w:EnterCombat()
	w.printed = {}
	w:Slash("buffs")
	ok(w.printed[1]:find("hidden during combat", 1, true))
end)

test("a broken options page leaves the feed and the commands working", function()
	local w = load({ brokenSettings = true })
	eq(#w.errors, 1, "the failure is reported")
	forgetErrors(w)
	w:EnterCombat()
	same(w:FeedTexts(), { "+Combat" })
	w:Slash("add gained 10060 PI")
	w:GainAura(10060)
	w:Advance(5)
	w:LoseAura(10060)
	w:GainAura(10060)
	same(w:GainedTexts(), {}, "secret: waits for combat to end")
	w:LeaveCombat()
	w:Advance(0.1)
	w:LoseAura(10060)
	w:GainAura(10060)
	same(w:GainedTexts(), { "|T135939:0:0:0:0:64:64:5:59:5:59|t PI" })
end)

test("/stf status reports what the game allows", function()
	local w, ns = load()
	ns.AddRule({ event = "buffGained", spells = { 10060 } })
	w.printed = {}
	w:Slash("status")
	ok(
		w.printed[1]:find(
			"version 0.1.0-test; aura display yes; fade by buff age (alpha); aura data hidden now no",
			1,
			true
		),
		w.printed[1]
	)
	w:EnterCombat()
	w.printed = {}
	w:Slash("status")
	ok(w.printed[1]:find("aura data hidden now yes", 1, true))
end)

test("/stf and /timmy open the settings; unknown words print help", function()
	local w, ns = load()
	w:Slash("")
	ok(ns.Window.IsShown())
	ns.Window.Close()
	w:Timmy("")
	ok(ns.Window.IsShown(), "/timmy opens it")
	w:Timmy("")
	ok(not ns.Window.IsShown(), "and closes it")
	w.printed = {}
	w:Slash("what")
	ok(#w.printed >= 5, "help lines")
	w.printed = {}
	w:Timmy("what")
	ok(#w.printed >= 5, "/timmy takes the commands too")
	w:EnterCombat()
	w.printed = {}
	w:Slash("")
	ok(not ns.Window.IsShown(), "not in combat")
	eq(w.printed[1], "|cff4fb3ffGrey Tools|r: The settings open after combat.")
end)

------------------------------------------------------------------------------
-- Messages page

local function Page(w)
	OpenTab(w, "alerts", "messages")
	return w.ns.MessagesPage.Page()
end

test("messages page: one row per message, filled in", function()
	local w, ns = load()
	ns.AddRule({ event = "buffGained", spells = { 10060, 1459 }, text = "" })
	Page(w)
	local rows = ns.MessagesPage.Rows()
	eq(#rows, 3)
	eq(rows[1].event:GetText(), "Combat starts")
	ok(not rows[1].spells:IsShown(), "no spell IDs for combat messages")
	eq(rows[1].text.text, "+Combat")
	eq(rows[3].event:GetText(), "Buff gained")
	eq(rows[3].spells.text, "10060, 1459")
	eq(rows[3].icon.texture, 135939)
	eq(rows[3].text.text, "")
	eq(rows[3].text.Instructions.text, "Default: +Power Infusion")
	ok(rows[3].enabled:GetChecked(), "enabled")
end)

test("messages page: typing commits on Enter, Escape reverts", function()
	local w, ns = load()
	ns.AddRule({ event = "buffGained", spells = { 10060 }, text = "" })
	Page(w)
	local row = ns.MessagesPage.Rows()[3]
	row.spells:SetFocus()
	row.spells:SetText("1459 abc 23028")
	row.spells.scripts.OnEnterPressed(row.spells)
	same(ns.Rules()[3].spells, { 1459, 23028 })
	eq(row.spells.text, "1459, 23028", "tidied")
	row.text:SetFocus()
	row.text:SetText("AI!")
	row.text.scripts.OnEnterPressed(row.text)
	eq(ns.Rules()[3].text, "AI!")
	row.text:SetFocus()
	row.text:SetText("oops")
	row.text.scripts.OnEscapePressed(row.text)
	eq(ns.Rules()[3].text, "AI!", "unchanged")
	eq(row.text.text, "AI!", "box reverted")
	row.spells:SetFocus()
	row.spells:SetText("999999")
	row.spells:ClearFocus()
	eq(row.spells.textColor[2], 0.35, "unknown ID in red")
end)

test("messages page: event, on/off, colour, remove and add", function()
	local w, ns = load()
	Page(w)
	local rows = ns.MessagesPage.Rows()
	rows[2].event:Pick("buffExpired")
	eq(ns.Rules()[2].event, "buffExpired")
	ok(rows[2].spells:IsShown(), "spell IDs appear")
	rows[1].enabled:Click()
	eq(ns.Rules()[1].enabled, false)
	rows[1].swatch:Click("LeftButton")
	w.pickedColor = { 0, 1, 0 }
	w.env.ColorPickerFrame.info.swatchFunc()
	eq(ns.Rules()[1].color, "00ff00")
	w.env.ColorPickerFrame.info.cancelFunc({ r = 1, g = 0, b = 0 })
	eq(ns.Rules()[1].color, "ff0000")
	rows[1].swatch:Click("RightButton")
	eq(ns.Rules()[1].color, nil, "back to default")
	rows[1].remove:Click()
	eq(#ns.Rules(), 1)
	ok(not rows[2]:IsShown(), "spare row hidden")
	eq(rows[1].event:GetText(), "Buff expired", "rows follow their messages")
	local page = ns.MessagesPage.Page()
	local add
	for _, child in ipairs(page.children) do
		if child.text == "Add message" then
			add = child
		end
	end
	add:Click()
	eq(#ns.Rules(), 2)
	ok(rows[2]:IsShown())
	ok(rows[2].spells:HasFocus(), "ready for spell IDs")
end)

test("messages page: removing a row while typing in it drops the edit", function()
	local w, ns = load()
	ns.AddRule({ event = "buffGained", spells = { 10060 }, text = "PI" })
	Page(w)
	local row = ns.MessagesPage.Rows()[2]
	row.text:SetFocus()
	row.text:SetText("half typed")
	row.remove:Click()
	eq(#ns.Rules(), 2)
	eq(ns.Rules()[2].text, "PI", "the message that moved up kept its text")
	eq(row.text.text, "PI")
end)

test("messages page: up and down arrows reorder messages", function()
	local w, ns = load()
	ns.AddRule({ event = "buffGained", spells = { 10060 }, text = "PI" })
	Page(w)
	local rows = ns.MessagesPage.Rows()
	eq(rows[1].up.enabled, false, "first row can't go up")
	eq(rows[3].down.enabled, false, "last row can't go down")
	rows[3].up:Click()
	eq(ns.Rules()[2].text, "PI")
	eq(rows[2].text.text, "PI", "the page follows")
	rows[2].down:Click()
	eq(ns.Rules()[3].text, "PI")
	ok(not ns.MoveRule(3, 1), "nothing below the last")
end)
