-- /grey (and /greytools): the settings window, opened or closed; with words, the commands below (/grey setup:
-- the setup wizard). Commands of the addon's earlier names that still work: /timmy, as /grey; /timmyui and
-- /stf (from StatusText Forever), which open the settings or run a command.
local _, ns = ...
local L = ns.L

local Commands = {}
ns.Commands = Commands

local KINDS = {
	gained = "buffGained",
	gain = "buffGained",
	expired = "buffExpired",
	expire = "buffExpired",
	ready = "cooldownReady",
	cooldown = "cooldownReady",
	spell = "cooldownReady",
	item = "itemReady",
	items = "itemReady",
}
local MAX_BUFFS = 40

local function ListBuffs()
	if ns.AurasSecret() then
		ns.Print(L.BUFFS_SECRET)
		return
	end
	local found = 0
	for i = 1, MAX_BUFFS do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
		if not ok or not aura then
			break
		end
		local id, name = aura.spellId, aura.name
		if issecretvalue and (issecretvalue(id) or issecretvalue(name)) then
			break
		end
		if found == 0 then
			ns.Print(L.BUFFS_HEADER)
		end
		found = found + 1
		print(string.format("  %d - %s", id, name))
	end
	if found == 0 then
		ns.Print(L.BUFFS_NONE)
	end
end

-- How buff-gained rows fade, for /grey status.
function Commands.FadeText()
	local mode, channel, took = ns.Gains.FadeInfo()
	local text = mode == "age" and L.FADE_AGE or L.FADE_ANIMATION
	if channel then
		text = text .. " (" .. channel .. ")"
	end
	if took == false then
		text = text .. ", " .. L.FADE_REFUSED
	end
	return text
end

local function ListRules()
	ns.Print(L.LIST_HEADER)
	for i, rule in ipairs(ns.Rules()) do
		local spells = ""
		if rule.spells and #rule.spells > 0 then
			spells = " (" .. table.concat(rule.spells, ", ") .. ")"
		end
		local off = rule.enabled and "" or L.LIST_DISABLED
		print(L.LIST_ROW:format(i, L["EVENT_" .. rule.event], spells, ns.RuleText(rule), off))
	end
end

-- "gained 10060,1459 Some text" -> event, spell (or item) IDs, text
local function ParseAdd(rest)
	local kind, ids, text = rest:match("^(%a+)%s+([%d,%s]*%d)%s*(.*)$")
	local event = kind and KINDS[kind:lower()]
	if not event then
		return nil
	end
	local spells = ns.ParseSpellIDs(ids)
	if #spells == 0 then
		return nil
	end
	return event, spells, text
end

-- /grey profile: the profile in use and the others; /grey profile <name>: switch to it.
function Commands.Profile(rest)
	local Profiles = ns.Profiles
	local wanted = Profiles.CleanName(rest)
	if not wanted then
		ns.Print(L.PROFILE_LIST:format((Profiles.Current()), table.concat(Profiles.Names(), ", ")))
		return
	end
	local found
	for _, name in ipairs(Profiles.Names()) do
		if name:lower() == wanted:lower() then
			found = name
		end
	end
	if not found then
		ns.Print(L.PROFILE_MISSING:format(wanted))
		return
	end
	local done = Profiles.Use(found)
	ns.Print(done and L.PROFILE_SWITCHED:format(found) or L.PROFILE_COMBAT)
end

-- Samples in the feeds and the loot roll panel (those that are on).
function Commands.Test()
	ns.Feed.Test()
	ns.KillFeed.Test()
	if ns.BossLoot and ns.db.bossLoot then
		ns.BossLoot.Test()
	end
	if ns.LootRolls then
		ns.LootRolls.Test()
	end
end

