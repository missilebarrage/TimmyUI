-- Profiles: TimmyUI's settings saved by name. A profile holds every setting of /timmy, the frame
-- positions, the alert messages, the buff lists (with its picks for dungeons and raids) and the
-- Professions part's settings. Each character uses one (TimmyUIDB.profileKeys[GUID]) and several
-- can share one; a character that hasn't picked one uses the profile for new characters
-- (TimmyUIDB.defaultProfile, "Default" at first). The rest of what TimmyUI saves belongs to the
-- whole account: flight path labels, remembered binds, waypoints, loot and price history,
-- cooldowns.
--
-- ns.db reads and writes a setting (a key of ns.DEFAULTS), the messages (rules) or the buff lists
-- in the profile in use, and anything else in TimmyUIDB, so the rest of TimmyUI needn't know about
-- profiles.
-- Switching announces each setting whose value changes (SETTING_CHANGED), the messages
-- (RULES_CHANGED) and the Professions settings (CF_SETTINGS_CHANGED), so everything follows at
-- once, then PROFILE_CHANGED. Not in combat: some frames can't change then.
--
-- Saved in TimmyUIDB.profiles: [name] = { <settings>, rules = { ... }, craft = { ... },
-- buffPresets = { ... }, buffPresetNext = n, buffPicks = { dungeon = ID, raid = ID }, buffActive = ID or 0,
-- buffWhere = "outside", "dungeon" or "raid" }.
local _, ns = ...
local L = ns.L

local Profiles = {}
ns.Profiles = Profiles

Profiles.DEFAULT = "Default"
local MAX_NAME_BYTES = 48

local account -- TimmyUIDB
local active, activeName -- the profile in use and its name
local me -- this character's GUID, once the game says it

-- The keys a profile holds: every setting, the messages and the buff lists.
local IN_PROFILE = {
	rules = true,
	buffPresets = true,
	buffPresetNext = true,
	buffPicks = true,
	buffActive = true,
	buffWhere = true,
}
for key in pairs(ns.DEFAULTS) do
	IN_PROFILE[key] = true
end

-- ns.db: the profile's settings and messages, the account's everything else.
local view = setmetatable({}, {
	__index = function(_, key)
		if IN_PROFILE[key] then
			return active[key]
		end
		return account[key]
	end,
	__newindex = function(_, key, value)
		if IN_PROFILE[key] then
			active[key] = value
		else
			account[key] = value
		end
	end,
})

-- WoW Forever: character names are unique in the region (a first name and a surname), and the
-- realm name the game gives is the instance you landed on, or nothing.
local function Regional()
	if not RegionalUniqueNamesEnabled then
		return false
	end
	local ok, enabled = pcall(RegionalUniqueNamesEnabled)
	return ok and enabled == true
end

local function Copy(value)
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for key, inner in pairs(value) do
		out[key] = Copy(inner)
	end
	return out
end

--- This character's name: on WoW Forever with its surname ("Tim Ashvale"), since first names repeat.
function Profiles.PlayerName()
	local name, second = UnitName("player")
	if type(name) ~= "string" then
		return nil
	end
	if type(second) == "string" and second ~= "" and Regional() then
		return name .. " " .. second
	end
	return name
end

local function PlayerGUID()
	local guid = UnitGUID and UnitGUID("player")
	if type(guid) == "string" and guid ~= "" and not (issecretvalue and issecretvalue(guid)) then
		return guid
	end
	return nil
end

--- A name as typed: no colour codes or other escapes, one space between words, at most 48 bytes
--- (whole letters); nil when nothing is left.
function Profiles.CleanName(text)
	if type(text) ~= "string" then
		return nil
	end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|", "")
	text = text:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	text = ns.Truncate(text, MAX_NAME_BYTES):gsub(" $", "")
	return text ~= "" and text or nil
end

-- The profile whose name is `name` in another case, unless it is `except`.
local function Clash(profiles, name, except)
	local lower = name:lower()
	for each in pairs(profiles) do
		if each ~= except and each:lower() == lower then
			return each
		end
	end
	return nil
end

--- `base`, or "base 2", "base 3"... whichever no profile has yet.
function Profiles.FreeName(base)
	base = Profiles.CleanName(base) or L.PROFILE_NEW
	local name, number = base, 1
	while Clash(account.profiles, name) do
		number = number + 1
		name = ns.Truncate(base, MAX_NAME_BYTES - 4) .. " " .. number
	end
	return name
end

