-- Alerts > Messages: the sound a message plays (none by default): one of the game's own sounds
-- (always there), EllesmereUI's alert sounds while it is loaded, or any sound shared through
-- LibSharedMedia.
--
-- Buff gained and buff expired messages register their sound with the game
-- (C_UnitAuras.AddAuraSound): the game itself plays it when one of the message's buffs lands on
-- you or leaves you, in combat too, when addons can't see auras at all. Registering is one of
-- the things the game refuses during combat, so a change made then is registered when the
-- fight ends. The other messages (+Combat, -Combat, spell and item ready) are shown by TimmyUI
-- itself, which plays their sound as it shows them; that works in combat too.
local _, ns = ...

local Sounds = {}
ns.Sounds = Sounds

local CHANNEL = "Master" -- heard whatever the effects volume, like EllesmereUI's alerts
local THROTTLE = 1 -- seconds between two plays of one aura sound
local TRIGGER = Enum and Enum.UnitAuraSoundTrigger or { Added = 0, Removed = 2 }
local AURA_TRIGGERS = { buffGained = TRIGGER.Added, buffExpired = TRIGGER.Removed }

-- The game's own sounds, in every client (by file ID, which both PlaySoundFile and the game's aura
-- sounds take): short and clear enough for an alert.
local GAME = {
	{ id = 567416, name = "SOUND_MAP_PING" }, -- Sound/Interface/MapPing.ogg
	{ id = 567439, name = "SOUND_QUEST_COMPLETE" }, -- Sound/Interface/iquestcomplete.ogg
	{ id = 567516, name = "SOUND_QUEST_UPDATE" }, -- Sound/Interface/iquestupdate.ogg
	{ id = 566564, name = "SOUND_BELL_ALLIANCE" }, -- Sound/Doodad/BellTollAlliance.ogg
	{ id = 565853, name = "SOUND_BELL_HORDE" }, -- Sound/Doodad/BellTollHorde.ogg
	{ id = 566652, name = "SOUND_BOAT_BELL" }, -- Sound/Doodad/BoatDockedWarning.ogg
	{ id = 566076, name = "SOUND_CHIME" }, -- Sound/Doodad/SimonGame_LargeBlueTree.ogg
	{ id = 569518, name = "SOUND_HUM" }, -- Sound/Spells/SimonGame_Visual_GameStart.ogg
	{ id = 567275, name = "SOUND_WAR_DRUMS" }, -- Sound/Event Sounds/Event_wardrum_ogre.ogg
}

local registered = {} -- the game's IDs of the aura sounds registered now
local pending = false -- a change waiting for the end of a fight

-- LibSharedMedia-3.0, if another addon loaded it.
local function SharedMedia()
	if not LibStub then
		return nil
	end
	local ok, lib = pcall(LibStub, "LibSharedMedia-3.0", true)
	return ok and type(lib) == "table" and lib or nil
end

-- EllesmereUI's alert sounds: paths, names and order by its own keys, or nil.
local function Ellesmere()
	local E = EllesmereUI
	if type(E) ~= "table" or type(E.BuildAlertSoundTables) ~= "function" then
		return nil
	end
	local ok, paths, names, order = pcall(E.BuildAlertSoundTables)
	if ok and type(paths) == "table" and type(names) == "table" and type(order) == "table" then
		return paths, names, order
	end
	return nil
end

