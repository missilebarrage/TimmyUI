-- Trinkets: the bar, its list, the ready alerts, keys, and their settings page.

local HERO = 19950 -- Zandalarian Hero Charm
local EARTH = 21180 -- Earthstrike
local FLASK = 20130 -- Diamond Flask
local HOJ = 11815 -- Hand of Justice: no Use
local GEM = 19341 -- Lifegiving Gem

local function Trinkets(options, sv)
	options = options or {}
	options.equipped = options.equipped or { [13] = EARTH, [14] = HOJ }
	options.bagItems = options.bagItems or { HERO, FLASK }
	options.screen = options.screen or { 1366, 768 } -- a UI unit is a pixel
	sv = sv or {}
	if sv.trinkets == nil then
		sv.trinkets = true
	end
	return load(options, sv)
end

local function Said(w, text)
	for _, line in ipairs(w.printed) do
		if line:find(text, 1, true) then
			return true
		end
	end
	return false
end

local function Bar(ns)
	return ns.TrinketBar.Frames()
end

-- Where each button starts and ends on the screen, in its pixels: from the left, or from the top for one
-- above the other: { { from, to }, { from, to } }.
local function OnScreen(w, ns)
	local bar, buttons, anchor = Bar(ns)
	local function Pixels(frame)
		return frame:GetEffectiveScale() * w.screen[2] / 768
	end
	local x, y = anchor:GetCenter()
	local point, out = bar.points[1], {}
	eq(point[1], "CENTER")
	eq(point[2], anchor)
	for index, slot in ipairs({ 13, 14 }) do
		local place = buttons[slot].points[1]
		local from
		if place[1] == "LEFT" then
			from = x * Pixels(anchor) + (point[4] - bar.w / 2 + place[4]) * Pixels(bar)
		else
			from = -(y * Pixels(anchor) + (point[5] + bar.h / 2 + place[5]) * Pixels(bar))
		end
		out[index] = { from, from + buttons[slot].w * Pixels(bar) }
	end
	return out
end