--- The profile character `guid` uses (the profile for new characters when it hasn't picked one).
function Profiles.For(guid)
	return guid and account.profileKeys[guid] or account.defaultProfile
end

--- The Professions part's settings: this profile's (from before profiles, the part's own become
--- the profile's). Linked as soon as both TimmyUI and the part have loaded their saved
--- variables, whichever comes first.
function Profiles.LinkCraft(announce)
	local Database = ns.Craft and ns.Craft.Database
	if not (active and Database and Database.IsReady and Database.IsReady()) then
		return
	end
	if type(active.craft) ~= "table" then
		active.craft = Database.AccountSettings() or {}
	end
	Database.UseSettings(active.craft, announce)
end

-- Puts `profile` in use; `announce`: tell everything what changed.
local function Activate(name, profile, announce)
	local before = active
	active, activeName = profile, name
	Profiles.LinkCraft(announce)
	if announce and before and before ~= profile then
		for key in pairs(ns.DEFAULTS) do
			if before[key] ~= profile[key] then
				ns.Fire("SETTING_CHANGED", key, profile[key])
			end
		end
		ns.Fire("RULES_CHANGED")
	end
	ns.Fire("PROFILE_CHANGED", name)
end

local function Clean(db)
	-- In order, so which of two names that clash stays is always the same.
	local names = {}
	for name in pairs(db.profiles) do
		if type(name) == "string" then
			names[#names + 1] = name
		end
	end
	table.sort(names)
	local profiles = {}
	for _, name in ipairs(names) do
		local clean, profile = Profiles.CleanName(name), db.profiles[name]
		if clean and type(profile) == "table" and not Clash(profiles, clean) then
			profiles[clean] = ns.CleanProfile(profile)
		end
	end
	if next(profiles) == nil then
		profiles[Profiles.DEFAULT] = ns.CleanProfile({})
	end
	db.profiles = profiles
	if type(db.defaultProfile) ~= "string" or not profiles[db.defaultProfile] then
		local first
		for name in pairs(profiles) do
			first = (not first or name < first) and name or first
		end
		db.defaultProfile = profiles[Profiles.DEFAULT] and Profiles.DEFAULT or first
	end
	local keys = {}
	for guid, name in pairs(type(db.profileKeys) == "table" and db.profileKeys or {}) do
		if type(guid) == "string" and type(name) == "string" and profiles[name] then
			keys[guid] = name
		end
	end
	db.profileKeys = keys
	local characters = {}
	for guid, info in pairs(type(db.characters) == "table" and db.characters or {}) do
		if type(guid) == "string" and type(info) == "table" and type(info.name) == "string" then
			characters[guid] = {
				name = info.name,
				realm = type(info.realm) == "string" and info.realm or nil,
				class = type(info.class) == "string" and info.class or nil,
			}
		end
	end
	db.characters = characters
end

--- Called by ns.InitDB with TimmyUIDB: the profiles, checked, and this character's in use (ns.db).
function Profiles.Init(db)
	account = db
	if type(db.profiles) ~= "table" then
		-- From before profiles: the account's settings and messages become the Default profile.
		local profile = {}
		for key in pairs(IN_PROFILE) do
			profile[key] = db[key]
		end
		db.profiles = { [Profiles.DEFAULT] = profile }
	end
	-- The account keeps none of them itself.
	for key in pairs(IN_PROFILE) do
		db[key] = nil
	end
	Clean(db)
	me = PlayerGUID()
	local name = Profiles.For(me)
	active, activeName = db.profiles[name], name
	ns.db = view
	Profiles.LinkCraft(false)
end

--- At login: the character (when the game didn't say who it was as TimmyUI loaded) and what it
--- is, for the Profiles page's list of characters.
function Profiles.Login()
	local guid = PlayerGUID()
	if not guid then
		return
	end
	if guid ~= me then
		me = guid
		local name = Profiles.For(me)
		if account.profiles[name] ~= active then
			Activate(name, account.profiles[name], true)
		end
	end
	local _, class = UnitClass("player")
	local realm = not Regional() and GetRealmName and GetRealmName()
	account.characters[me] = {
		name = Profiles.PlayerName(),
		realm = type(realm) == "string" and realm ~= "" and realm or nil,
		class = type(class) == "string" and class or nil,
	}
end

--- The profile in use: its name and table.
function Profiles.Current()
	return activeName, active
end

--- Every profile's name, in alphabetical order.
function Profiles.Names()
	local names = {}
	for name in pairs(account.profiles) do
		names[#names + 1] = name
	end
	table.sort(names, function(a, b)
		return a:lower() < b:lower()
	end)
	return names
end

function Profiles.Get(name)
	return account.profiles[name]
end

--- The profile new characters use.
function Profiles.DefaultName()
	return account.defaultProfile
end

function Profiles.SetDefault(name)
	if not account.profiles[name] then
		return false
	end
	account.defaultProfile = name
	ns.Fire("PROFILE_CHANGED", activeName)
	return true
end

--- The characters TimmyUI has seen log in: { guid, name, realm, class, profile, me }, this one
--- first, then by name.
function Profiles.Characters()
	local list = {}
	for guid, info in pairs(account.characters) do
		list[#list + 1] = {
			guid = guid,
			name = info.name,
			realm = info.realm,
			class = info.class,
			profile = Profiles.For(guid),
			me = guid == me,
		}
	end
	table.sort(list, function(a, b)
		if a.me ~= b.me then
			return a.me
		end
		if a.name ~= b.name then
			return a.name < b.name
		end
		return a.guid < b.guid
	end)
	return list
end

--- This character uses profile `name`, at once. Returns whether it does (not in combat).
function Profiles.Use(name)
	local profile = account.profiles[name]
	if not profile then
		return false, "MISSING"
	end
	if InCombatLockdown() then
		return false, "COMBAT"
	end
	if me then
		account.profileKeys[me] = name
	end
	if profile ~= active then
		Activate(name, profile, true)
	else
		activeName = name
		ns.Fire("PROFILE_CHANGED", name)
	end
	return true
end

--- Character `guid` uses profile `name` (from its next login; this character's at once).
function Profiles.Assign(guid, name)
	if guid == me then
		return Profiles.Use(name)
	end
	if not account.profiles[name] then
		return false, "MISSING"
	end
	account.profileKeys[guid] = name
	ns.Fire("PROFILE_CHANGED", activeName)
	return true
end

--- Forgets another character: off the list, and its pick gone.
function Profiles.Forget(guid)
	if guid == me then
		return false
	end
	account.characters[guid] = nil
	account.profileKeys[guid] = nil
	if ns.TrinketRotation then
		ns.TrinketRotation.Forget(guid) -- its trinket lists
	end
	if ns.AuctionSales then
		ns.AuctionSales.Forget(guid) -- its auction sales
	end
	ns.Fire("PROFILE_CHANGED", activeName)
	return true
end

--- A new profile, a copy of the one in use, named `name` (this character's name unless given; a
--- free one), and this character uses it. Returns its name.
function Profiles.New(name)
	if InCombatLockdown() then
		return nil, "COMBAT"
	end
	name = Profiles.FreeName(name or Profiles.PlayerName())
	account.profiles[name] = Copy(active)
	Profiles.Use(name)
	return name
end

--- Renames profile `old`. Returns the new name, or nil and why ("EMPTY", "TAKEN").
function Profiles.Rename(old, text)
	if not account.profiles[old] then
		return nil, "MISSING"
	end
	local name = Profiles.CleanName(text)
	if not name then
		return nil, "EMPTY"
	end
	if name == old then
		return name
	end
	if Clash(account.profiles, name, old) then
		return nil, "TAKEN"
	end
	account.profiles[name], account.profiles[old] = account.profiles[old], nil
	for guid, each in pairs(account.profileKeys) do
		if each == old then
			account.profileKeys[guid] = name
		end
	end
	if account.defaultProfile == old then
		account.defaultProfile = name
	end
	if activeName == old then
		activeName = name
	end
	ns.Fire("PROFILE_CHANGED", activeName)
	return name
end

--- Deletes profile `name` (not the one for new characters). Characters that used it go to that
--- one, this character at once.
function Profiles.Delete(name)
	if not account.profiles[name] then
		return false, "MISSING"
	end
	if name == account.defaultProfile then
		return false, "DEFAULT"
	end
	if name == activeName and InCombatLockdown() then
		return false, "COMBAT"
	end
	account.profiles[name] = nil
	for guid, each in pairs(account.profileKeys) do
		if each == name then
			account.profileKeys[guid] = nil
		end
	end
	if name == activeName then
		local fallback = account.defaultProfile
		Activate(fallback, account.profiles[fallback], true)
	else
		ns.Fire("PROFILE_CHANGED", activeName)
	end
	return true
end

-- The profile in use becomes `profile` (its contents), told to everything.
local function Replace(profile)
	account.profiles[activeName] = profile
	Activate(activeName, profile, true)
end

--- Profile `source`'s settings, messages and Professions settings replace the ones in use.
function Profiles.CopyFrom(source)
	local profile = account.profiles[source]
	if not profile or profile == active then
		return false, "MISSING"
	end
	if InCombatLockdown() then
		return false, "COMBAT"
	end
	Replace(Copy(profile))
	return true
end

--- The profile in use back to the defaults: every feature off, the two combat messages (off).
function Profiles.Reset()
	if InCombatLockdown() then
		return false, "COMBAT"
	end
	Replace(ns.CleanProfile({}))
	return true
end
