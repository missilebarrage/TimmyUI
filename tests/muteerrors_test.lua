-- Misc > Mute Lua errors.

local function Muted(w)
	return w.env.geterrorhandler() ~= w.DefaultErrorHandler
end

test("mute errors: off by default, nothing changed", function()
	local w, ns = load()
	eq(ns.db.muteErrors, false)
	ok(not Muted(w), "Blizzard's handler")
	ok(w.internalEvents.ADDON_ACTION_BLOCKED, "blocked messages")
	ok(w.ScriptErrorsFrame.events.LUA_WARNING, "warnings")
end)

test("mute errors: switched on, errors, warnings and blocked messages go quiet", function()
	local w, ns = load(nil, { muteErrors = true })
	ok(Muted(w), "error handler replaced as the addon loads")
	w.env.geterrorhandler()("boom")
	eq(#w.errors, 0, "the error went nowhere")
	ok(not w.internalEvents.ADDON_ACTION_BLOCKED, 'no "interface action failed"')
	ok(not w.internalEvents.ADDON_ACTION_FORBIDDEN, 'no "AddOn blocked" popup')
	ok(not w.ScriptErrorsFrame.events.LUA_WARNING, "no warnings")
	ok(ns.MuteErrors.IsMuted())
end)

test("mute errors: switching it off brings errors and warnings straight back", function()
	local w, ns = load(nil, { muteErrors = true })
	ns.Set("muteErrors", false)
	ok(not Muted(w), "Blizzard's handler again")
	ok(w.ScriptErrorsFrame.events.LUA_WARNING, "warnings again")
	ok(not w.internalEvents.ADDON_ACTION_BLOCKED, "blocked messages wait for a /reload")
	ns.Set("muteErrors", true)
	ok(Muted(w), "and on again")
end)

test("mute errors: the Misc page has the switch", function()
	local w = load()
	local setting = Option(w, "misc", "muteErrors")
	eq(setting.kind, "toggle")
	setting:SetValue(true)
	ok(Muted(w))
end)
