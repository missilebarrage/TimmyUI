-- Misc > Sit button at campfires.

local CAMPFIRE = 1283391 -- Campfire Nearby

local function Button(ns)
	return ns.SitButton.Button()
end

-- The mover's box for the Sit button (a child of its anchor).
local function Box(w)
	for _, child in ipairs(w.env.TimmyUISitAnchor.children) do
		if child.spec then
			return child
		end
	end
end

test("sit button: shows with the Campfire Nearby buff, and clicking it is /sit", function()
	local w, ns = load()
	local button = Button(ns)
	ok(not button:IsVisible(), "no campfire, no button")
	w:GainAura(CAMPFIRE, 0)
	ok(button:IsVisible(), "by a campfire")
	eq(button.text, "Sit")
	eq(button:GetAttribute("type"), "macro")
	eq(button:GetAttribute("macrotext"), "/sit", "the same as typing /sit")
	eq(button:GetAttribute("useOnKeyDown"), false, "acts on the click's release")
	same(button.clickButtons, { "LeftButtonUp" })
	w:LoseAura(CAMPFIRE)
	ok(not button:IsVisible(), "away from it")
end)

test("sit button: shows only while you stand still", function()
	local w, ns = load()
	local button = Button(ns)
	w:GainAura(CAMPFIRE, 0)
	ok(button:IsVisible(), "standing by a campfire")
	w:StartMoving()
	ok(not button:IsVisible(), "hidden while you move")
	w:StopMoving()
	ok(button:IsVisible(), "back when you stop")
	w:StartMoving()
	w:LoseAura(CAMPFIRE) -- walked past one fire
	w:GainAura(CAMPFIRE, 0) -- and up to another, still moving
	ok(not button:IsVisible(), "reaching a campfire on the move: not yet")
	w:StopMoving()
	ok(button:IsVisible(), "once you stop by it")
	w:StartMoving()
	w:LoseAura(CAMPFIRE)
	w:StopMoving()
	ok(not button:IsVisible(), "stopping away from a campfire: none")
end)