--- The sounds to pick from: { { key, name } }: the game's, then EllesmereUI's, then
--- LibSharedMedia's. Keys are "game:<file ID>", "eui:<its key>" and "lsm:<its name>".
---@return table[]
function Sounds.Choices()
	local out = {}
	for _, sound in ipairs(GAME) do
		out[#out + 1] = { key = "game:" .. sound.id, name = ns.L[sound.name] }
	end
	local paths, names, order = Ellesmere()
	for _, key in ipairs(order or {}) do
		if paths[key] and type(names[key]) == "string" then
			out[#out + 1] = { key = "eui:" .. key, name = names[key] }
		end
	end
	local lsm = SharedMedia()
	local ok, list = false, nil
	if lsm and type(lsm.List) == "function" then
		ok, list = pcall(lsm.List, lsm, "sound")
	end
	for _, name in ipairs(ok and type(list) == "table" and list or {}) do
		if type(name) == "string" and name ~= "None" then
			out[#out + 1] = { key = "lsm:" .. name, name = name }
		end
	end
	return out
end

--- The file of sound `key` (a path, or a file ID), or nil when it is gone (its addon not loaded).
---@param key string?
function Sounds.Path(key)
	if type(key) ~= "string" then
		return nil
	end
	local kind, name = key:match("^(%a+):(.+)$")
	if kind == "game" then
		local id = tonumber(name)
		return id and id > 0 and id == math.floor(id) and id or nil
	elseif kind == "eui" then
		local paths = Ellesmere()
		return paths and paths[name] or nil
	elseif kind == "lsm" then
		local lsm = SharedMedia()
		if lsm and type(lsm.Fetch) == "function" then
			local ok, path = pcall(lsm.Fetch, lsm, "sound", name, true)
			if ok and (type(path) == "string" or type(path) == "number") and path ~= 1 then
				return path
			end
		end
	end
	return nil
end

--- The name of sound `key` for the options, or nil for no sound.
---@param key string?
---@return string?
function Sounds.Name(key)
	if type(key) ~= "string" then
		return nil
	end
	for _, choice in ipairs(Sounds.Choices()) do
		if choice.key == key then
			return choice.name
		end
	end
	return key:match("^%a+:(.+)$") or key
end

--- Plays sound `key` now (a message shown by TimmyUI, or a preview in the options).
---@param key string?
function Sounds.Play(key)
	local path = Sounds.Path(key)
	if path and PlaySoundFile then
		pcall(PlaySoundFile, path, CHANNEL)
	end
end

-- Whether the game plays buff messages' sounds itself.
local function GameHasAuraSounds()
	return C_UnitAuras ~= nil and C_UnitAuras.AddAuraSound ~= nil and C_UnitAuras.RemoveAuraSound ~= nil
end

--- A message TimmyUI shows plays its sound; buff messages' sounds are the game's to play (see
--- the top), unless the game can't.
---@param rule table
function Sounds.OnShown(rule)
	if rule.sound and not (AURA_TRIGGERS[rule.event] and GameHasAuraSounds()) then
		Sounds.Play(rule.sound)
	end
end

-- The game refuses aura sounds while it hides auras (combat).
local function Restricted()
	return InCombatLockdown() or ns.AurasSecret()
end

--- Registers the sounds of every enabled buff message with the game, in place of the earlier
--- ones; during a fight, when it ends.
function Sounds.Sync()
	if not GameHasAuraSounds() then
		return
	end
	if Restricted() then
		pending = true
		return
	end
	pending = false
	for _, id in ipairs(registered) do
		pcall(C_UnitAuras.RemoveAuraSound, id)
	end
	wipe(registered)
	for _, rule in ipairs(ns.Rules()) do
		local trigger = AURA_TRIGGERS[rule.event]
		local path = trigger and rule.enabled and Sounds.Path(rule.sound)
		for _, spell in ipairs(path and rule.spells or {}) do
			local info = { unitToken = "player", spellID = spell, outputChannel = CHANNEL, throttleSeconds = THROTTLE }
			if type(path) == "number" then
				info.soundFileID = path
			else
				info.soundFileName = path
			end
			local ok, id = pcall(C_UnitAuras.AddAuraSound, trigger, info)
			if ok and type(id) == "number" then
				registered[#registered + 1] = id
			elseif not ok then
				pending = true -- refused (a restriction began): again when it ends
			end
		end
	end
end

local function Retry()
	if pending then
		Sounds.Sync()
	end
end

function Sounds.Init()
	ns.On("RULES_CHANGED", Sounds.Sync)
	ns.RegisterEvent("PLAYER_REGEN_ENABLED", Retry)
	ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", function()
		C_Timer.After(0, Retry)
	end)
	-- Sounds of addons that load later (LibSharedMedia packs) are there by the first loading screen.
	ns.RegisterEvent("PLAYER_ENTERING_WORLD", Sounds.Sync)
	Sounds.Sync()
end