-- The list's shown cells' item IDs, in order.
local function Listed(ns)
	local ids = {}
	local _, cells = ns.TrinketList.Frames()
	for _, cell in ipairs(cells or {}) do
		if cell:IsVisible() and cell.item then
			ids[#ids + 1] = cell.item.id
		end
	end
	return ids
end

local function Cell(ns, id)
	local _, cells = ns.TrinketList.Frames()
	for _, cell in ipairs(cells or {}) do
		if cell:IsVisible() and cell.item and cell.item.id == id then
			return cell
		end
	end
end

-- The tooltip's calls since `from` named `method`.
local function TipCalls(w, method, from)
	local found = {}
	for index = from or 1, #w.tooltip do
		if w.tooltip[index][1] == method then
			found[#found + 1] = w.tooltip[index]
		end
	end
	return found
end

------------------------------------------------------------------------------
-- The bar

test("trinket bar: two secure buttons that use the trinkets on a left-click only", function()
	local w, ns = Trinkets()
	local bar, buttons = Bar(ns)
	ok(bar:IsVisible(), "shown")
	eq(buttons[13]:GetName(), "TimmyUITrinket13")
	eq(buttons[13]:GetAttribute("*type1"), "macro")
	eq(buttons[13]:GetAttribute("*macrotext1"), "/use 13")
	eq(buttons[14]:GetAttribute("*macrotext1"), "/use 14")
	eq(buttons[13]:GetAttribute("type"), nil, "a plain type would use it on a right-click too")
	same(buttons[13].clickButtons, { "AnyUp", "AnyDown" }, "keys and the mouse, whatever the key-down option")
	buttons[13]:Press("LeftButton")
	buttons[14]:Press("LeftButton")
	same(w.secureActions, { "/use 13", "/use 14" })
	buttons[13]:Press("RightButton")
	eq(#w.secureActions, 2, "the right button never uses it")
	eq(buttons[13].icon:GetTexture(), 100000 + EARTH)
	w:Equip(14, nil)
	eq(buttons[14].icon:GetTexture(), "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket", "an empty slot")
	same(buttons[13].icon.texCoord, { 0.07, 0.93, 0.07, 0.93 }, "the icon's edge cropped")
end)

test("trinket bar: horizontal or vertical, its size, background and place", function()
	local w, ns = Trinkets()
	local bar, buttons, anchor = Bar(ns)
	same({ bar.w, bar.h }, { 84, 44 }, "two 36 px buttons, 4 apart, 4 inside the edge")
	eq(buttons[14].points[1][1], "LEFT")
	eq(buttons[14].points[1][4], 44)
	ns.Set("trinketLayout", "VERTICAL")
	same({ bar.w, bar.h }, { 44, 84 })
	eq(buttons[14].points[1][1], "TOP")
	ns.Set("trinketScale", 150)
	eq(bar.scale, 1.5)
	same({ anchor.w, anchor.h }, { 66, 124 }, "the mover's box covers it; the space doesn't grow with the bar")
	ok(not bar.background:IsShown(), "no background unless asked")
	ns.Set("trinketBackground", true)
	ok(bar.background:IsShown())
	eq(anchor.points[1][5], -300, "below the middle of the screen")
	ok(anchor.dontSave, "its place is the profile's: the game keeps no copy")
	ns.Set("trinketY", -200)
	eq(anchor.points[1][5], -200)
	ns.TrinketBar.ResetPosition()
	eq(ns.db.trinketY, -300)
	eq(#w.errors, 0)
end)

test("trinket bar: the spacing is in screen pixels, whatever the scales and wherever the bar is", function()
	for _, case in ipairs({
		{ screen = { 3440, 1440 }, ui = 768 / 1440 }, -- pixel perfect, as EllesmereUI sets it
		{ screen = { 1920, 1080 }, ui = 1 },
		{ screen = { 2560, 1440 }, ui = 0.64 },
		{ screen = { 3840, 2160 }, ui = 0.71 },
	}) do
		local w, ns = Trinkets({ screen = case.screen })
		w.env.UIParent:SetScale(case.ui)
		for _, layout in ipairs({ "HORIZONTAL", "VERTICAL" }) do
			ns.Set("trinketLayout", layout)
			for _, size in ipairs({ 100, 115, 150 }) do
				ns.Set("trinketScale", size)
				for number, gap in ipairs({ 0, 1, 2, 5, 40 }) do
					ns.Set("trinketGap", gap)
					ns.Set("trinketX", 7 * number)
					ns.Set("trinketY", -300 - 13 * number)
					local what = ("%d px, %s, bar %d%%, UI %.2f"):format(gap, layout, size, case.ui)
					local first, second = unpack(OnScreen(w, ns))
					near(second[1] - first[2], gap, what)
					near(first[1], math.floor(first[1] + 0.5), what .. ": on a whole pixel", 1e-6)
				end
			end
		end
		eq(#w.errors, 0)
	end
end)

test("trinket bar: the UI scale changes without an event: laid out again a moment later, not in combat", function()
	local w, ns = Trinkets({ screen = { 3440, 1440 } })
	ns.Set("trinketGap", 1)
	local function Gap()
		local first, second = unpack(OnScreen(w, ns))
		return second[1] - first[2]
	end
	near(Gap(), 1)
	w.env.UIParent:SetScale(0.5)
	near(Gap(), 0.5, "not yet")
	w:Advance(0.3)
	near(Gap(), 1)
	w:EnterCombat()
	w.env.UIParent:SetScale(1)
	w:Advance(1)
	near(Gap(), 2, "the bar is secure")
	eq(#w.errors, 0)
	w:LeaveCombat()
	near(Gap(), 1)
	w.screen = { 1920, 1080 }
	w:Advance(0.3)
	near(Gap(), 1, "another screen")
end)

test("trinket bar: a new spacing during a fight waits for its end; the mover's box follows it", function()
	local w, ns = Trinkets()
	local bar, buttons, anchor = Bar(ns)
	eq(ns.db.trinketGap, 4, "as before there was a setting")
	w:EnterCombat()
	ns.Set("trinketGap", 0)
	eq(buttons[14].points[1][4], 44, "not now")
	eq(#w.errors, 0)
	w:LeaveCombat()
	eq(buttons[14].points[1][4], 40, "side by side, touching")
	same({ bar.w, bar.h }, { 80, 44 })
	same({ anchor.w, anchor.h }, { 80, 44 })
	ns.Mover.Unlock()
	ns.Set("trinketGap", 10)
	same({ anchor.w, anchor.h }, { 90, 44 })
	ns.Mover.Lock()
end)

test("trinket bar: a profile from before the spacing setting keeps the space it showed", function()
	for size, gap in pairs({ [100] = 4, [120] = 5, [150] = 6, [50] = 2 }) do
		local w, ns = Trinkets(nil, {
			schema = 4,
			setupDone = true,
			profiles = { Default = { trinkets = true, trinketScale = size } },
		})
		eq(ns.db.trinketGap, gap, size .. "%")
		local first, second = unpack(OnScreen(w, ns))
		near(second[1] - first[2], gap, size .. "%")
	end
	local _, ns = Trinkets(nil, {
		schema = 4,
		setupDone = true,
		profiles = { Default = { trinkets = true, trinketScale = 150, trinketGap = 1 } },
	})
	eq(ns.db.trinketGap, 1, "one that has it: its own")
end)

test("trinket bar: always, only in combat or only out of combat, by the game's visibility rule", function()
	local w, ns = Trinkets()
	local bar = Bar(ns)
	ns.Set("trinketShow", "COMBAT")
	eq(w.stateDrivers[bar].visibility, "[combat] show; hide")
	ok(not bar:IsShown(), "out of combat: hidden")
	w:EnterCombat()
	ok(bar:IsShown(), "in combat: shown by the game")
	w:LeaveCombat()
	ns.Set("trinketShow", "NOCOMBAT")
	ok(bar:IsShown())
	w:EnterCombat()
	ok(not bar:IsShown())
	w:LeaveCombat()
	ns.Set("trinketShow", "ALWAYS")
	ok(w.stateDrivers[bar].visibility == nil, "no rule")
	w:EnterCombat()
	ok(bar:IsShown())
	w:LeaveCombat()
	ns.Set("trinkets", false)
	ok(not bar:IsShown(), "switched off: gone")
	eq(#w.errors, 0)
end)

test("trinket bar: changes during a fight wait for its end (the bar is secure)", function()
	local w, ns = Trinkets()
	local bar = Bar(ns)
	w:EnterCombat()
	ns.Set("trinketScale", 80)
	ns.Set("trinketLayout", "VERTICAL")
	ns.Set("trinkets", false)
	eq(bar.scale, 1, "not now")
	ok(bar:IsShown())
	eq(#w.errors, 0, "no protected frame touched")
	w:LeaveCombat()
	eq(bar.scale, 0.8)
	same({ bar.w, bar.h }, { 44, 85 })
	ok(not bar:IsShown(), "off after the fight")
	-- Switched on during a fight with nothing built yet: built when it ends.
	local w2, ns2 = load({ equipped = { [13] = EARTH } })
	w2:EnterCombat()
	ns2.Set("trinkets", true)
	ok(Bar(ns2) == nil)
	w2:LeaveCombat()
	ok(Bar(ns2) ~= nil and Bar(ns2):IsShown(), "built after the fight")
	eq(#w2.errors, 0)
end)

test("trinket bar: logged in during a fight, it is built when the fight ends", function()
	local w = World.new({ equipped = { [13] = EARTH }, reload = true })
	w.combatLockdown = true
	w:Load(ROOT, { trinkets = true })
	ok(w.ns.TrinketBar.Frames() == nil)
	w:LeaveCombat()
	ok(w.ns.TrinketBar.Frames() ~= nil)
	eq(#w.errors, 0)
end)

test("trinket bar: opacity out of combat and in combat, full while pointed at", function()
	local w, ns = Trinkets()
	local bar, buttons = Bar(ns)
	ns.Set("trinketAlpha", 50)
	eq(bar.alpha, 0.5)
	ns.Set("trinketCombatAlpha", 20)
	w:EnterCombat()
	eq(bar.alpha, 0.2)
	w:Hover(buttons[13])
	eq(bar.alpha, 1, "pointed at")
	w:Hover(nil)
	w:Advance(0.5)
	eq(bar.alpha, 0.2)
	w:LeaveCombat()
	eq(bar.alpha, 0.5)
end)

test("trinket bar: cooldowns with TimmyUI's numbers", function()
	local w, ns = Trinkets()
	local _, buttons = Bar(ns)
	local TimeText = ns.TrinketBar.TimeText
	eq(TimeText(905), "16m")
	eq(TimeText(600), "10m")
	eq(TimeText(599.5), "10:00")
	eq(TimeText(61), "1:01")
	eq(TimeText(42.2), "43")
	w:UseItem(EARTH, 120)
	same(buttons[13].cooldown.shownCooldown, { w.now, 120 })
	eq(buttons[13].time:GetText(), "2:00")
	w:Advance(61)
	ns.TrinketBar.Refresh()
	eq(buttons[13].time:GetText(), "59")
	ns.Set("trinketNumbers", false)
	eq(buttons[13].time:GetText(), "", "numbers off: the swipe only")
	w:Advance(60)
	ok(buttons[13].cooldown.shownCooldown == nil, "over")
	w:UseItem(EARTH, 1)
	ok(buttons[13].cooldown.shownCooldown == nil, "a wand's or a shot's lock isn't a cooldown")
	w.itemCooldownsSecret = true
	w:UseItem(EARTH, 120)
	ok(buttons[13].cooldown.shownCooldown == nil, "hidden: none shown")
	eq(#w.errors, 0)
end)

test("trinket bar: the key that uses each trinket", function()
	local w, ns = Trinkets()
	local _, buttons = Bar(ns)
	w:Bind("CLICK TimmyUITrinket13:LeftButton", "F")
	w:Advance(0.5)
	eq(buttons[13].key:GetText(), "F", "its own key")
	-- An action bar button with the trinket, or a macro for the slot.
	local first = w.env.CreateFrame("CheckButton", "ActionButton1", w.env.UIParent)
	first.action = 1
	local second = w.env.CreateFrame("CheckButton", "ActionButton2", w.env.UIParent)
	second.action = 2
	w.actions[2] = { "macro", 5 }
	w.macros[5] = { name = "Bottom", body = "/cast Frostbolt\n/use [mod:shift] 14" }
	w.bindings.ACTIONBUTTON2 = "2"
	w:Fire("ACTIONBAR_SLOT_CHANGED", 2)
	w:Advance(0.5)
	eq(buttons[14].key:GetText(), "2", "a /use 14 macro on the bar")
	w.actions[1] = { "item", EARTH }
	w.bindings.ACTIONBUTTON1 = "1"
	w:Bind("CLICK TimmyUITrinket13:LeftButton", nil)
	w:Advance(0.5)
	eq(buttons[13].key:GetText(), "1", "the worn trinket on the bar")
	-- EllesmereUI's bars: their buttons know their binding.
	w.actions[2] = nil
	w.bindings.ACTIONBUTTON2 = nil
	local eab = w.env.CreateFrame("CheckButton", "EABButton1", w.env.UIParent)
	eab:SetAttribute("action", 61)
	eab.commandName = "MULTIACTIONBAR1BUTTON1"
	w.actions[61] = { "macro", 6 }
	w.macros[6] = { name = "Trinket", body = "/use 14" }
	w.bindings.MULTIACTIONBAR1BUTTON1 = "SHIFT-2"
	w:Fire("UPDATE_BINDINGS")
	w:Advance(0.5)
	eq(buttons[14].key:GetText(), "SHIFT-2")
	ns.Set("trinketKeys", false)
	eq(buttons[13].key:GetText(), "", "keys off")
	ok(ns.TrinketBar.MacroUsesSlot("/use 13", 13))
	ok(not ns.TrinketBar.MacroUsesSlot("/use 13", 14))
	ok(not ns.TrinketBar.MacroUsesSlot("/use 113", 13))
	ok(ns.TrinketBar.MacroUsesSlot("#show\n/use [combat] 13; 14", 14))
	eq(w.env["BINDING_NAME_CLICK TimmyUITrinket13:LeftButton"], "Use the top trinket")
	eq(w.env.BINDING_CATEGORY_TIMMYUI, "Grey Tools")
end)

test("trinket bar: shows the swap waiting for a slot, the rotation and the lock", function()
	local w, ns = Trinkets()
	local _, buttons = Bar(ns)
	ok(not buttons[13].incoming:IsShown())
	w:EnterCombat()
	ns.TrinketSwap.Equip(ns.TrinketItems.FindInBags(HERO), 13, "hand")
	ok(buttons[13].incoming:IsShown(), "the waiting swap")
	eq(buttons[13].incoming.icon:GetTexture(), 100000 + HERO, "the incoming trinket")
	w:LeaveCombat()
	ok(not buttons[13].incoming:IsShown())
	ns.TrinketRotation.Add(13, FLASK)
	ns.TrinketRotation.SetOn(true)
	ok(buttons[13].arrows:IsShown(), "the rotation runs")
	ok(buttons[13].lock:IsShown(), "it holds the charm you put on")
	buttons[13].lock:Click()
	ok(not buttons[13].lock:IsShown(), "let go")
end)

test("trinket bar: Shift+drag moves it (unless locked or in combat); so does Move frames", function()
	local w, ns = Trinkets()
	local _, buttons, anchor = Bar(ns)
	buttons[13].scripts.OnDragStart(buttons[13])
	ok(not anchor.moving, "without Shift: nothing")
	w:Shift(true)
	buttons[13].scripts.OnDragStart(buttons[13])
	ok(anchor.moving)
	anchor.center = { 960 + 200, 540 - 150 }
	buttons[13].scripts.OnDragStop(buttons[13])
	eq(ns.db.trinketX, 200)
	eq(ns.db.trinketY, -150)
	ns.Set("trinketLocked", true)
	buttons[13].scripts.OnDragStart(buttons[13])
	ok(not anchor.moving, "locked")
	ns.Set("trinketLocked", false)
	w:EnterCombat()
	buttons[13].scripts.OnDragStart(buttons[13])
	ok(not anchor.moving, "not in combat")
	w:LeaveCombat()
	w:Shift(false)
	w:Slash("move")
	local box
	for _, child in ipairs(anchor.children) do
		box = box or (child.spec and child)
	end
	ok(box and box:IsShown(), "a box over it while frames move")
	eq(box.label:GetText(), "Trinket bar")
	ns.Set("trinkets", false)
	ok(not box:IsShown(), "none while it is off")
end)

------------------------------------------------------------------------------
-- The list

test("trinket list: opens on hover, the slot's trinket first then by name; closes after the mouse leaves", function()
	local w, ns = Trinkets()
	local _, buttons = Bar(ns)
	w:Hover(buttons[13])
	ok(ns.TrinketList.IsOpen(13))
	same(Listed(ns), { EARTH, FLASK, HOJ, HERO }, "Earthstrike (the slot's), then by name")
	local cell = Cell(ns, HOJ)
	ok(cell.icon:IsDesaturated(), "a worn one greyed")
	ok(not Cell(ns, FLASK).icon:IsDesaturated())
	w:Hover(cell)
	w:Advance(0.5)
	ok(ns.TrinketList.IsOpen(), "the mouse went onto the list")
	w:Hover(nil)
	w:Advance(0.2)
	ok(ns.TrinketList.IsOpen(), "not at once")
	w:Advance(0.2)
	ok(not ns.TrinketList.IsOpen(), "closed a moment after")
	w:Hover(buttons[14])
	same(Listed(ns), { HOJ, FLASK, EARTH, HERO }, "the bottom slot's list")
	buttons[14]:Press("RightButton")
	ok(ns.TrinketList.IsOpen(14), "a right-click keeps the open list")
	local special = false
	for _, name in ipairs(w.env.UISpecialFrames) do
		special = special or name == "TimmyUITrinketList"
	end
	ok(special, "Escape closes it")
end)

test("trinket list: with Shift only, or on right-click only", function()
	local w, ns = Trinkets()
	local _, buttons = Bar(ns)
	ns.Set("trinketOpen", "SHIFT")
	w:Hover(buttons[13])
	ok(not ns.TrinketList.IsOpen(), "not without Shift")
	w:Shift(true)
	ok(ns.TrinketList.IsOpen(13), "Shift pressed over the slot")
	w:Shift(false)
	w:Hover(nil)
	w:Advance(0.5)
	ns.Set("trinketOpen", "CLICK")
	w:Hover(buttons[13])
	ok(not ns.TrinketList.IsOpen())
	buttons[13]:Press("RightButton")
	ok(ns.TrinketList.IsOpen(13), "right-click opens it")
	w:Hover(nil)
	w:Advance(1)
	ok(ns.TrinketList.IsOpen(), "and it stays")
	buttons[13]:Press("RightButton")
	ok(not ns.TrinketList.IsOpen(), "a second right-click closes it")
end)

test("trinket list: click puts it on; classic clicks: left top, right bottom; in combat it waits", function()
	local w, ns = Trinkets()
	local _, buttons = Bar(ns)
	w:Hover(buttons[13])
	Cell(ns, HERO):Press("RightButton")
	eq(w.equipped[13], EARTH, "right-click does nothing")
	Cell(ns, HERO):Press("LeftButton")
	eq(w.equipped[13], HERO, "on")
	ok(not ns.TrinketList.IsOpen(), "the list closes")
	ns.Set("trinketClassic", true)
	w:Hover(nil)
	w:Hover(buttons[13])
	Cell(ns, FLASK):Press("RightButton")
	eq(w.equipped[14], FLASK, "classic right-click: the bottom slot, from the top list")
	w:Hover(nil)
	w:Hover(buttons[14])
	w:EnterCombat()
	Cell(ns, EARTH):Press("LeftButton")
	eq(ns.TrinketSwap.Waiting(13).id, EARTH, "classic left-click: the top slot, after the fight")
	w:LeaveCombat()
	eq(w.equipped[13], EARTH)
end)

test("trinket list: Alt+click puts a trinket in or out of the slot's rotation, with its place shown", function()
	local w, ns = Trinkets()
	local _, buttons = Bar(ns)
	w:Hover(buttons[13])
	w.alt = true
	Cell(ns, HERO):Press("LeftButton")
	Cell(ns, FLASK):Press("LeftButton")
	same(ns.TrinketRotation.List(13), { HERO, FLASK })
	eq(Cell(ns, HERO).rank:GetText(), "1")
	eq(Cell(ns, FLASK).rank:GetText(), "2")
	eq(Cell(ns, EARTH).rank:GetText(), "")
	ok(Said(w, "Zandalarian Hero Charm is number 1 in the top trinket rotation."))
	ok(Said(w, "The rotation isn't running there"), "a hint while it is off")
	Cell(ns, HERO):Press("LeftButton")
	same(ns.TrinketRotation.List(13), { FLASK })
	eq(Cell(ns, FLASK).rank:GetText(), "1")
	w.alt = false
	eq(w.equipped[13], EARTH, "nothing put on")
end)

test("trinket list: Shift+click links it; with Shift+click hides, hidden ones show while Shift is held", function()
	local w, ns = Trinkets()
	local _, buttons = Bar(ns)
	w:Hover(buttons[13])
	w.chatWindow = {}
	w:Shift(true)
	Cell(ns, HERO):Press("LeftButton")
	ok(w.insertedLinks[1]:find("Zandalarian Hero Charm", 1, true), "its link in chat")
	eq(w.equipped[13], EARTH)
	w:Shift(false)
	ns.Set("trinketShiftHides", true)
	w:Hover(buttons[13])
	w:Shift(true)
	Cell(ns, FLASK):Press("LeftButton")
	ok(ns.db.trinketHidden[FLASK], "hidden")
	ok(Said(w, "is hidden from your trinket lists"))
	same(Listed(ns), { EARTH, FLASK, HOJ, HERO }, "Shift held over the bar: it keeps its spot")
	w:Shift(false)
	same(Listed(ns), { EARTH, HOJ, HERO }, "gone once Shift is let go")
	w:Shift(true)
	same(Listed(ns), { EARTH, HOJ, HERO, FLASK }, "back, last, while Shift is held")
	local cell = Cell(ns, FLASK)
	near(cell.icon:GetAlpha(), 0.35, "faded")
	cell:Press("LeftButton")
	ok(not ns.db.trinketHidden[FLASK], "shown again")
	w:Shift(false)
	same(Listed(ns), { EARTH, FLASK, HOJ, HERO })
	-- Shift elsewhere (the list open on a right-click, the mouse away) shows nothing hidden.
	ns.db.trinketHidden[HERO] = true
	ns.Set("trinketOpen", "CLICK")
	w:Hover(nil)
	ns.TrinketList.Close()
	buttons[13]:Press("RightButton")
	w:Hover(nil)
	w:Shift(true)
	same(Listed(ns), { EARTH, FLASK, HOJ }, "not while the mouse is elsewhere")
	w:Shift(false)
end)

test("trinket list: hide worn trinkets; nothing to list", function()
	local w, ns = Trinkets()
	local _, buttons = Bar(ns)
	ns.Set("trinketHideWorn", true)
	w:Hover(buttons[13])
	same(Listed(ns), { FLASK, HERO })
	local w2, ns2 = Trinkets({ bagItems = {} })
	ns2.Set("trinketHideWorn", true)
	local _, buttons2 = Bar(ns2)
	w2:Hover(buttons2[13])
	local frame = ns2.TrinketList.Frames()
	ok(frame:IsShown())
	eq(frame.empty:GetText(), "No trinkets in your bags.")
	ns2.Set("trinketShiftHides", true)
	eq(#w.errors + #w2.errors, 0)
end)

test("trinket list: keep places: each keeps its spot, a swap puts the one taken off where the new one was", function()
	local w, ns = Trinkets({ guid = "Player-1-0000000C" })
	local _, buttons = Bar(ns)
	ns.Set("trinketKeepOrder", true)
	w:Hover(buttons[13])
	same(Listed(ns), { EARTH, FLASK, HOJ, HERO }, "the first time: the usual order")
	Cell(ns, FLASK):Press("LeftButton")
	eq(w.equipped[13], FLASK)
	w:Hover(nil)
	w:Hover(buttons[13])
	same(Listed(ns), { FLASK, EARTH, HOJ, HERO }, "Earthstrike took the flask's spot")
	w:PutInBag(GEM)
	w:Advance(1)
	w:Hover(nil)
	w:Advance(0.5)
	w:Hover(buttons[13])
	eq(Listed(ns)[5], GEM, "a new one goes last")
	ok(w.env.TimmyUIDB.trinketOrder["Player-1-0000000C"], "kept for the character")
end)

test("trinket list: columns, the side it opens to, its size", function()
	local w, ns = Trinkets()
	local _, buttons = Bar(ns)
	ns.Set("trinketColumns", 2)
	w:Hover(buttons[13])
	local frame = ns.TrinketList.Frames()
	same({ frame.w, frame.h }, { 84, 84 }, "four trinkets in two columns")
	eq(frame.points[1][1], "BOTTOMLEFT", "auto: up, the bar being below the middle")
	eq(frame.points[1][2], buttons[13])
	ns.Set("trinketY", 200)
	w:Hover(nil)
	w:Advance(0.5)
	w:Hover(buttons[13])
	eq(frame.points[1][1], "TOPLEFT", "above the middle: down")
	ns.Set("trinketSide", "RIGHT")
	ns.TrinketList.Refresh()
	eq(frame.points[1][3], "TOPRIGHT")
	ns.Set("trinketListScale", 50)
	ns.Set("trinketScale", 200)
	ns.TrinketList.Refresh()
	eq(frame.scale, 1, "half the bar's size")
end)

test("trinket list: item tooltips off unless asked; next to it, where the game puts them, at the mouse", function()
	local w, ns = Trinkets()
	local _, buttons = Bar(ns)
	eq(ns.db.trinketTips, "OFF", "off: they would cover the list")
	local from = #w.tooltip + 1
	w:Hover(buttons[13])
	w:Hover(Cell(ns, HERO))
	eq(#TipCalls(w, "SetOwner", from) + #TipCalls(w, "SetInventoryItem", from) + #TipCalls(w, "SetBagItem", from), 0)
	ok(ns.TrinketList.IsOpen(13), "the list shows")
	ns.Set("trinketTips", "AUTO")
	from = #w.tooltip + 1
	w:Hover(Cell(ns, FLASK))
	w:Hover(Cell(ns, HERO))
	local owned = TipCalls(w, "SetOwner", from)[1]
	eq(owned[3], "ANCHOR_RIGHT")
	local bags = TipCalls(w, "SetBagItem", from)
	same({ bags[#bags][2], bags[#bags][3] }, { w:InBags(HERO) }, "the charm's own, in the bag")
	from = #w.tooltip + 1
	w:Hover(Cell(ns, HOJ))
	eq(TipCalls(w, "SetInventoryItem", from)[1][3], 14, "a worn one: as worn")
	ns.Set("trinketTips", "MOUSE")
	from = #w.tooltip + 1
	w:Hover(Cell(ns, FLASK))
	eq(TipCalls(w, "SetOwner", from)[1][3], "ANCHOR_CURSOR")
	ns.Set("trinketTips", "GAME")
	from = #w.tooltip + 1
	w:Hover(Cell(ns, HERO))
	eq(#TipCalls(w, "SetDefaultAnchor", from), 1)
	ns.Set("trinketTips", "OFF")
	from = #w.tooltip + 1
	w:Hover(Cell(ns, FLASK))
	eq(#TipCalls(w, "SetOwner", from) + #TipCalls(w, "SetBagItem", from), 0, "none")
	ns.Set("trinketTips", "AUTO")
	from = #w.tooltip + 1
	w:Hover(buttons[14])
	eq(TipCalls(w, "SetOwner", from)[1][3], "ANCHOR_BOTTOM", "the bar's away from the list")
	eq(TipCalls(w, "SetInventoryItem", from)[1][3], 14)
end)

test("trinket list: names arrive later for trinkets the game hasn't loaded", function()
	local w, ns = Trinkets({ bagItems = { GEM } })
	local _, buttons = Bar(ns)
	w:Hover(buttons[13])
	eq(Cell(ns, GEM).item.name, nil)
	w:Advance(1)
	eq(Cell(ns, GEM).item.name, "Lifegiving Gem", "the list fills in")
end)

------------------------------------------------------------------------------
-- Ready alerts

test("trinket alerts: a trinket's cooldown over: the icon pulses, the sound, the flash, the chat line", function()
	local w, ns = Trinkets({ lsmSounds = { Ding = "Sound\\ding.ogg" } })
	local _, buttons = Bar(ns)
	ns.Set("trinketSound", "lsm:Ding")
	ns.Set("trinketChat", true)
	w:UseItem(EARTH, 120)
	w:Advance(119)
	ok(not ns.TrinketAlerts.PulseFrame() or not ns.TrinketAlerts.PulseFrame():IsShown())
	w:Advance(1.5)
	local pulse = ns.TrinketAlerts.PulseFrame()
	ok(pulse:IsShown(), "the icon in the middle")
	eq(pulse.icon:GetTexture(), 100000 + EARTH)
	eq(w.soundFiles[#w.soundFiles][1], "Sound\\ding.ogg")
	ok(Said(w, "Earthstrike is ready."))
	ok(buttons[13].flash:IsShown(), "the button flashes")
	w:Advance(1)
	ok(not buttons[13].flash:IsShown())
	w:Advance(2)
	ok(not pulse:IsShown(), "it fades away")
end)

test("trinket alerts: not for a short lock, a passive trinket or a swap; switched off in parts", function()
	local w, ns = Trinkets()
	ns.Set("trinketChat", true)
	w:UseItem(EARTH, 4) -- under 5 s: a wand's lock
	w:Advance(5)
	ok(not Said(w, "is ready"))
	w:UseItem(HOJ, 60)
	w:Advance(61)
	ok(not Said(w, "is ready"), "Hand of Justice has no Use")
	w:UseItem(EARTH, 120)
	w:Advance(10)
	ns.TrinketSwap.Equip(ns.TrinketItems.FindInBags(HERO), 13, "hand")
	w:Advance(31)
	ok(Said(w, "Zandalarian Hero Charm is ready."), "the charm's equip lock (30 s) over")
	ok(not Said(w, "Earthstrike is ready."), "the swap itself isn't news")
	ns.Set("trinketPulse", false)
	ns.Set("trinketFlash", false)
	local _, buttons = Bar(ns)
	w:UseItem(HERO, 60)
	w:Advance(61)
	ok(not ns.TrinketAlerts.PulseFrame() or not ns.TrinketAlerts.PulseFrame():IsShown())
	ok(not buttons[13].flash:IsShown())
end)

test("trinket alerts: ready soon: a fainter icon, no sound", function()
	local w, ns = Trinkets({ lsmSounds = { Ding = "Sound\\ding.ogg" } })
	ns.Set("trinketSound", "lsm:Ding")
	ns.Set("trinketSoon", 30)
	ns.Set("trinketChat", true)
	w:UseItem(EARTH, 120)
	w:Advance(91)
	local pulse = ns.TrinketAlerts.PulseFrame()
	ok(pulse and pulse:IsShown(), "30 s before")
	near(pulse.alpha, 0.55, "fainter")
	eq(#w.soundFiles, 0, "no sound")
	ok(Said(w, "Earthstrike is ready in 30 s."))
	w:Advance(5)
	local said = 0
	for _, line in ipairs(w.printed) do
		said = said + (line:find("ready in 30 s", 1, true) and 1 or 0)
	end
	eq(said, 1, "once")
end)

test("trinket alerts: the Test button and /grey trinkets test", function()
	local w, ns = Trinkets()
	PageButton(w, "trinkets", "Test"):Click()
	ok(ns.TrinketAlerts.PulseFrame():IsShown())
	ok(Said(w, "Earthstrike is ready."))
	w:Advance(3)
	w:Slash("trinkets test")
	ok(ns.TrinketAlerts.PulseFrame():IsShown())
end)

------------------------------------------------------------------------------
-- Settings

test("trinket settings: the page, its toggle greyed while Forever Trinket Menu is loaded", function()
	local w, ns = Trinkets()
	local enable = Option(w, "trinkets", "trinkets")
	ok(enable:IsEnabled())
	enable:SetValue(false)
	ok(not Bar(ns):IsShown())
	enable:SetValue(true)
	ok(Bar(ns):IsShown())
	eq(Option(w, "trinkets", "trinketScale").max, 200)
	local gap = Option(w, "trinkets", "trinketGap")
	same({ gap.min, gap.max, gap.step }, { 0, 40, 1 })
	eq(gap.box:GetText(), "4 px")
	gap.box:SetFocus()
	gap.box:SetText("1")
	gap.box:ClearFocus()
	eq(ns.db.trinketGap, 1, "typed")
	eq(gap.box:GetText(), "1 px")
	gap:SetValue(99)
	eq(ns.db.trinketGap, 40)
	local sound = Option(w, "trinkets", "trinketSound")
	eq(sound:Choices()[1][2], "None")
	local w2, ns2 = Trinkets({
		addons = {
			{ name = "TimmyUI", loaded = true, kb = 1 },
			{ name = "ForeverTrinketMenu", loaded = true, kb = 1 },
		},
	})
	local greyed = Option(w2, "trinkets", "trinkets")
	ok(not greyed:IsEnabled(), "greyed")
	w2:Hover(greyed)
	local _, body = ns2.Widgets.TipShown()
	ok(body:find("Forever Trinket Menu", 1, true), "it says why")
	eq(#w.errors + #w2.errors, 0)
end)

test("trinket settings: the sound picked is heard", function()
	local w, ns = Trinkets({ lsmSounds = { Ding = "Sound\\ding.ogg" } })
	local sound = Option(w, "trinkets", "trinketSound")
	local found = false
	for _, choice in ipairs(sound:Choices()) do
		found = found or choice[1] == "lsm:Ding"
	end
	ok(found, "SharedMedia's sounds")
	sound:SetValue("lsm:Ding")
	eq(ns.db.trinketSound, "lsm:Ding")
	eq(w.soundFiles[#w.soundFiles][1], "Sound\\ding.ogg")
	ok(not ns.Set("trinketSound", "nothing at all"), "only a sound key or none")
end)

test("trinket settings: Key Bindings opens the game's, or says where", function()
	local w, ns = Trinkets()
	PageButton(w, "trinkets", "Key Bindings"):Click()
	ok(Said(w, "Esc > Options > Keybindings > Grey Tools"))
	w.env.Settings.KEYBINDINGS_CATEGORY_ID = 42
	PageButton(w, "trinkets", "Key Bindings"):Click()
	eq(w.openedCategory, 42)
	ok(not ns.Window.IsShown(), "out of the way")
end)

test("trinket settings: the wizard switches the trinket bar on", function()
	local w, ns = load({ fresh = true, equipped = { [13] = EARTH } })
	w:Advance(1)
	ok(ns.Wizard.IsShown())
	ns.Wizard.State().next:Click()
	local box
	for _, card in ipairs(ns.Wizard.State().cards) do
		for _, each in ipairs(card.boxes) do
			if each.feature.id == "trinkets" then
				box = each
			end
		end
	end
	ok(box, "on the Alerts & Combat card")
	box:Click()
	for _ = 1, 3 do
		ns.Wizard.State().next:Click()
	end
	ok(ns.db.trinkets, "on")
	ok(Bar(ns):IsShown())
	local w2, ns2 = load({
		fresh = true,
		addons = {
			{ name = "TimmyUI", loaded = true, kb = 1 },
			{ name = "ForeverTrinketMenu", loaded = true, kb = 1 },
		},
	})
	w2:Advance(1)
	for _, card in ipairs(ns2.Wizard.State().cards) do
		for _, each in ipairs(card.boxes) do
			ok(each.feature.id ~= "trinkets", "not offered while Forever Trinket Menu is loaded")
		end
	end
end)

test("trinket settings: a profile switch changes the bar", function()
	local w, ns = Trinkets()
	local bar = Bar(ns)
	local first = ns.Profiles.Current()
	ns.Profiles.New("Vertical")
	ns.Set("trinketLayout", "VERTICAL")
	same({ bar.w, bar.h }, { 44, 84 })
	ns.Profiles.Use(first)
	same({ bar.w, bar.h }, { 84, 44 }, "back to the first profile's")
	ns.Profiles.Use("Vertical")
	ns.Set("trinkets", false)
	ns.Profiles.Use(first)
	ok(bar:IsShown(), "on in that profile")
	eq(#w.errors, 0)
end)

------------------------------------------------------------------------------
-- The Rotation tab

local function Tab(w)
	OpenTab(w, "trinkets", "rotation")
	return w.ns.TrinketRotationPage
end

test("rotation tab: add trinkets, order them, set their own settings, take them out", function()
	local w, ns = Trinkets()
	local page = Tab(w)
	local controls = page.Controls()
	ok(controls.sections[13].empty:IsShown(), "nothing yet")
	controls.sections[13].add:Click()
	local entries = ns.Widgets.MenuEntries()
	same({ entries[1][1], entries[2][1], entries[3][1], entries[4][1] }, { FLASK, EARTH, HOJ, HERO })
	ns.Widgets.ClickMenu(HERO)
	controls.sections[13].add:Click()
	ns.Widgets.ClickMenu("Diamond Flask")
	local rows = page.Rows(13)
	eq(rows[1].name:GetText(), "Zandalarian Hero Charm")
	eq(rows[2].name:GetText(), "Diamond Flask")
	ok(not rows[1].up:IsEnabled() and rows[1].down:IsEnabled())
	rows[2].up:Click()
	same(ns.TrinketRotation.List(13), { FLASK, HERO })
	eq(rows[1].name:GetText(), "Diamond Flask", "the tab follows")
	rows[1].priority:Click()
	ok(ns.TrinketRotation.ItemStats(FLASK).priority)
	rows[1].keep:Click()
	ok(ns.TrinketRotation.ItemStats(FLASK).keep)
	rows[1].delay:SetFocus()
	rows[1].delay:SetText("45")
	rows[1].delay:ClearFocus()
	eq(ns.TrinketRotation.ItemStats(FLASK).delay, 45)
	rows[2].remove:Click()
	same(ns.TrinketRotation.List(13), { FLASK })
	ok(not rows[2]:IsShown())
	controls.sections[13].add:Click()
	local listed = {}
	for _, entry in ipairs(ns.Widgets.MenuEntries()) do
		listed[#listed + 1] = entry[1]
	end
	same(listed, { EARTH, HOJ, HERO }, "not the flask again")
	ns.Widgets.CloseMenu()
end)

test("rotation tab: the character's switch and each slot's", function()
	local w, ns = Trinkets()
	local controls = Tab(w).Controls()
	ok(not controls.master:GetValue())
	controls.master:Click()
	ok(ns.TrinketRotation.IsOn())
	ok(controls.sections[14].toggle:GetValue(), "a slot's rotation is on until switched off")
	controls.sections[14].toggle:Click()
	ok(not ns.TrinketRotation.SlotOn(14))
	ns.TrinketRotation.SetSlotOn(14, true)
	ok(controls.sections[14].toggle:GetValue(), "the tab follows")
end)

test("rotation tab: saved queues: save either list, load into either slot, delete after asking", function()
	local w, ns = Trinkets()
	local page = Tab(w)
	local controls = page.Controls()
	ns.TrinketRotation.Add(13, HERO)
	ns.TrinketRotation.Add(13, EARTH)
	controls.saveTop:Click()
	ok(Said(w, "Type a name for the queue first."))
	controls.queueName:SetText("Raid")
	controls.saveTop:Click()
	ok(Said(w, "Saved the queue Raid (2 trinkets)."))
	eq(controls.queueName:GetText(), "")
	local row = page.QueueRows()[1]
	ok(row:IsShown())
	eq(row.name:GetText(), "Raid (2)")
	row.bottom:Click()
	same(ns.TrinketRotation.List(14), { HERO, EARTH })
	row.delete:Click()
	local cover = ns.Window.Frame().confirmCover
	ok(cover:IsShown(), "it asks first")
	cover.ok:Click()
	eq(#ns.TrinketRotation.Queues(), 0)
	ok(not row:IsShown())
end)

test("rotation tab: names that arrive later fill in, the bar off or on", function()
	local w, ns = load({ bagItems = { GEM } })
	ns.TrinketRotation.Add(13, GEM)
	local page = Tab(w)
	eq(page.Rows(13)[1].name:GetText(), "Item 19341", "not loaded yet")
	w:Advance(1)
	eq(page.Rows(13)[1].name:GetText(), "Lifegiving Gem")
end)

test("trinket bar: its mover box can't be dragged in combat (the bar is secure)", function()
	local w, ns = Trinkets()
	local _, _, anchor = Bar(ns)
	w:Slash("move")
	local box
	for _, child in ipairs(anchor.children) do
		box = box or (child.spec and child)
	end
	w:EnterCombat()
	box.scripts.OnDragStart(box)
	ok(not anchor.moving, "not in combat")
	w:LeaveCombat()
	box.scripts.OnDragStart(box)
	ok(anchor.moving)
	box.scripts.OnDragStop(box)
	eq(#w.errors, 0)
end)

test(
	"trinket settings: profiles saved with the first build's item tooltips get them off; a later pick stays",
	function()
		local w, ns = load(nil, {
			schema = 2,
			profiles = { Default = { trinketTips = "AUTO" }, Mouse = { trinketTips = "MOUSE" } },
		})
		eq(ns.db.trinketTips, "OFF")
		eq(w.env.TimmyUIDB.profiles.Mouse.trinketTips, "MOUSE", "a pick of another place is kept")
		eq(w.env.TimmyUIDB.schema, 4)
		local _, ns2 = load(nil, { schema = 3, profiles = { Default = { trinketTips = "AUTO" } } })
		eq(ns2.db.trinketTips, "AUTO", "picked since: kept")
	end
)
