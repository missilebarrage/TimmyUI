local addonName, timmyUI = ...
local ns = timmyUI.Craft

-- Startup wiring and the slash command: /cf opens the settings window's Professions page, /cf cd
-- lists every character's profession cooldowns, /cf cd forget <name> drops a character's. The
-- page itself is TimmyUI's (Settings/Pages.lua), from the rows in UI/Options.lua.
local Events = ns.Events
local Database = ns.Database
local L = ns.L

SLASH_TIMMYUICRAFT1 = "/cf"
SlashCmdList.TIMMYUICRAFT = function(message)
	local command, rest = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
	command = (command or ""):lower()
	if command == "cd" or command == "cooldowns" then
		local action, name = (rest or ""):match("^(%S*)%s*(.-)$")
		if action and action:lower() == "forget" and name ~= "" then
			ns.CooldownLines.Forget(name)
		else
			ns.CooldownLines.ShowList()
		end
		return
	end
	ns.Options.Open()
end

Events.On("ADDON_LOADED", function(name)
	if name == addonName then
		Database.Init()
	end
end)

--- True while the separate Craft Forever addon, which this part replaces, is loaded too.
function ns.OldAddonLoaded()
	local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("CraftForever")
	return loaded == true
end

-- Each module connects separately, so one failing module can't stop the others. With the old
-- Craft Forever addon still loaded, this part stays off (two recipe lists would fight).
Events.On("PLAYER_LOGIN", function()
	if ns.OldAddonLoaded() then
		ns.Print(Database.Imported() and L.OLD_ADDON_IMPORTED or L.OLD_ADDON_LOADED)
	end
end)
for _, module in ipairs({
	ns.Pricing,
	ns.PriceHistory,
	ns.Integration,
	ns.Costs,
	ns.Prices,
	ns.AuctionFavorites,
	ns.CooldownTab,
	ns.SideTabs,
	ns.Cooldowns,
	ns.CooldownLines,
	ns.CooldownReminder,
}) do
	Events.On("PLAYER_LOGIN", function()
		if not ns.OldAddonLoaded() then
			module.Init()
		end
	end)
end