test("sit button: moving in combat touches nothing; after the fight, it shows once you stop", function()
	local w, ns = load()
	local button = Button(ns)
	w:GainAura(CAMPFIRE, 0)
	w:EnterCombat()
	w:StartMoving()
	w:StopMoving()
	w:StartMoving()
	w:LeaveCombat()
	ok(not button:IsVisible(), "the fight ends while you run")
	w:StopMoving()
	ok(button:IsVisible(), "you stop by the fire")
	eq(#w.errors, 0, "no protected frame touched in combat")
end)

test("sit button: hidden in combat by the game, back once combat is over", function()
	local w, ns = load()
	local button = Button(ns)
	w:GainAura(CAMPFIRE, 0)
	w:EnterCombat()
	ok(not button:IsVisible(), "hidden for the fight")
	w:LoseAura(CAMPFIRE)
	w:GainAura(CAMPFIRE, 0) -- aura changes in combat: nothing touched
	w:LeaveCombat()
	ok(button:IsVisible(), "back after the fight")
	w:EnterCombat()
	w:LoseAura(CAMPFIRE) -- walked away during the fight
	w:LeaveCombat()
	ok(not button:IsVisible(), "gone once the buff can be read again")
	eq(#w.errors, 0, "no protected frame touched in combat")
end)

test("sit button: switched off, it never shows", function()
	local w, ns = load()
	ns.Set("sitButton", false)
	w:GainAura(CAMPFIRE, 0)
	ok(not Button(ns):IsVisible())
	ns.Set("sitButton", true)
	ok(Button(ns):IsVisible(), "switched on by a campfire: there it is")
	ok(Option(w, "misc", "sitButton"), "on the Misc page")
end)

test("sit button: moved like the other frames, Reset puts it back", function()
	local w, ns = load()
	local anchor = w.env.TimmyUISitAnchor
	eq(anchor.points[1][5], -190, "under the middle of the screen")
	ns.Mover.Unlock()
	local box = Box(w)
	ok(box:IsShown(), "a box to drag, campfire or not")
	eq(box.label.text, "Sit button")
	anchor.center = { 960 + 50, 540 - 300 }
	box.scripts.OnDragStop(box)
	eq(ns.db.sitX, 50)
	eq(ns.db.sitY, -300)
	ns.SitButton.ResetPosition()
	eq(ns.db.sitX, 0)
	eq(ns.db.sitY, -190)
	eq(anchor.points[1][5], -190, "back in place")
end)

test("sit button: its text is in TimmyUI's font", function()
	local _, ns = load()
	local text = Button(ns):GetFontString()
	eq(text.font.path, "Fonts\\FRIZQT__.TTF")
	ns.Set("font", "game:MORPHEUS")
	eq(text.font.path, "Fonts\\MORPHEUS.TTF")
	eq(text.font.size, 12)
end)

local WELCOMING, CAMP_BENEFITS = 1229739, 1229741
local MANA_WELL, INCENSE = 1230587, 1229513 -- Boosted Mana Regeneration, Boosted Intellect

-- The minute of sitting ends: the camp's benefits arrive.
local function Benefits(w, buffs)
	w:LoseAura(WELCOMING)
	w:GainAura(CAMP_BENEFITS, 3600)
	for _, id in ipairs(buffs) do
		w:GainAura(id, 3600)
	end
end

local function Tooltip(w, button)
	w.tooltip = {}
	button.scripts.OnEnter(button)
	local lines = {}
	for _, call in ipairs(w.tooltip) do
		if call[1] == "SetText" or call[1] == "AddLine" then
			lines[#lines + 1] = call[2]
		end
	end
	return lines
end

local function Icon(texture)
	return ("|T%d:16:16:0:0:64:64:5:59:5:59|t "):format(texture)
end

test("sit button: while you sit, it's disabled and counts down to the camp benefits", function()
	local w, ns = load()
	local button = Button(ns)
	w:GainAura(CAMPFIRE, 0)
	ok(button:IsEnabled(), "ready to sit")
	w:GainAura(WELCOMING, 60) -- sat down
	ok(not button:IsEnabled(), "disabled while sitting")
	eq(button.text, "1:00")
	w:Advance(12.1)
	eq(button.text, "0:48", "counting down")
	w:Advance(47.4)
	eq(button.text, "0:01")
	Benefits(w, { MANA_WELL })
	ok(button:IsEnabled(), "the benefits are in: Sit again")
	eq(button.text, "Sit")
	w:GainAura(WELCOMING, 60)
	w:Advance(5)
	w:LoseAura(WELCOMING) -- stood up early
	ok(button:IsEnabled())
	eq(button.text, "Sit")
end)

test("sit button: the tooltip says Sit, and lists the campfire's buffs once you have sat there", function()
	local w, ns = load()
	local button = Button(ns)
	w:GainAura(CAMPFIRE, 0)
	same(Tooltip(w, button), { "Sit" }, "not known before sitting")
	w:GainAura(WELCOMING, 60)
	w:Advance(60)
	Benefits(w, { INCENSE, MANA_WELL })
	same(Tooltip(w, button), {
		"Sit",
		Icon(237551) .. "Boosted Mana Regeneration",
		Icon(135740) .. "Boosted Intellect",
	}, "in Camp Benefits' order")
	w:LoseAura(CAMPFIRE) -- walked on
	w:Advance(30)
	w:GainAura(CAMPFIRE, 0) -- another campfire
	same(Tooltip(w, button), { "Sit" }, "the buffs you still have came from the last fire")
end)

test("sit button: a fight while sitting touches nothing, the countdown resumes after it", function()
	local w, ns = load()
	local button = Button(ns)
	w:GainAura(CAMPFIRE, 0)
	w:GainAura(WELCOMING, 60)
	w:EnterCombat()
	w:Advance(3)
	w:LoseAura(WELCOMING) -- a fight stands you up
	w:LeaveCombat()
	w:Advance(1)
	ok(button:IsVisible(), "back after the fight")
	ok(button:IsEnabled())
	eq(button.text, "Sit")
	eq(#w.errors, 0, "no protected button touched in combat")
end)
