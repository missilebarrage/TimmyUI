-- Start-up: saved variables when the addon loads, everything else at login.
local ADDON, ns = ...

ns.RegisterEvent("ADDON_LOADED", function(name)
	if name == ADDON then
		ns.InitDB()
		-- As early as the setting is known.
		securecallfunction(ns.MuteErrors.Init)
	end
end)

-- Starts part `name`. Each part starts on its own: an error in one (reported to the error
-- handler) leaves the others working, so the slash commands survive a broken options page
-- and so on. A part whose file didn't load is skipped (the game loads files added to the
-- TOC only after a restart, so an update installed mid-session can lack them): chat says to
-- restart the game.
local missing = false
local function Start(name)
	local part = ns[name]
	if part and part.Init then
		securecallfunction(part.Init)
	elseif not part then
		missing = true
	end
end

ns.RegisterEvent("PLAYER_LOGIN", function()
	if not ns.db then
		ns.InitDB()
	end
	-- Before the parts start: this character's profile.
	securecallfunction(ns.Profiles.Login)
	securecallfunction(ns.RestoreAutoLoot)
	Start("Commands")
	Start("Feed")
	if ns.Feed.Root() then
		Start("Gains")
		Start("Tracker")
		Start("Cooldowns")
		Start("Range")
		Start("Sounds")
		Start("Mover")
		Start("KillFeed")
		Start("SitButton")
	end
	Start("BossLoot")
	Start("LootRolls")
	Start("LootHistory")
	Start("BindConfirm")
	Start("RollPrice")
	Start("LootComm")
	Start("LootSession")
	Start("LootCouncilLoot")
	Start("LootAnswer")
	Start("LootBoard")
	Start("LootLogWindow")
	Start("LootReminder")
	Start("BisWindow")
	Start("Mail")
	Start("TooltipIDs")
	Start("FlightLabels")
	Start("Departures")
	Start("Quests")
	Start("XPBar")
	Start("DailyReset")
	Start("GuildLog")
	Start("GuildLogWindow")
	Start("GuildLogTab")
	Start("GuildRoster")
	Start("Dungeons")
	Start("JournalTracker")
	Start("Buffs")
	Start("BuffShop")
	Start("Trinkets")
	Start("Waypoints")
	Start("Options")
	Start("Window")
	Start("Wizard")
	Start("MinimapButton")
	Start("Version")
	Start("VersionWindow")
	if missing then
		ns.Print(ns.L.RESTART_NEEDED)
	end
end)

ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
	if ns.db then
		ns.Feed.Announce("combatStart")
	end
end)

ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
	if ns.db then
		ns.Feed.Announce("combatEnd")
	end
end)
