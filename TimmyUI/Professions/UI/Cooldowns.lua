local _, timmyUI = ...
local ns = timmyUI.Craft

--- Chat lines for the profession cooldowns (Model/Cooldowns.lua): "Ready on Tim: Mooncloth."
--- when a character's cooldown is ready (each once; at login for those that came ready while
--- you were away; Professions > Say when cooldowns are ready), and every character's cooldowns
--- on demand (/cf cd, or Professions > Your characters' cooldowns > Show). Lines due during a
--- fight come when it ends: a chat line printed during a fight can make the chat window's own
--- code fail.
---@class CraftCooldownLines
local Lines = ns.CooldownLines
local Cooldowns = ns.Cooldowns
local Database = ns.Database
local Events = ns.Events
local Format = ns.Format
local L = ns.L

local READY = "40ff40"
local generation = 0 -- the current wait for the next cooldown (a newer check replaces it)
local heldCheck, heldList = false, false

--- Says which cooldowns are ready (each once), then waits for the next one to be.
function Lines.Check()
	generation = generation + 1
	local mine = generation
	if not Database.Get("cooldownAlerts") then
		return
	end
	if InCombatLockdown() then
		heldCheck = true
		return
	end
	local now = time()
	for _, ready in ipairs(Cooldowns.TakeReady(now)) do
		local names = {}
		for _, def in ipairs(ready.defs) do
			names[#names + 1] = def.name
		end
		ns.Print(
			L.CD_READY_ON:format(Format.ClassColored(ready.entry.name, ready.entry.class), table.concat(names, ", "))
		)
	end
	local nextAt = Cooldowns.NextReady(now)
	if nextAt then
		C_Timer.After(nextAt - now + 1, function()
			if mine == generation then
				Lines.Check()
			end
		end)
	end
end

--- Every character's cooldowns in chat, with the time left.
function Lines.ShowList()
	if InCombatLockdown() then
		heldList = true
		return
	end
	local list = Cooldowns.List(time())
	if #list == 0 then
		ns.Print(L.CD_NONE)
		return
	end
	ns.Print(L.CD_LIST)
	for _, character in ipairs(list) do
		local parts = {}
		for _, cooldown in ipairs(character.cooldowns) do
			local left = cooldown.left > 0 and Format.TimeLeft(cooldown.left) or Format.Color(L.CD_READY, READY)
			parts[#parts + 1] = cooldown.def.name .. " " .. left
		end
		print(
			"    "
				.. Format.ClassColored(character.entry.name, character.entry.class)
				.. ": "
				.. table.concat(parts, ", ")
		)
	end
end

--- /cf cd forget <name>: drops a character's cooldowns (deleted, or no longer crafting).
function Lines.Forget(name)
	local count = Cooldowns.Forget(name)
	ns.Print(count > 0 and L.CD_FORGOT:format(name) or L.CD_UNKNOWN_CHARACTER:format(name))
end

function Lines.Init()
	Events.On("CF_COOLDOWNS_CHANGED", Lines.Check)
	Events.On("CF_SETTINGS_CHANGED", function(key)
		if key == "cooldownAlerts" then
			Lines.Check()
		end
	end)
	Events.On("PLAYER_REGEN_ENABLED", function()
		if heldCheck then
			heldCheck = false
			Lines.Check()
		end
		if heldList then
			heldList = false
			Lines.ShowList()
		end
	end)
	-- Once this character's cooldowns are read: what came ready while you were away.
	C_Timer.After(3, Lines.Check)
end
