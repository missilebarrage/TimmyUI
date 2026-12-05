-- Buff-gained messages through the aura container.

local function WithPI(text)
	local w, ns = load()
	ns.AddRule({ event = "buffGained", spells = { 10060 }, text = text or "PI'd!" })
	return w, ns
end

local PI_ICON = "|T135939:0:0:0:0:64:64:5:59:5:59|t "

test("a buff-gained message gets an aura group matching only its spells", function()
	local w, ns = WithPI()
	local c = w:Container()
	ok(c, "container created")
	eq(c.unit, "player")
	eq(c.editModePreview, false, "Edit Mode samples off")
	eq(c.axis, 1, "vertical layout")
	eq(#c.groups, 1)
	local g = c.groups[1]
	eq(g.filter, "HELPFUL")
	eq(g.maxFrameCount, 1)
	ok(g.candidateFilters.includeSpellIDs[10060], "PI included")
	eq(#g.buttons, 10, "a batch of rows")
	eq(g.layout.layoutIndex, 1)
	eq(g.layout.elementHeight, ns.Feed.LineHeight())
	ok(not g.buttons[1]:IsMouseEnabled(), "rows take no clicks")
	ok(g.buttons[1].durationText, "the message is the row's duration text")
	eq(g.buttons[1].durationText.property, 2, "coloured by elapsed time")
end)

test("in combat the game draws the message when PI lands, and it fades by the buff's age", function()
	local w = WithPI()
	w:EnterCombat()
	w:Advance(1)
	same(w:GainedTexts(), {})
	w:GainAura(10060)
	same(w:GainedTexts(), { PI_ICON .. "PI'd!" }, "shown with the buff, icon inline")
	w:Advance(2.9)
	same(w:GainedTexts(), { PI_ICON .. "PI'd!" }, "held")
	w:Advance(1)
	same(w:GainedTexts(), {}, "faded although the buff is still up")
	w:LoseAura(10060)
	w:GainAura(10060)
	same(w:GainedTexts(), { PI_ICON .. "PI'd!" }, "shown again for the next one")
end)

test("rebuilds (combat start and end, stuns, loading) don't bring old messages back", function()
	local w = WithPI("PI")
	w:GainAura(10060, 60)
	w:Advance(10)
	same(w:GainedTexts(), {})
	w:EnterCombat()
	same(w:GainedTexts(), {}, "combat start")
	w:UnitFlags()
	same(w:GainedTexts(), {}, "a stun")
	w:LeaveCombat()
	same(w:GainedTexts(), {}, "combat end")
	w:LoadingScreen()
	w:Container():FullRefresh()
	same(w:GainedTexts(), {}, "loading screen")
	w.UIParent:Hide()
	w.UIParent:Show()
	same(w:GainedTexts(), {}, "the UI coming back (Alt+Z)")
end)

test("a rebuild while a message shows keeps its timing", function()
	local w = WithPI("PI")
	w:GainAura(10060)
	w:Advance(2)
	w:EnterCombat()
	same(w:GainedTexts(), { PI_ICON .. "PI" }, "still showing")
	w:Advance(1.9)
	same(w:GainedTexts(), {}, "faded on the original schedule")
end)

test("a refreshed buff shows its message again", function()
	local w = WithPI("PI")
	w:GainAura(10060)
	w:Advance(6)
	same(w:GainedTexts(), {})
	w:GainAura(10060) -- recast: the duration starts over
	same(w:GainedTexts(), { PI_ICON .. "PI" })
end)

test("a buff used up early takes its row with it", function()
	local w = WithPI()
	w:EnterCombat()
	w:GainAura(10060)
	w:Advance(0.5)
	w:LoseAura(10060)
	same(w:GainedTexts(), {})
end)

test("buffs without a duration show nothing (the game's duration text needs one)", function()
	local w = WithPI("PI")
	w:GainAura(10060, 0)
	same(w:GainedTexts(), {})
	eq(#w.errors, 0)
end)

test("empty text shows +Spell; several spells share one message; % is kept literally", function()
	local w, ns = load()
	ns.AddRule({ event = "buffGained", spells = { 1459, 10157, 23028 }, text = "" })
	ns.AddRule({ event = "buffGained", spells = { 1126 }, text = "+20% stats" })
	ns.Set("icons", false)
	w:GainAura(23028)
	w:GainAura(1126)
	local texts = w:GainedTexts()
	table.sort(texts)
	same(texts, { "+20% stats", "+Arcane Intellect" })
end)

test("each message has its own row; several can show at once", function()
	local w, ns = WithPI()
	ns.AddRule({ event = "buffGained", spells = { 1248808 }, text = "Revelation!" })
	ns.Set("icons", false)
	w:EnterCombat()
	w:GainAura(1248808)
	w:GainAura(10060)
	local texts = w:GainedTexts()
	table.sort(texts)
	same(texts, { "PI'd!", "Revelation!" })
	eq(w:Container().groups[2].layout.layoutIndex, 2, "listed in message order")
end)

test("rows are never touched while auras are secret; edits wait for combat to end", function()
	local w, ns = WithPI()
	ns.Set("icons", false)
	local c = w:Container()
	w:EnterCombat()
	ns.UpdateRule(3, { text = "Power Infusion!" })
	ns.Set("fontSize", 26)
	ns.Set("hold", 5)
	ok(ns.Gains.Pending(), "waiting")
	eq(#w.errors, 0, "no refused calls")
	w:GainAura(10060)
	same(w:GainedTexts(), { "PI'd!" }, "old text until combat ends")
	w:LeaveCombat()
	w:Advance(0.1)
	ok(not ns.Gains.Pending(), "applied")
	eq(c.groups[1].buttons[1].h, ns.Feed.LineHeight(), "row resized")
	eq(c.groups[1].layout.elementHeight, ns.Feed.LineHeight(), "layout resized")
	w:LoseAura(10060)
	w:GainAura(10060)
	same(w:GainedTexts(), { "Power Infusion!" })
	w:Advance(4.9)
	same(w:GainedTexts(), { "Power Infusion!" }, "new hold time")
	w:Advance(1)
	same(w:GainedTexts(), {})
end)

test("adding a message in combat creates its group only after combat", function()
	local w, ns = load()
	w:EnterCombat()
	ns.AddRule({ event = "buffGained", spells = { 10060 }, text = "PI" })
	eq(#w:Container().groups, 0, "not yet")
	w:LeaveCombat()
	w:Advance(0.1)
	eq(#w:Container().groups, 1)
end)

test("removed messages switch their group off; a new message reuses it", function()
	local w, ns = WithPI()
	ns.Set("icons", false)
	local c = w:Container()
	ns.RemoveRule(3)
	eq(c.groups[1].enabled, false, "group off")
	w:GainAura(10060)
	same(w:GainedTexts(), {}, "nothing shown")
	w:LoseAura(10060)
	ns.AddRule({ event = "buffGained", spells = { 1126 }, text = "MotW" })
	eq(#c.groups, 1, "reused, not added")
	eq(c.groups[1].enabled, true)
	ok(c.groups[1].candidateFilters.includeSpellIDs[1126], "new spell")
	ok(not c.groups[1].candidateFilters.includeSpellIDs[10060], "old spell gone")
	w:GainAura(1126)
	same(w:GainedTexts(), { "MotW" })
end)

test("disabled or spell-less messages don't get a group", function()
	local w, ns = load()
	ns.AddRule({ event = "buffGained", spells = {}, text = "nothing" })
	ns.AddRule({ event = "buffGained", spells = { 10060 }, enabled = false })
	eq(#w:Container().groups, 0)
end)

test("at login, buffs you have had for a while stay quiet", function()
	local w = World.new()
	w.auras = {
		{ spellId = 10060, name = "Power Infusion", instance = 1, helpful = true, start = w.now - 20, duration = 60 },
	}
	w:Load(ROOT, { rules = { { event = "buffGained", spells = { 10060 }, text = "PI" } } })
	same(w:GainedTexts(), {})
	eq(#w.errors, 0)
end)

test("buttons without duration text fall back to the arrival animation", function()
	local w, ns = load({ noDurationText = true })
	ns.Set("icons", false)
	ns.AddRule({ event = "buffGained", spells = { 10060 }, text = "PI" })
	w:GainAura(10060)
	same(w:GainedTexts(), { "PI" })
	w:Advance(4)
	same(w:GainedTexts(), {}, "faded by the animation")
	eq(ns.Gains.FadeInfo(), "animation")
end)

-- Where the game puts the curve's alpha decides the mode (found by the start-up probe).
local function Probe(channel)
	local w, ns = load({ fadeChannel = channel })
	ns.AddRule({ event = "buffGained", spells = { 10060 }, text = "PI" })
	return w, ns
end

test("probe: alpha or vertex colour fades by age with the icon inline", function()
	for _, channel in ipairs({ "alpha", "vertex", "secret" }) do
		local w, ns = Probe(channel)
		local mode, found, took = ns.Gains.FadeInfo()
		eq(mode, "age", channel)
		eq(found, channel)
		eq(took, true)
		w:GainAura(10060)
		same(w:GainedTexts(), { PI_ICON .. "PI" }, channel)
		w:Advance(4)
		same(w:GainedTexts(), {}, channel .. " faded")
	end
end)

test("probe: text colour only fades by age without the inline icon", function()
	local w, ns = Probe("text")
	eq(ns.Gains.FadeInfo(), "age")
	w:GainAura(10060)
	same(w:GainedTexts(), { "PI" }, "no icon: it wouldn't fade")
	w:Advance(4)
	same(w:GainedTexts(), {})
end)

test("probe: no alpha at all falls back to the arrival animation on the text", function()
	local w, ns = Probe("none")
	local mode, found, took = ns.Gains.FadeInfo()
	eq(mode, "animation")
	eq(found, "none")
	eq(took, true, "the container took the font-string animation")
	w:GainAura(10060)
	same(w:GainedTexts(), { PI_ICON .. "PI" })
	w:Advance(4)
	same(w:GainedTexts(), {}, "faded")
	w:UnitFlags()
	same(w:GainedTexts(), { PI_ICON .. "PI" }, "the fallback's known flaw: rebuilds replay it")
end)

test("a 1-hour world buff stays quiet through combat starts, ends and stuns", function()
	-- The reported setup: gained and expired messages for Might of Stormwind, Mage Armor expiry.
	local w = World.new()
	w.auras = {
		{
			spellId = 460939,
			name = "Might of Stormwind",
			instance = 1,
			helpful = true,
			start = w.now - 1200,
			duration = 3600,
		},
		{ spellId = 22783, name = "Mage Armor", instance = 2, helpful = true, start = w.now - 60, duration = 1800 },
	}
	w:Load(ROOT, {
		hold = 2,
		fontSize = 16,
		rules = {
			{ event = "combatStart", text = "+Combat", enabled = true },
			{ event = "combatEnd", text = "-Combat", enabled = true },
			{ event = "buffGained", spells = { 460939 }, text = "", color = "001dff", enabled = true },
			{ event = "buffExpired", spells = { 460939 }, text = "", color = "438bff", enabled = true },
			{ event = "buffExpired", spells = { 22783 }, text = "", color = "1ddbff", enabled = true },
		},
	})
	for _ = 1, 3 do
		w:EnterCombat()
		w:Advance(0.5)
		same(w:GainedTexts(), {}, "combat start")
		w:UnitFlags()
		same(w:GainedTexts(), {}, "a stun")
		w:Advance(5)
		w:LeaveCombat()
		w:Advance(0.5)
		same(w:GainedTexts(), {}, "combat end")
		w:Advance(5)
	end
	eq(#w.errors, 0)
	w:LoseAura(460939)
	w:Advance(0.1)
	same(w:FeedTexts(), { "-Might of Stormwind" }, "its expiry still shows")
	w:GainAura(460939, 3600)
	same(w:GainedTexts(), { "|T236351:0:0:0:0:64:64:5:59:5:59|t +Might of Stormwind" }, "and a new one is announced")
end)

test("grow direction flips the gained lane", function()
	local w, ns = WithPI()
	local c = w:Container()
	eq(c.flowPoint, "TOP")
	eq(c.growth[2], -1, "grows down")
	ns.Set("grow", "DOWN")
	eq(c.flowPoint, "BOTTOM")
	eq(c.growth[2], 1, "grows up")
	eq(c.points[1][1], "BOTTOM")
end)

test("without the aura container, gains it can read are announced in the event lane", function()
	local w, ns = load({ noContainer = true })
	ok(not ns.Gains.Available())
	ns.AddRule({ event = "buffGained", spells = { 10060 }, text = "PI" })
	w:GainAura(10060)
	w:Advance(0.1)
	same(w:FeedTexts(), { "PI" })
	w:LoseAura(10060)
	w:EnterCombat()
	w:GainAura(10060)
	w:Advance(0.1)
	same(w:FeedTexts(), { "+Combat", "PI" }, "secret in combat: not seen")
	w:LeaveCombat()
	w:Advance(0.1)
	same(w:FeedTexts(), { "-Combat", "+Combat", "PI" }, "and not announced late")
end)

------------------------------------------------------------------------------
-- No empty lines: the order of the rows

local function Setup(auras)
	local w = World.new()
	w.auras = auras or {}
	w:Load(ROOT, {
		icons = false,
		rules = {
			{ event = "combatStart", text = "+Combat" },
			{ event = "buffGained", spells = { 460939 }, text = "" },
			{ event = "buffGained", spells = { 1248808 }, text = "" },
			{ event = "buffGained", spells = { 10060 }, text = "" },
		},
	})
	return w, w.ns
end

local function OldBuff(w, id, age, duration)
	return {
		spellId = id,
		name = World.SPELLS[id][1],
		instance = id,
		helpful = true,
		start = w.now - age,
		duration = duration,
	}
end

test("a buff you have had for a while doesn't leave an empty line above a new message", function()
	-- The reported case: Might of Stormwind (1 h, listed first) up, combat, a Revelation proc.
	local w = World.new()
	w.auras = { OldBuff(w, 460939, 1200, 3600) }
	w:Load(ROOT, {
		icons = false,
		rules = {
			{ event = "combatStart", text = "+Combat" },
			{ event = "buffGained", spells = { 460939 }, text = "" },
			{ event = "buffGained", spells = { 1248808 }, text = "" },
		},
	})
	w:Advance(1)
	w:EnterCombat()
	w:Advance(1)
	w:GainAura(1248808)
	same(w:FeedTexts(), { "+Combat" })
	same(w:GainedLines(), { "+Revelation", "" }, "the proc right under the centre line; the old buff's row below")
end)

test("a new message lands on top of one still showing, never below a faded row", function()
	local w = Setup()
	w:GainAura(10060) -- PI just before the pull
	w:Advance(1)
	w:EnterCombat()
	w:GainAura(1248808)
	same(w:GainedLines(), { "+Revelation", "+Power Infusion" }, "both showing, newest first")
	w:Advance(4)
	same(w:GainedLines(), { "", "" }, "both faded")
	w:LoseAura(1248808)
	w:GainAura(1248808)
	same(w:GainedLines(), { "+Revelation", "" }, "the next proc is on top again")
end)

test("out of combat the newest message is on top and older rows move below", function()
	local w = Setup()
	w:GainAura(460939, 3600)
	w:Advance(0.1)
	same(w:GainedLines(), { "+Might of Stormwind" })
	w:Advance(5)
	w:GainAura(10060)
	w:Advance(0.1)
	same(w:GainedLines(), { "+Power Infusion", "" })
	w:Advance(1)
	w:GainAura(1248808)
	w:Advance(0.1)
	same(w:GainedLines(), { "+Revelation", "+Power Infusion", "" })
end)

test("in combat two new buffs keep the list order; moving one down avoids the gap", function()
	local w, ns = Setup()
	w:EnterCombat()
	w:GainAura(10060) -- PI is listed after Revelation: fine
	w:Advance(4)
	w:GainAura(1248808)
	same(w:GainedLines(), { "+Revelation", "" })
	w:LeaveCombat()
	w:LoseAura(10060)
	w:LoseAura(1248808)
	w:Advance(0.1)
	ok(ns.MoveRule(4, -1), "PI moved above Revelation")
	w:EnterCombat()
	w:GainAura(10060)
	w:Advance(4)
	w:GainAura(1248808)
	same(w:GainedLines(), { "", "+Revelation" }, "the known limit: an older buff listed first")
end)
