-- The XP bar: your experience on a bar, with the time at this level and this session, the
-- level-up estimate at this session's rate, and the done quests' and rested XP.

local LABEL, QUEST_TEXT, RESTED_TEXT = "|cffc8c8ae", "|cfff0a040", "|cff70a0e8"

-- A text without its colour codes.
local function Plain(text)
	return ((text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function Frames(ns)
	return ns.XPBar.Frames()
end

-- Above the bar, on it, below it.
local function Texts(ns)
	local t = Frames(ns).texts
	return {
		Plain(t.topLeft:GetText()),
		Plain(t.topRight:GetText()),
		t.level:GetText(),
		t.values:GetText(),
		t.percent:GetText(),
		Plain(t.bottomLeft:GetText()),
		Plain(t.bottomRight:GetText()),
	}
end

-- Where a fill runs along the bar, as shares of the level (nil while it's hidden).
local function Share(ns, name)
	local fill = Frames(ns).fills[name]
	if not fill:IsShown() then
		return nil
	end
	return { fill.from, fill.to }
end

local function Shown(ns)
	return Frames(ns).panel:IsVisible()
end

-- A level 19 character 16,633 XP into the level's 21,300, at this level for 57 minutes.
local function Leveling(options, sv)
	options = options or {}
	options.level = options.level or 19
	options.xp = options.xp or 16633
	options.levelTime = options.levelTime or 57 * 60
	return load(options, sv)
end

-- /played's answer and the look at the quest log come a moment later.
local function Settle(w)
	w:Advance(0.5)
end

test("xp bar: what the screenshot shows, below the level cap", function()
	local w, ns = Leveling()
	w:AddQuest(101, 1300, true)
	w:AddQuest(102, 1320, true) -- 2,620 XP of done quests: 12.3% of the level
	w:AddQuest(103, 900, false) -- not done: not counted
	Settle(w)
	ok(Shown(ns), "level 19 of 60")
	same(Texts(ns), {
		"This level: 57m",
		"Session: 0m",
		"Level 19",
		"16,633 / 21,300 (4,667)",
		"78.1% (90.4%)",
		"Level-up in: -- (0 XP/h)",
		"Quests done: 12.3% · Rested: 0.0%",
	})
	local t = Frames(ns).texts
	ok(t.topLeft:GetText():find(LABEL .. "This level:|r", 1, true), "labels in their colour")
	ok(t.bottomRight:GetText():find(QUEST_TEXT .. "12.3%|r", 1, true), "the done quests in orange")
	ok(t.bottomRight:GetText():find(RESTED_TEXT .. "0.0%|r", 1, true), "the rested XP in blue")
	local xp, quest = Share(ns, "xp"), Share(ns, "quest")
	near(xp[1], 0, "XP from the start")
	near(xp[2], 16633 / 21300, "to 78.1%")
	near(quest[1], 16633 / 21300, "the done quests after it")
	near(quest[2], (16633 + 2620) / 21300, "to 90.4%")
	eq(Share(ns, "rested"), nil, "no rested XP")
	ok(not Frames(ns).anchor:IsMouseEnabled() and not Frames(ns).panel:IsMouseEnabled(), "the mouse goes through")
end)

test("xp bar: done quests count once they're done, and their XP comes when handed in", function()
	local w, ns = Leveling()
	w:AddQuest(201, 1000, false)
	Settle(w)
	eq(Texts(ns)[5], "78.1%", "nothing done: no projection")
	eq(Texts(ns)[7], "Quests done: 0.0% · Rested: 0.0%")
	eq(Share(ns, "quest"), nil)
	w:CompleteQuest(201)
	Settle(w)
	eq(Texts(ns)[5], "78.1% (82.8%)")
	eq(Texts(ns)[7], "Quests done: 4.7% · Rested: 0.0%")
	w:TurnInQuest(201)
	Settle(w)
	eq(Texts(ns)[4], "17,633 / 21,300 (3,667)")
	eq(Texts(ns)[5], "82.8%")
	eq(Texts(ns)[7], "Quests done: 0.0% · Rested: 0.0%")
end)

test("xp bar: rested XP fills blue after the done quests, up to the bar's end", function()
	local w, ns = Leveling({ rested = 3000 })
	w:AddQuest(301, 1000, true)
	Settle(w)
	eq(Texts(ns)[7], "Quests done: 4.7% · Rested: 14.1%")
	local rested = Share(ns, "rested")
	near(rested[1], 17633 / 21300, "after the done quests")
	near(rested[2], 20633 / 21300)
	w.rested = 30000 -- more than the level has left
	w:Fire("UPDATE_EXHAUSTION")
	eq(Share(ns, "rested")[2], 1, "it stops at the end")
	eq(Texts(ns)[7], "Quests done: 4.7% · Rested: 140.8%")
end)

test("xp bar: the session's XP per hour, and when you'll level at that rate", function()
	local w, ns = Leveling()
	Settle(w)
	w:Advance(30 * 60, 1)
	eq(Texts(ns)[2], "Session: 30m", "since you logged in")
	eq(Texts(ns)[6], "Level-up in: -- (0 XP/h)", "nothing gained yet")
	w:GainXP(2000)
	-- 2,000 XP in 30 minutes: 4,000 an hour; the 2,667 left take 40 minutes.
	eq(Texts(ns)[6], "Level-up in: 40m (4.0K XP/h)")
	w:Advance(30 * 60, 1)
	eq(Texts(ns)[2], "Session: 1h 0m")
	eq(Texts(ns)[6], "Level-up in: 1h 20m (2.0K XP/h)", "the rate falls as time goes by without XP")
end)

test("xp bar: no rate in the session's first minute (a kill at once isn't 180K XP/h)", function()
	local w, ns = Leveling()
	Settle(w)
	w:GainXP(500)
	eq(Texts(ns)[6], "Level-up in: -- (0 XP/h)")
	w:Advance(60, 1)
	-- 500 XP in a minute: 29,752 an hour; the 4,167 left take 8 minutes.
	eq(Texts(ns)[6], "Level-up in: 8m (29.8K XP/h)")
end)

test("xp bar: a level-up counts the XP across both levels; the time at the level starts over", function()
	local w, ns = Leveling({ xp = 21000 })
	Settle(w)
	eq(Texts(ns)[1], "This level: 57m")
	w:Advance(10 * 60, 1)
	w:GainXP(500) -- 300 to level, 200 into level 20
	eq(Texts(ns)[3], "Level 20")
	eq(Texts(ns)[4], "200 / 23,200 (23,000)")
	eq(Texts(ns)[5], "0.9%")
	eq(Texts(ns)[1], "This level: 0m", "a new level")
	eq(w.env.TimmyUIDB.xpSession.gained, 500, "both levels' share counted once")
	w:Advance(5 * 60, 1)
	eq(Texts(ns)[1], "This level: 5m")
	eq(Texts(ns)[6], "Level-up in: 11h 30m (2.0K XP/h)", "500 XP in 15 minutes: 23,000 take a while")
end)

test("xp bar: /played is asked once, and its answer kept out of the chat", function()
	local w, ns = Leveling()
	eq(w.playedRequests, 1, "asked at login")
	eq(Texts(ns)[1], "This level: --", "until the answer comes")
	ok(not w.ChatFrame1:IsEventRegistered("TIME_PLAYED_MSG"), "the chat window doesn't get the answer")
	Settle(w)
	same(w.chatPlayed, {}, "nothing printed")
	ok(w.ChatFrame1:IsEventRegistered("TIME_PLAYED_MSG"), "it gets /played back after")
	eq(Texts(ns)[1], "This level: 57m")
	w:Advance(60, 1)
	eq(Texts(ns)[1], "This level: 58m", "then it counts on")
	w:TypePlayed()
	Settle(w)
	eq(#w.chatPlayed, 1, "your own /played prints as ever")
	eq(w.playedRequests, 2, "TimmyUI didn't ask again")
end)

test("xp bar: with no answer to /played, the chat window gets it back after 10 seconds", function()
	local w, ns = Leveling({ noPlayedAnswer = true })
	ok(not w.ChatFrame1:IsEventRegistered("TIME_PLAYED_MSG"))
	w:Advance(9.5)
	ok(not w.ChatFrame1:IsEventRegistered("TIME_PLAYED_MSG"), "a while for the answer")
	w:Advance(1)
	ok(w.ChatFrame1:IsEventRegistered("TIME_PLAYED_MSG"), "then back")
	eq(Texts(ns)[1], "This level: --")
	eq(w.playedRequests, 1, "asked once")
end)

test("xp bar: a /reload goes on with the session; logging in again starts a new one", function()
	local w = Leveling()
	Settle(w)
	w:Advance(10 * 60, 1)
	w:GainXP(1000)
	local reloaded, ns = Leveling({ xp = w.xp, now = w.now, reload = true }, w.env.TimmyUIDB)
	Settle(reloaded)
	eq(Texts(ns)[2], "Session: 10m", "a /reload keeps it")
	eq(Texts(ns)[1], "This level: 1h 7m", "and the time at this level")
	eq(reloaded.playedRequests, 0, "known: no /played")
	eq(reloaded.env.TimmyUIDB.xpSession.gained, 1000, "and the XP gained")
	reloaded:Advance(50 * 60, 1)
	eq(Texts(ns)[6], "Level-up in: 3h 40m (1.0K XP/h)", "1,000 XP in the hour: 3,667 to go")
	local again, ns2 = Leveling({ xp = reloaded.xp, now = reloaded.now }, reloaded.env.TimmyUIDB)
	Settle(again)
	eq(Texts(ns2)[2], "Session: 0m", "a new login")
	eq(Texts(ns2)[6], "Level-up in: -- (0 XP/h)")
	eq(again.playedRequests, 1, "asks /played again")
end)

test("xp bar: hidden at the level cap, with XP gains off, and switched off", function()
	local w, ns = load({ level = 60 })
	Settle(w)
	ok(not Shown(ns), "level 60")
	eq(w.playedRequests, 0, "no /played for a bar that doesn't show")
	w, ns = Leveling()
	Settle(w)
	w.xpDisabled = true
	w:Fire("DISABLE_XP_GAIN")
	ok(not Shown(ns), "XP gains switched off")
	w.xpDisabled = false
	w:Fire("ENABLE_XP_GAIN")
	ok(Shown(ns))
	ns.Set("xpBar", false)
	ok(not Shown(ns), "its setting off")
	ns.Set("xpBar", true)
	ok(Shown(ns))
	ok(Option(w, "xpBar", "xpBar"), "on its own settings page")
end)

test("xp bar: moved like the other frames, Reset puts it back", function()
	local w, ns = Leveling()
	local anchor = w.env.TimmyUIXPBar
	same({ anchor.points[1][4], anchor.points[1][5] }, { 0, -470 }, "low under the middle")
	ns.Mover.Unlock()
	local box
	for _, child in ipairs(anchor.children) do
		if child.spec then
			box = child
		end
	end
	ok(box:IsShown(), "a box to drag")
	eq(box.label.text, "XP bar")
	anchor.center = { 960 + 40, 540 - 400 }
	box.scripts.OnDragStop(box)
	same({ ns.db.xpBarX, ns.db.xpBarY }, { 40, -400 })
	ns.XPBar.ResetPosition()
	same({ ns.db.xpBarX, ns.db.xpBarY }, { 0, -470 })
	eq(anchor.points[1][5], -470, "back in place")
end)

-- How a holder of the game's status bars looks, as a list (same() compares lists): its frame
-- art's alpha, its dividers' (the lowest), its XP bar's, and whether the mouse reaches the XP bar
-- and its rested tick.
local function Look(w, holder)
	local xp = holder.bars[w.env.StatusTrackingBarInfo.BarsEnum.Experience]
	local dividers = 1
	for divider in holder.HorizontalDividersPool:EnumerateActive() do
		dividers = math.min(dividers, divider:GetAlpha())
	end
	return {
		holder.BarFrameTexture:GetAlpha(),
		dividers,
		xp:GetAlpha(),
		xp:IsMouseEnabled(),
		xp.ExhaustionTick:IsMouseEnabled(),
	}
end

local SEEN = { 1, 1, 1, true, true }
local UNSEEN = { 0, 0, 0, false, false }

test("xp bar: the game's XP bar is out of sight while this one is on, and back when it's off", function()
	local w, ns = Leveling()
	local main, second = w.env.MainStatusTrackingBarContainer, w.env.SecondaryStatusTrackingBarContainer
	same(Look(w, main), UNSEEN, "see-through, and no XP text or rested tooltip under the mouse")
	ok(main:IsShown(), "not hidden: the game waits for a shown bar's animations before it swaps bars")
	same(Look(w, second), SEEN, "the reputation bar's holder left be")
	ns.Set("xpBar", false)
	same(Look(w, main), SEEN, "TimmyUI's off: the game's back")
	ns.Set("xpBar", true)
	same(Look(w, main), UNSEEN)
end)

test("xp bar: the game's XP bar stays out of sight as the game swaps bars and lays them out", function()
	local w = Leveling()
	local enum = w.env.StatusTrackingBarInfo.BarsEnum
	local main, second = w.env.MainStatusTrackingBarContainer, w.env.SecondaryStatusTrackingBarContainer
	main.pendingBarToShowIndex = enum.Reputation
	main:ApplyPendingBarToShow()
	main:UpdateShownState()
	same(Look(w, main), SEEN, "a reputation bar in its place shows with its frame")
	main.pendingBarToShowIndex = enum.Experience
	main:ApplyPendingBarToShow()
	main:UpdateShownState()
	same(Look(w, main), UNSEEN, "the XP bar back in it: out of sight again")
	main:UpdateDividers(10)
	same(Look(w, main), UNSEEN, "dividers made again are see-through too")
	second:UpdateDividers(10)
	same(Look(w, second), SEEN, "the other holder's aren't")
end)

test("xp bar: the game's XP bar shows in Edit Mode, to be placed", function()
	local w = Leveling()
	local main = w.env.MainStatusTrackingBarContainer
	main.isInEditMode = true
	main:UpdateShownState()
	same(Look(w, main), SEEN)
	main.isInEditMode = false
	main:UpdateShownState()
	same(Look(w, main), UNSEEN, "out of sight again after")
end)

test("xp bar: its width; the texts keep to its corners, its ends and its middle", function()
	local w, ns = Leveling()
	Settle(w)
	local f = Frames(ns)
	eq(f.panel:GetWidth(), 400, "400 pixels unless set")
	ns.Set("xpBarWidth", 640)
	eq(f.panel:GetWidth(), 640)
	eq(f.anchor:GetWidth(), 640)
	-- Where each text hangs: on the bar itself, never at a set distance from its middle.
	local function Hang(text)
		local point, relativeTo, relativePoint, x, y = text:GetPoint(1)
		return { point, relativeTo == f.panel, relativePoint, x, y, text:GetNumPoints() }
	end
	same(Hang(f.texts.topLeft), { "BOTTOMLEFT", true, "TOPLEFT", 0, 3, 1 }, "top left corner")
	same(Hang(f.texts.topRight), { "BOTTOMRIGHT", true, "TOPRIGHT", 0, 3, 1 }, "top right corner")
	same(Hang(f.texts.bottomLeft), { "TOPLEFT", true, "BOTTOMLEFT", 0, -3, 1 }, "bottom left corner")
	same(Hang(f.texts.bottomRight), { "TOPRIGHT", true, "BOTTOMRIGHT", 0, -3, 1 }, "bottom right corner")
	same(Hang(f.texts.level), { "LEFT", true, "LEFT", 6, 0, 1 }, "the bar's left end")
	same(Hang(f.texts.values), { "CENTER", true, "CENTER", 0, 0, 1 }, "its middle")
	same(Hang(f.texts.percent), { "RIGHT", true, "RIGHT", -6, 0, 1 }, "its right end")
	local pixel = ns.Popover.Pixel(f.panel)
	near(f.fills.xp:GetWidth(), (640 - 2 * pixel) * 16633 / 21300, "the fill follows the width")
	ns.Mover.Unlock()
	local box
	for _, child in ipairs(f.anchor.children) do
		if child.spec then
			box = child
		end
	end
	eq(box:GetWidth(), 648, "the mover's box too")
	ns.Set("xpBarWidth", 5000)
	eq(ns.db.xpBarWidth, 1200, "1200 pixels at most")
	ns.Set("xpBarWidth", 100)
	eq(ns.db.xpBarWidth, 300, "300 at least")
	eq(box:GetWidth(), 308)
	eq(Option(w, "xpBar", "xpBarWidth").kind, "slider", "a slider on the XP Bar page")
end)

test("xp bar: the game's XP bar is out of sight however it comes to show", function()
	local w = Leveling()
	local enum = w.env.StatusTrackingBarInfo.BarsEnum
	local second = w.env.SecondaryStatusTrackingBarContainer
	-- Shown straight, with nothing else of the game's said or done (no UpdateShownState, and the
	-- holder still saying it shows the reputation bar).
	second.bars[enum.Reputation]:Hide()
	second.bars[enum.Experience]:Show()
	same(Look(w, second), UNSEEN, "out of sight the moment it shows")
	second.bars[enum.Experience]:Hide()
	second.bars[enum.Reputation]:Show()
	same(Look(w, second), SEEN, "its holder as it was once it goes")
end)

test("xp bar: whatever brings the game's XP bar back, it's out of sight again within a second", function()
	local w = Leveling()
	Settle(w)
	local main = w.env.MainStatusTrackingBarContainer
	main.BarFrameTexture:SetAlpha(1)
	main.bars[w.env.StatusTrackingBarInfo.BarsEnum.Experience]:SetAlpha(1)
	w:Advance(1.1)
	same(Look(w, main), UNSEEN)
end)

-- The tooltip's lines as "left | right" (its title alone).
local function TooltipLines(w)
	local lines = {}
	for _, call in ipairs(w.tooltip) do
		if call[1] == "SetText" then
			lines = { call[2] }
		elseif call[1] == "AddDoubleLine" then
			lines[#lines + 1] = call[2] .. " | " .. call[3]
		end
	end
	return lines
end

test("xp bar: done quests under a heading collapsed in the quest log count too, with their zone", function()
	local w, ns = Leveling()
	w:AddQuestHeader("Westfall", true)
	w:AddQuest(101, 1300, true)
	Settle(w)
	local hover = Frames(ns).questHover
	ok(hover:IsShown(), "the orange part shows")
	w.tooltip = {}
	w:Hover(hover)
	same(TooltipLines(w), {
		"Quests ready to turn in",
		"Quest 101|cff999999 \194\183 Westfall|r | 1,300 XP",
		"Total | 1,300 XP (6.1%)",
	})
end)

test("xp bar: pointing at the orange part lists the done quests with their zones and XP, most first", function()
	local w, ns = Leveling()
	w:AddQuest(104, 0, true) -- done, no XP; no heading above it: no zone
	w:AddQuestHeader("Westfall")
	w:AddQuest(101, 1300, true)
	w:AddQuest(103, 900, false) -- not done: not listed
	w:AddQuestHeader("Elwynn Forest")
	w:AddQuest(102, 1320, true)
	Settle(w)
	local hover = Frames(ns).questHover
	ok(hover:IsShown(), "over the orange part")
	eq(hover.allPoints, Frames(ns).fills.quest, "exactly where it is")
	eq(hover.mouseMotion, true, "pointing at it shows the quests")
	eq(hover.mouseClick, false, "clicks go through to the world")
	w.tooltip = {}
	w:Hover(hover)
	same(TooltipLines(w), {
		"Quests ready to turn in",
		"Quest 102|cff999999 \194\183 Elwynn Forest|r | 1,320 XP",
		"Quest 101|cff999999 \194\183 Westfall|r | 1,300 XP",
		"Quest 104 | 0 XP",
		"Total | 2,620 XP (12.3%)",
	}, "each under the quest log's heading above it")
	w.tooltipShown, w.tooltipOwner = true, hover
	w.tooltip = {}
	w:TurnInQuest(102)
	Settle(w)
	same(TooltipLines(w), {
		"Quests ready to turn in",
		"Quest 101|cff999999 \194\183 Westfall|r | 1,300 XP",
		"Quest 104 | 0 XP",
		"Total | 1,300 XP (6.1%)",
	}, "it follows the log while it shows")
	w:Hover(nil)
	same(w.tooltip[#w.tooltip], { "Hide" })
	w:TurnInQuest(101)
	Settle(w)
	ok(not hover:IsShown(), "no orange part: nothing to point at")
end)
