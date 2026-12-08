local _, timmyUI = ...
local ns = timmyUI.Craft

--- Chat lines for the profession cooldowns (Model/Cooldowns.lua): "Ready on Tim: Mooncloth."
--- when a character's cooldown is ready (each once; at login for those that came ready while
--- you were away; Professions > Say when cooldowns are ready), a countdown to each as the daily
--- reset's ("Mooncloth on Tim ready in 10 minutes." 1 hour, 30, 10, 5 and 1 minute before, then the
--- ready line; Professions > Countdown in chat), and every character's cooldowns on demand (/cf
--- cd, or Professions > Your characters' cooldowns > Show). Lines due during a fight come when it
--- ends (a countdown line with the time left then): a chat line printed during a fight can make
--- the chat window's own code fail.
---@class CraftCooldownLines
local Lines = ns.CooldownLines
local Cooldowns = ns.Cooldowns
local Database = ns.Database
local Events = ns.Events
local Format = ns.Format
local L = ns.L

local READY = "40ff40"
local MARKS = { 3600, 1800, 600, 300, 60 } -- seconds before a cooldown is ready that get a line
local generation = 0 -- the current wait for the next cooldown (a newer check replaces it)
local countdown = 0 -- the countdown's current wait for its next mark
local heldCheck, heldList = false, false
local heldSoon = {} -- countdown lines that came due during a fight: { entry, def }
-- The seconds each cooldown had left at the countdown's last look: [entry] = { [key] = seconds }.
local lastLeft = setmetatable({}, { __mode = "k" })

--- Says which cooldowns are ready (each once), then waits for the next one to be. The countdown
--- ends with this line too.
function Lines.Check()
	generation = generation + 1
	local mine = generation
	if not (Database.Get("cooldownAlerts") or Database.Get("cooldownCountdown")) then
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

-- "Mooncloth on Tim ready in 10 minutes.": `seconds` before `def` is ready on `entry`, in whole
-- minutes rounded up.
local function SoonLine(entry, def, seconds)
	local who = Format.ClassColored(entry.name, entry.class)
	local minutes = math.max(1, math.ceil(seconds / 60))
	if minutes >= 60 then
		return L.CD_SOON_HOUR:format(def.name, who)
	elseif minutes == 1 then
		return L.CD_SOON_MINUTE:format(def.name, who)
	end
	return L.CD_SOON_MINUTES:format(def.name, who, minutes)
end

-- One look at every running cooldown: a line for each that passed one of the marks since the last
-- look (during a fight, held for its end; a mark passed before the first look says nothing).
-- Returns the seconds until the next mark of any of them, or nil when none is running.
local function Look()
	local now, wait = time(), nil
	for _, character in ipairs(Cooldowns.List(now)) do
		local entry = character.entry
		local seen = lastLeft[entry] or {}
		lastLeft[entry] = seen
		for _, cooldown in ipairs(character.cooldowns) do
			local def, left = cooldown.def, cooldown.left
			local before = seen[def.key]
			seen[def.key] = left > 0 and left or nil
			for _, mark in ipairs(left > 0 and before and MARKS or {}) do
				if before > mark and left <= mark then
					if InCombatLockdown() then
						heldSoon[#heldSoon + 1] = { entry = entry, def = def }
					else
						ns.Print(SoonLine(entry, def, left))
					end
					break
				end
			end
			for _, mark in ipairs(left > 0 and MARKS or {}) do
				if mark < left then
					wait = math.min(wait or math.huge, left - mark)
					break
				end
			end
		end
	end
	return wait
end

--- The countdown: looks at the cooldowns, then waits for the next mark (a newer call replaces it).
function Lines.Countdown()
	countdown = countdown + 1
	local mine = countdown
	if not Database.Get("cooldownCountdown") then
		return
	end
	local wait = Look()
	if wait then
		C_Timer.After(wait, function()
			if mine == countdown then
				Lines.Countdown()
			end
		end)
	end
end

-- The countdown lines that came due during a fight, with the time left now (one that is ready by
-- now has its ready line instead).
local function SayHeld()
	local now = time()
	for _, held in ipairs(heldSoon) do
		local ready = held.entry.ready[held.def.key]
		local left = ready and ready - now
		if left and left > 0 and left <= MARKS[1] then
			ns.Print(SoonLine(held.entry, held.def, left))
		end
	end
	heldSoon = {}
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
	Events.On("CF_COOLDOWNS_CHANGED", function()
		Lines.Check()
		Lines.Countdown()
	end)
	Events.On("CF_SETTINGS_CHANGED", function(key)
		if key == "cooldownAlerts" or key == "cooldownCountdown" then
			Lines.Check()
		end
		if key == "cooldownCountdown" then
			-- A new start: marks passed while it was off say nothing.
			lastLeft = setmetatable({}, { __mode = "k" })
			heldSoon = {}
			Lines.Countdown()
		end
	end)
	Events.On("PLAYER_REGEN_ENABLED", function()
		if heldCheck then
			heldCheck = false
			Lines.Check()
		end
		if #heldSoon > 0 then
			SayHeld()
		end
		if heldList then
			heldList = false
			Lines.ShowList()
		end
	end)
	-- Once this character's cooldowns are read: what came ready while you were away.
	C_Timer.After(3, function()
		Lines.Check()
		Lines.Countdown()
	end)
end
