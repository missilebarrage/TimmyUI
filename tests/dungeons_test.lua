-- Dungeons > Announce instance resets.

local RESET = "The Deadmines has been reset."
local INSIDE = "Cannot reset The Deadmines.  There are players still inside the instance."
local OFFLINE = "Cannot reset The Deadmines.  There are players offline in your party."

local function Grouped(kind, sv)
	local w, ns = load(nil, sv)
	w.group = kind or "party"
	return w, ns
end

test("format patterns: the game's messages as Lua patterns", function()
	local _, ns = load()
	local P = ns.FormatPattern
	eq(("The Deadmines has been reset."):match(P("%s has been reset.")), "The Deadmines")
	ok(not ("The Deadmines has been reset. Twice"):match(P("%s has been reset.")), "the whole line")
	ok(not ("The Deadmines has been resetX"):match(P("%s has been reset.")), "a dot is a dot")
	local who, roll = ("Grakkar rolls 87 (1-100)"):match(P("%s rolls %d (%d-%d)"))
	eq(who, "Grakkar")
	eq(roll, "87")
	eq(("Tim gains 50%"):match(P("%1$s gains 50%%")), "Tim", "numbered values and %%")
	eq(P(""), nil)
	eq(P(nil), nil)
end)

test("reset announce: on by default; your reset goes to party chat as the game wrote it", function()
	local w, ns = Grouped("party")
	eq(ns.db.announceReset, true)
	w.env.ResetInstances()
	eq(w.resets, 1, "the game still resets")
	w:Fire("CHAT_MSG_SYSTEM", RESET)
	w:Fire("CHAT_MSG_SYSTEM", "Shadowfang Keep has been reset.")
	same(w.sent, { "PARTY: " .. RESET, "PARTY: Shadowfang Keep has been reset." })
end)

test("reset announce: raid chat in a raid, nothing when alone", function()
	local w = Grouped("raid")
	w.env.ResetInstances()
	w:Fire("CHAT_MSG_SYSTEM", RESET)
	same(w.sent, { "RAID: " .. RESET })
	w.sent = {}
	w.group = "none"
	w.env.ResetInstances()
	w:Fire("CHAT_MSG_SYSTEM", RESET)
	same(w.sent, {})
end)

test("reset announce: why a reset failed goes out too", function()
	local w = Grouped("party")
	w.env.ResetInstances()
	w:Fire("CHAT_MSG_SYSTEM", OFFLINE)
	same(w.sent, { "PARTY: " .. OFFLINE })
end)

test("reset announce: players still inside: it was reset, and they have to leave and come back in", function()
	local w = Grouped("raid")
	w.env.ResetInstances()
	w:Fire("CHAT_MSG_SYSTEM", INSIDE)
	w:Fire("CHAT_MSG_SYSTEM", "Cannot reset Shadowfang Keep.  There are players still inside the instance.")
	same(w.sent, {
		"RAID: The Deadmines has been reset. Anyone still inside has to leave and come back in.",
		"RAID: Shadowfang Keep has been reset. Anyone still inside has to leave and come back in.",
	})
end)

test("reset announce: only right after your own reset, and only reset messages", function()
	local w = Grouped("party")
	w:Fire("CHAT_MSG_SYSTEM", RESET)
	same(w.sent, {}, "no reset of yours")
	w.env.ResetInstances()
	w:Fire("CHAT_MSG_SYSTEM", "You are now Away: AFK")
	w:Advance(6)
	w:Fire("CHAT_MSG_SYSTEM", RESET)
	same(w.sent, {}, "too late to be your reset's")
end)

test("reset announce: hidden text, refused chat and the switch", function()
	local w, ns = Grouped("party")
	w.env.ResetInstances()
	w:Fire("CHAT_MSG_SYSTEM", World.SECRET)
	same(w.sent, {}, "hidden text skipped")
	w.chatRestricted = true
	w:Fire("CHAT_MSG_SYSTEM", RESET)
	same(w.sent, {}, "the game dropped it")
	eq(#w.errors, 0, "quietly")
	w.chatRestricted = false
	ns.Set("announceReset", false)
	w.env.ResetInstances()
	w:Fire("CHAT_MSG_SYSTEM", RESET)
	same(w.sent, {}, "switched off")
end)

test("reset announce: the Dungeons page has the switch", function()
	local w, ns = load()
	local setting = Option(w, "dungeons", "announceReset")
	eq(setting.kind, "toggle")
	setting:SetValue(false)
	eq(ns.db.announceReset, false)
end)
