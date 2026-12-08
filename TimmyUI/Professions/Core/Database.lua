local _, timmyUI = ...
local ns = timmyUI.Craft

--- Saved variables: TimmyUIDB.craft, account-wide. It holds the list's collapsed categories, the
--- reagents the player unticked in the cost panel (excluded) and the Prices tab's favorite items
--- (prices.favorites: [item ID] = true). The settings are in TimmyUI's profile in use
--- (Core/Profiles.lua hands them over with UseSettings); without TimmyUI's profiles (the tests of
--- this part alone), in TimmyUIDB.craft.settings. Data written by
--- a newer version is never modified: the addon keeps an in-memory copy instead and warns.
--- The first time, the separate Craft Forever addon's CraftForeverDB is copied in (when that
--- addon is still loaded, its saved variables are there to read).
---@class CraftDatabase
local Database = ns.Database
local Events = ns.Events
local L = ns.L

--- Default value of every setting. Keys here are the only settings this part knows about. Its
--- features start off, as all of TimmyUI's do (the setup wizard switches on the ones wanted).
Database.DEFAULTS = {
	-- Recipe list.
	listOverlay = false,
	sortMode = "category", -- "category" | "profit"
	rowHeight = 16, -- 16 (compact) or 20 (Blizzard's height)
	showProfit = true,
	colorByDifficulty = true,
	skillUpIcons = false,
	-- Recipe panel.
	showCosts = false,
	-- Prices.
	staleDays = 7,
	ignoreStale = false,
	pricesTab = false, -- the Prices tab on the Professions window's right side
	-- Cooldowns: a chat line when one is ready, a countdown to it, a reminder at login, and the
	-- tab that lists them.
	cooldownAlerts = false,
	cooldownCountdown = false, -- chat lines 1 hour, 30, 10, 5 and 1 minute before one is ready
	cooldownReminder = false, -- at login, a window with those ready within 8 hours
	cooldownsTab = false, -- the Cooldowns tab under the Prices tab
}

--- Allowed values of the settings that are a choice between a few strings or numbers.
Database.CHOICES = {
	rowHeight = { 16, 20 },
	sortMode = { "category", "profit" },
}

--- Allowed ranges of numeric settings.
Database.RANGES = {
	staleDays = { 1, 60 },
}

-- Numbered migrations: MIGRATIONS[n] upgrades data from schema n - 1 to n.
local MIGRATIONS = {
	-- 2: the recipe pages, unlearned recipes and leveling advice were removed, with what they
	-- recorded (merchant and trainer visits, NPC names, skill-ups, probe results).
	[2] = function(data)
		data.observed, data.names, data.probe, data.verify = nil, nil, nil, nil
		local settings = type(data.settings) == "table" and data.settings or {}
		if settings.valueColumn == "off" then
			settings.showProfit = false
		end
	end,
}

local account ---@type table
local settings ---@type table the settings in use
local readOnly = false
local imported = false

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

local function IsValid(key, value)
	local default = Database.DEFAULTS[key]
	if type(value) ~= type(default) then
		return false
	end
	local choices = Database.CHOICES[key]
	if choices then
		for _, choice in ipairs(choices) do
			if choice == value then
				return true
			end
		end
		return false
	end
	local range = Database.RANGES[key]
	if range then
		return value >= range[1] and value <= range[2] and value == math.floor(value)
	end
	return true
end

local function FillDefaults(values)
	for key, default in pairs(Database.DEFAULTS) do
		if not IsValid(key, values[key]) then
			values[key] = default
		end
	end
	-- Settings that a later version removed.
	for key in pairs(values) do
		if Database.DEFAULTS[key] == nil then
			values[key] = nil
		end
	end
end

--- Upgrades data in place. Returns false when the data is unusable or newer than this
--- version understands.
local function Upgrade(data)
	if type(data) ~= "table" then
		return false
	end
	local schema = data.schema
	if type(schema) ~= "number" or schema > ns.SCHEMA then
		return false
	end
	for version = schema + 1, ns.SCHEMA do
		if MIGRATIONS[version] then
			MIGRATIONS[version](data)
		end
		data.schema = version
	end
	return true
end

local SECTIONS = { "settings", "ui", "excluded" }

--- Loads the saved variables. Called once, at ADDON_LOADED.
function Database.Init()
	if type(TimmyUIDB) ~= "table" then
		TimmyUIDB = {}
	end
	if TimmyUIDB.craft == nil and type(CraftForeverDB) == "table" then
		TimmyUIDB.craft = Copy(CraftForeverDB)
		imported = true
	end
	if TimmyUIDB.craft == nil then
		TimmyUIDB.craft = { schema = ns.SCHEMA }
	end
	if Upgrade(TimmyUIDB.craft) then
		account = TimmyUIDB.craft
	else
		readOnly = true
		account = { schema = ns.SCHEMA }
		ns.Print(L.DATA_FROM_NEWER_VERSION)
	end
	for _, section in ipairs(SECTIONS) do
		if type(account[section]) ~= "table" then
			account[section] = {}
		end
	end
	-- What the redesigned overview page (since removed) kept: its ticker's materials and the
	-- recipes its best crafts and market ranked.
	account.materials, account.recipes = nil, nil
	FillDefaults(account.settings)
	settings = account.settings
	-- TimmyUI's profile hands over its settings once both have loaded.
	if timmyUI.Profiles then
		timmyUI.Profiles.LinkCraft(false)
	end
end

--- Whether the saved variables are loaded.
---@return boolean
function Database.IsReady()
	return account ~= nil
end

--- The part's own settings (TimmyUIDB.craft.settings, from before profiles), or nil once a
--- profile's are in use.
---@return table?
function Database.AccountSettings()
	return account.settings
end

--- Uses `tbl` as the settings (a profile's): checked and filled with defaults; the part's own
--- are no longer kept. `announce`: CF_SETTINGS_CHANGED for each setting that changed.
---@param tbl table
---@param announce boolean?
function Database.UseSettings(tbl, announce)
	FillDefaults(tbl)
	local before = settings
	settings = tbl
	account.settings = nil
	if announce and before and before ~= tbl then
		for key in pairs(Database.DEFAULTS) do
			if before[key] ~= tbl[key] then
				Events.Fire("CF_SETTINGS_CHANGED", key, tbl[key])
			end
		end
	end
end

---@return boolean
function Database.IsReadOnly()
	return readOnly
end

--- True when this session copied the Craft Forever addon's saved variables in.
---@return boolean
function Database.Imported()
	return imported
end

--- The live settings table.
---@return table
function Database.Settings()
	return settings
end

function Database.Get(key)
	return settings[key]
end

--- Stores a setting and notifies listeners with CF_SETTINGS_CHANGED(key, value). Invalid
--- values are refused.
---@return boolean stored
function Database.Set(key, value)
	if not IsValid(key, value) then
		return false
	end
	if settings[key] == value then
		return true
	end
	settings[key] = value
	Events.Fire("CF_SETTINGS_CHANGED", key, value)
	return true
end

--- A top-level table of the saved variables (such as "ui"), created on first use.
---@param name string
---@return table
function Database.Section(name)
	local section = account[name]
	if type(section) ~= "table" then
		section = {}
		account[name] = section
	end
	return section
end
