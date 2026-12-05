-- Misc > Mute errors (the former Mute Errors addon): keeps Lua errors, Lua warnings and
-- "AddOn blocked" messages off the screen. Nothing is logged.
--
-- It starts when TimmyUI loads (its setting isn't known earlier), so load-time errors of
-- addons that load before TimmyUI aren't caught. If BugGrabber is enabled it keeps the
-- errors: it loads first and turns seterrorhandler into a no-op.
--
-- 1. Lua errors: Blizzard's handler (Blizzard_ScriptErrors) feeds the error frame and pops
--    "too many Lua errors" after 1000; this one drops the error.
-- 2. "AddOn blocked": Blizzard_Game routes ADDON_ACTION_BLOCKED/FORBIDDEN through its own
--    handlers, registered at start-up; they are unregistered. Putting Blizzard's handlers back
--    from addon code would taint them, so after switching muting off they return at /reload.
-- 3. Lua warnings go straight to the error frame, which stops listening for them.
local _, ns = ...

local MuteErrors = {}
ns.MuteErrors = MuteErrors

local muted = false
local previousHandler

local function Silent() end

local function Warnings(on)
	if ScriptErrorsFrame then
		if on then
			pcall(ScriptErrorsFrame.RegisterEvent, ScriptErrorsFrame, "LUA_WARNING")
		else
			pcall(ScriptErrorsFrame.UnregisterEvent, ScriptErrorsFrame, "LUA_WARNING")
		end
	end
end

-- Mutes or unmutes to match the setting.
function MuteErrors.Apply()
	local want = ns.db.muteErrors == true
	if want == muted then
		return
	end
	muted = want
	if want then
		previousHandler = geterrorhandler()
		seterrorhandler(Silent)
		if GameEvent and GameEvent.UnregisterInternalEvent then
			pcall(GameEvent.UnregisterInternalEvent, "ADDON_ACTION_BLOCKED")
			pcall(GameEvent.UnregisterInternalEvent, "ADDON_ACTION_FORBIDDEN")
		end
		Warnings(false)
	else
		if previousHandler then
			seterrorhandler(previousHandler)
		end
		Warnings(true)
	end
end

function MuteErrors.IsMuted()
	return muted
end

-- Runs as soon as the saved settings are loaded (ADDON_LOADED), before anything else.
function MuteErrors.Init()
	MuteErrors.Apply()
	ns.On("SETTING_CHANGED", function(key)
		if key == "muteErrors" then
			MuteErrors.Apply()
		end
	end)
end