function Commands.Run(input)
	input = (input or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local command, rest = input:match("^(%S*)%s*(.*)$")
	command = command:lower()
	if command == "" or command == "options" or command == "config" or command == "settings" then
		ns.Options.Open()
	elseif command == "setup" or command == "wizard" then
		ns.Wizard.Open()
	elseif command == "profile" or command == "profiles" then
		Commands.Profile(rest)
	elseif command == "move" or command == "unlock" then
		if not ns.Mover.IsUnlocked() then
			ns.Mover.Toggle()
		end
	elseif command == "lock" then
		if ns.Mover.IsUnlocked() then
			ns.Mover.Toggle()
		end
	elseif command == "test" then
		Commands.Test()
	elseif command == "reset" then
		ns.Feed.ResetPosition()
		ns.Print(L.POSITION_RESET)
	elseif command == "buffs" then
		ListBuffs()
	elseif command == "trinkets" or command == "trinket" then
		if ns.Trinkets then
			ns.Trinkets.Command(rest)
		end
	elseif command == "guild" then
		if ns.GuildLogWindow then
			ns.GuildLogWindow.Toggle()
		end
	elseif command == "loot" then
		if ns.LootAnswer then
			ns.LootAnswer.Toggle()
		else
			ns.Print(L.RESTART_NEEDED) -- an update installed while the game ran
		end
	elseif command == "council" or command == "lc" then
		if not ns.LootBoard then
			ns.Print(L.RESTART_NEEDED)
		elseif rest:lower() == "test" then
			ns.LootBoard.Test()
		elseif rest:lower() == "log" then
			if ns.LootLogWindow then
				ns.LootLogWindow.Toggle()
			else
				ns.Print(L.RESTART_NEEDED)
			end
		else
			ns.LootBoard.Open()
		end
	elseif command == "version" or command == "versions" then
		if ns.VersionWindow then
			ns.VersionWindow.Toggle()
		else
			ns.Print(L.RESTART_NEEDED)
		end
	elseif command == "bis" then
		if ns.BisWindow then
			ns.BisWindow.Toggle()
		else
			ns.Print(L.RESTART_NEEDED)
		end
	elseif command == "list" then
		ListRules()
	elseif command == "status" then
		local yes, no = L.YES, L.NO
		ns.Print(
			L.STATUS:format(
				ns.VERSION or "?",
				ns.Gains.Available() and yes or no,
				Commands.FadeText(),
				ns.AurasSecret() and yes or no,
				ns.Gains.GroupCount(),
				ns.Gains.Pending() and yes or no,
				ns.Feed.FontPath() or "?"
			)
		)
		if ns.Buffs and ns.Buffs.Frame() then
			ns.Print(L.STATUS_BUFFS:format(ns.Buffs.Status()))
		end
		if ns.BindConfirm then
			local remember = ns.db.rememberBinds and L.YES or L.NO
			ns.Print(L.STATUS_BINDS:format(remember, ns.BindConfirm.Count(), ns.BindConfirm.Status()))
		end
	elseif command == "add" then
		local event, spells, text = ParseAdd(rest)
		if not event then
			ns.Print(L.ADD_USAGE)
			return
		end
		local index = ns.AddRule({ event = event, spells = spells, text = text })
		if index then
			ns.Print(L.ADDED:format(index, ns.RuleText(ns.Rules()[index])))
		end
	elseif command == "remove" or command == "delete" then
		local index = tonumber(rest)
		if index and ns.RemoveRule(index) then
			ns.Print(L.REMOVED:format(index))
		else
			ns.Print(L.BAD_INDEX:format(rest))
		end
	else
		for _, line in ipairs(L.HELP) do
			print(line)
		end
	end
end

-- /grey alone opens or closes the settings window; with words, the commands above.
function Commands.RunGrey(input)
	local words = (input or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if words == "" then
		ns.Options.Toggle()
	else
		Commands.Run(words)
	end
end

function Commands.Init()
	SLASH_TIMMYUI1 = "/timmyui"
	SLASH_TIMMYUI2 = "/stf"
	SlashCmdList.TIMMYUI = Commands.Run
	SLASH_TIMMYUISETTINGS1 = "/grey"
	SLASH_TIMMYUISETTINGS2 = "/greytools"
	SLASH_TIMMYUISETTINGS3 = "/timmy"
	SlashCmdList.TIMMYUISETTINGS = Commands.RunGrey
end
