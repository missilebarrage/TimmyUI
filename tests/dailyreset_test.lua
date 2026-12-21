-- Misc > Daily reset countdown: chat lines 1 hour, 30, 10, 5 and 1 minute before the daily
-- reset, and when it happens.

-- The addon's chat lines so far, without the "Grey Tools: " in front.
local function Said(w)
	local out = {}
	for _, line in ipairs(w.printed) do
		local text = line:match("^|cff%x+Grey Tools|r: (.*)$")
		if text then
			out[#out + 1] = text
		end
	end
	return out
end

local function Last(w)
	local said = Said(w)
	return said[#said]
end

test("daily reset: on by default; a line 1 hour, 30, 10, 5 and 1 minute before, and at the reset", function()
	local w, ns = load({ resetIn = 3605 })
	eq(ns.db.dailyReset, true)
	w:Advance(4) -- 3601 seconds before
	same(Said(w), {}, "an hour and a second before: nothing yet")
	w:Advance(2) -- 3599
	same(Said(w), { "Daily reset in 1 hour." })
	w:Advance(2998) -- 601
	same(Said(w), { "Daily reset in 1 hour.", "Daily reset in 30 minutes." })
	w:Advance(2) -- 599
	same(Said(w), { "Daily reset in 1 hour.", "Daily reset in 30 minutes.", "Daily reset in 10 minutes." })
	w:Advance(605)
	same(Said(w), {
		"Daily reset in 1 hour.",
		"Daily reset in 30 minutes.",
		"Daily reset in 10 minutes.",
		"Daily reset in 5 minutes.",
		"Daily reset in 1 minute.",
		"Daily reset now.",
	})
	w:Advance(3600)
	eq(#Said(w), 6, "nothing more until the next day's")
	eq(#w.errors, 0)
end)

test("daily reset: a line due in a fight comes when it ends, with the time left then", function()
	local w = load({ resetIn = 610 })
	w:Advance(5)
	w:EnterCombat()
	w:Advance(65) -- the 10-minute mark passes: 540 seconds left
	same(Said(w), {}, "not during the fight")
	w:LeaveCombat()
	same(Said(w), { "Daily reset in 9 minutes." }, "after it, with the time left")
	w:EnterCombat()
	w:Advance(600) -- the 5- and 1-minute marks and the reset itself pass
	same(Said(w), { "Daily reset in 9 minutes." })
	w:LeaveCombat()
	same(Said(w), { "Daily reset in 9 minutes.", "Daily reset now." }, "the reset, once")
end)

test("daily reset: switched off, nothing; switched on, nothing until the next mark", function()
	local w, ns = load({ resetIn = 3605 }, { dailyReset = false })
	w:Advance(10) -- the 1-hour mark passes
	same(Said(w), {})
	w:Advance(900) -- 45 minutes left
	ns.Set("dailyReset", true)
	ns.Set("dailyReset", false)
	ns.Set("dailyReset", true)
	same(Said(w), {}, "nothing for the marks already passed")
	w:Advance(900)
	same(Said(w), { "Daily reset in 30 minutes." }, "once, however often it was switched")
	ns.Set("dailyReset", false)
	w:Advance(1800)
	same(Said(w), { "Daily reset in 30 minutes." }, "off again")
end)

test("daily reset: nothing for a reset passed long ago, nor when the game doesn't say", function()
	local w = load({ resetIn = 7200 })
	w:Advance(5)
	w.resetAt = w.now - 100 -- at once it was 100 seconds ago (a long loading screen, a sleeping PC)
	w:Advance(5)
	same(Said(w), {}, "not 'now'")
	w.resetAt = nil
	w:Advance(5)
	w.env.C_DateAndTime = nil
	w:Advance(5)
	same(Said(w), {})
	eq(#w.errors, 0)
end)

test("daily reset: on the Misc page, where Next reset > Show says when it is", function()
	local w = load()
	eq(Option(w, "misc", "dailyReset").kind, "toggle")
	local show = PageButton(w, "misc", "Show")
	w.resetAt = w.now + 2 * 3600 + 15 * 60
	show:Click()
	ok(Last(w):match("^Next daily reset in 2 h 15 min, at 1?%d:%d%d [AP]M%.$"), Last(w))
	w.cvars.timeMgrUseMilitaryTime = true
	show:Click()
	ok(Last(w):match("^Next daily reset in 2 h 15 min, at %d%d:%d%d%.$"), "the game's 24-hour clock: " .. Last(w))
	w.resetAt = w.now + 125
	show:Click()
	eq(Last(w), "Next daily reset in 2 min, " .. Last(w):match("at .*$"))
	w.resetAt = nil
	show:Click()
	eq(Last(w), "The game doesn't say when the daily reset is.")
end)
