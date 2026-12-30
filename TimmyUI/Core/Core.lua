-- Shared pieces: saved settings and messages, events, and the checks for what the game lets
-- an addon read about auras right now.
--
-- The name: people see Grey Tools (L.TITLE). It was TimmyUI until 0.1.19, and what the game and other players'
-- copies know it by keeps that name, so that updating loses nobody anything: the folder and the saved data
-- (TimmyUIDB), the loot council's messages (TimmyUILC), shared buff lists (!TUIB1!), the key bindings
-- (Bindings.xml) and the frames' names (macros, other addons' anchors).
local ADDON, ns = ...
local L = ns.L

ns.ADDON = ADDON
ns.VERSION = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version") or nil

------------------------------------------------------------------------------
-- Settings

-- 2: settings and messages in profiles (Core/Profiles.lua). 3: the trinket list's item tooltips
-- off. 4: the minimap button on (see ns.InitDB for both).
local SCHEMA = 4

-- What a message can react to, in the order the editor lists them.
-- ("cooldownReady" is "Spell ready": its key is from before items could have one too. "range":
-- a spell failed for being out of range, Alerts/Range.lua.)
ns.EVENTS = { "combatStart", "combatEnd", "buffGained", "buffExpired", "cooldownReady", "itemReady", "range" }
local EVENT_SET = {}
for _, event in ipairs(ns.EVENTS) do
	EVENT_SET[event] = true
end
-- Events that need IDs, kept in a message's `spells`: spell IDs, but item IDs for ITEM_EVENTS.
ns.ID_EVENTS = { buffGained = true, buffExpired = true, cooldownReady = true, itemReady = true }
ns.ITEM_EVENTS = { itemReady = true }

-- Message colours (RRGGBB) when a message has none of its own.
ns.DEFAULT_COLORS = {
	combatStart = "ff5a5a",
	combatEnd = "5aff5a",
	buffGained = "ffd200",
	buffExpired = "ff8a3a",
	cooldownReady = "5ad8ff",
	itemReady = "c896ff",
	range = "ff7f7f",
}

-- min, max, step
ns.RANGES = {
	hold = { 0.5, 10, 0.5 },
	fade = { 0, 3, 0.1 },
	fontSize = { 10, 48, 1 },
	lootHide = { 5, 120, 1 },
	lootTextSize = { 10, 20, 1 },
	lootWidth = { 200, 600, 10 },
	xpBarWidth = { 300, 1200, 10 },
	flightLabelSize = { 8, 20, 1 },
	djTrackerBg = { 0, 100, 5 },
	trinketScale = { 50, 200, 5 },
	trinketGap = { 0, 40, 1 },
	trinketAlpha = { 0, 100, 5 },
	trinketCombatAlpha = { 0, 100, 5 },
	trinketColumns = { 1, 10, 1 },
	trinketListScale = { 50, 200, 5 },
	trinketSoon = { 0, 120, 5 },
	trinketDelay = { 0, 600, 5 },
	minimapAngle = { 0, 359.9, 0.1 }, -- degrees
}

ns.CHOICES = {
	outline = { "NONE", "OUTLINE", "THICKOUTLINE" },
	grow = { "UP", "DOWN" },
	lootGrow = { "DOWN", "UP" },
	trinketLayout = { "HORIZONTAL", "VERTICAL" },
	trinketShow = { "ALWAYS", "COMBAT", "NOCOMBAT" },
	trinketOpen = { "HOVER", "SHIFT", "CLICK" },
	trinketSide = { "AUTO", "UP", "DOWN", "LEFT", "RIGHT" },
	trinketTips = { "AUTO", "GAME", "MOUSE", "OFF" },
}

-- Every feature starts off, but for the minimap button: a new install's setup wizard
-- (Settings/Wizard.lua) switches on the ones wanted. An install from before keeps what it has saved.
ns.DEFAULTS = {
	font = "default",
	hold = 3,
	fade = 0.8,
	fontSize = 20,
	outline = "OUTLINE",
	icons = true,
	grow = "UP",
	x = 0,
	y = -120,
	-- PvP: the kill feed, off until switched on, in a frame of its own above the middle.
	killFeed = false,
	killX = 0,
	killY = 250,
	-- Flight Path: labels on the flight master's map, departures in party chat.
	flightLabels = false,
	flightLabelSize = 10,
	announceFlights = false,
	-- Misc
	muteErrors = false,
	-- The Sit button at campfires, under the middle of the screen.
	sitButton = false,
	sitX = 0,
	sitY = -190,
	-- Chat lines counting down to the daily reset.
	dailyReset = false,
	-- Guild: a search box and filters on the guild window's roster; a changelog of who joined and left,
	-- shown at login when someone did while you were away (once it is on).
	guildSearch = false,
	guildLog = false,
	guildLogLogin = true,
	-- General: the minimap button, and where on the map's edge it is (0 right, 90 up).
	minimapButton = true,
	minimapAngle = 215,
	-- Tooltips: IDs (every kind, once they are on).
	tipIDs = false,
	tipItem = true,
	tipSpell = true,
	tipAura = true,
	tipNPC = true,
	tipQuest = true,
	tipCurrency = true,
	tipAchievement = true,
	tipMount = true,
	tipObject = true,
	tipOther = true,
	-- Quests
	questAccept = false,
	questComplete = false,
	questShare = false,
	-- Dungeons
	announceReset = false,
	-- DungeonJournal's Dungeon Tracker in TimmyUI's style; its background's opacity, in percent.
	djTracker = false,
	djTrackerBg = 0,
	-- Loot: the bosses with loot left for you, named high above the middle of the screen (Loot/BossLoot.lua).
	bossLoot = false,
	bossLootSound = "game:567416", -- a sound of Alerts > Messages' list (Sounds.lua), or none
	bossLootX = 0,
	bossLootY = 300,
	-- The roll panel, in a frame of its own right of the middle.
	lootRolls = false,
	lootPrice = false,
	rememberBinds = false,
	lootDetails = false,
	lootGrow = "DOWN",
	lootTextSize = 14,
	lootWidth = 340, -- pixels: an item, its winner and its counts side by side
	lootHistoryButton = true, -- the dice button above the panel's rows: this instance's rolls
	-- Loot council (LootCouncil/): your side as a raider (on: it shows only under a master looter who runs
	-- one), running it as master looter, the raid warning for an item you award, and (on: only in a raid
	-- that runs one) the raid leader's and assistants' warning while master loot is off.
	lootCouncil = true,
	lootCouncilRun = false,
	lootCouncilAnnounce = true,
	lootCouncilMasterWarn = true,
	-- A chat line when someone in your guild or group has a newer release (Core/Version.lua).
	versionWarning = true,
	-- Waypoints (/way): the arrow low under the middle of the screen (where TomTom's was).
	waypoints = false,
	wayShiftClick = true,
	wayCorpse = true,
	wayX = 25,
	wayY = -392,
	-- Mail
	mailSkipPlayers = false,
	lootHide = 20,
	lootX = 360,
	lootY = 120,
	-- Buffs: the counter of buffs you have of those you could, in dungeons and raids, left of
	-- the middle (the loot panel's mirror).
	buffs = false,
	buffsEverywhere = false,
	buffsBanks = false, -- the checklist's item counts: your banks' (off: your bags')
	buffsX = -360,
	buffsY = 120,
	-- The XP bar, low under the middle of the screen.
	xpBar = false,
	xpBarX = 0,
	xpBarY = -470,
	xpBarWidth = 400, -- pixels; the texts keep to its corners, ends and middle
	-- Trinkets (Forever Trinket Menu's core): the bar, below the middle of the screen.
	trinkets = false,
	trinketX = 0,
	trinketY = -300,
	trinketScale = 100, -- percent
	trinketLayout = "HORIZONTAL",
	trinketGap = 4, -- screen pixels between the two buttons
	trinketShow = "ALWAYS", -- or only in combat (COMBAT), or only out of it (NOCOMBAT)
	trinketAlpha = 100, -- opacity out of combat, percent
	trinketCombatAlpha = 100, -- and in combat
	trinketBackground = false,
	trinketLocked = false, -- Shift+drag doesn't move it
	trinketNumbers = true, -- cooldown numbers on the buttons
	trinketKeys = true, -- the key that uses each trinket
	-- Its list of trinkets
	trinketOpen = "HOVER", -- opens on hover, on hover with Shift held (SHIFT), or on right-click (CLICK)
	trinketColumns = 4,
	trinketSide = "AUTO", -- away from the screen's edge, or UP, DOWN, LEFT, RIGHT
	trinketListScale = 100, -- percent of the bar's size
	trinketHideWorn = false,
	trinketKeepOrder = false, -- trinkets keep their places
	trinketClassic = false, -- left-click: top slot, right-click: bottom slot
	trinketShiftHides = false, -- Shift+click hides a trinket (else links it)
	-- Item tooltips next to the button (AUTO), where the game shows them, at the mouse, or none:
	-- none unless asked, as they cover the trinket list.
	trinketTips = "OFF",
	-- Ready alerts
	trinketPulse = true,
	trinketFlash = true,
	trinketChat = false,
	trinketSound = "none", -- a sound of Alerts > Messages' list (Sounds.lua), or none
	trinketSoon = 0, -- seconds before ready for a fainter warning; 0: none
	-- The rotation (each character's lists are its own: TimmyUIDB.trinketRotation)
	trinketWaitEffect = true,
	trinketDelay = 0, -- seconds a used trinket stays on at least
	trinketStopOnSwap = false,
	trinketHoldHand = false, -- hold only what you put on yourself
}

-- On/off settings.
local BOOLEANS = {
	icons = true,
	killFeed = true,
	flightLabels = true,
	muteErrors = true,
	sitButton = true,
	dailyReset = true,
	guildSearch = true,
	guildLog = true,
	guildLogLogin = true,
	minimapButton = true,
	tipIDs = true,
	tipItem = true,
	tipSpell = true,
	tipAura = true,
	tipNPC = true,
	tipQuest = true,
	tipCurrency = true,
	tipAchievement = true,
	tipMount = true,
	tipObject = true,
	tipOther = true,
	questAccept = true,
	questComplete = true,
	questShare = true,
	announceReset = true,
	djTracker = true,
	waypoints = true,
	wayShiftClick = true,
	wayCorpse = true,
	bossLoot = true,
	lootRolls = true,
	lootPrice = true,
	lootDetails = true,
	lootHistoryButton = true,
	lootCouncil = true,
	lootCouncilRun = true,
	lootCouncilAnnounce = true,
	lootCouncilMasterWarn = true,
	versionWarning = true,
	announceFlights = true,
	rememberBinds = true,
	mailSkipPlayers = true,
	buffs = true,
	buffsEverywhere = true,
	buffsBanks = true,
	xpBar = true,
	trinkets = true,
	trinketBackground = true,
	trinketLocked = true,
	trinketNumbers = true,
	trinketKeys = true,
	trinketHideWorn = true,
	trinketKeepOrder = true,
	trinketClassic = true,
	trinketShiftHides = true,
	trinketPulse = true,
	trinketFlash = true,
	trinketChat = true,
	trinketWaitEffect = true,
	trinketStopOnSwap = true,
	trinketHoldHand = true,
}

-- Positions: offsets from the screen centre, in whole pixels.
local COORDS = {
	x = true,
	y = true,
	killX = true,
	killY = true,
	bossLootX = true,
	bossLootY = true,
	lootX = true,
	lootY = true,
	sitX = true,
	sitY = true,
	wayX = true,
	wayY = true,
	buffsX = true,
	buffsY = true,
	xpBarX = true,
	xpBarY = true,
	trinketX = true,
	trinketY = true,
}

local MAX_TEXT_BYTES = 400 -- the editor takes 120 letters; letters can be several bytes
local MAX_SPELLS = 20
local MAX_LABEL_LETTERS = 6 -- your own flight path labels

-- `text` cut to at most `max` bytes without splitting a UTF-8 character.
local function Truncate(text, max)
	if #text <= max then
		return text
	end
	local cut = max
	-- Step back over continuation bytes (10xxxxxx) to the start of the last character.
	while cut > 0 and text:byte(cut + 1) and text:byte(cut + 1) >= 0x80 and text:byte(cut + 1) < 0xC0 do
		cut = cut - 1
	end
	return text:sub(1, cut)
end
ns.Truncate = Truncate

local function InList(list, value)
	for _, v in ipairs(list) do
		if v == value then
			return true
		end
	end
	return false
end

local function Finite(v)
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

-- The value to store for `key`, or nil when `value` can't be used.
local function Normalize(key, value)
	local range = ns.RANGES[key]
	if range then
		if not Finite(value) then
			return nil
		end
		local lo, hi, step = range[1], range[2], range[3]
		value = lo + math.floor((value - lo) / step + 0.5) * step
		value = math.min(hi, math.max(lo, value))
		return tonumber(string.format("%.2f", value))
	elseif ns.CHOICES[key] then
		return InList(ns.CHOICES[key], value) and value or nil
	elseif BOOLEANS[key] then
		if type(value) == "boolean" then
			return value
		end
		return nil
	elseif COORDS[key] then
		return Finite(value) and math.floor(value + 0.5) or nil
	elseif key == "font" then
		return ns.Fonts.IsValidKey(value) and value or nil
	elseif key == "trinketSound" or key == "bossLootSound" then
		-- A sound of Sounds.lua's ("eui:<key>", "lsm:<name>"), or none.
		if value == "none" or (type(value) == "string" and #value <= 120 and value:find("^%a+:.")) then
			return value
		end
	end
	return nil
end

-- A colour as RRGGBB, or nil.
local function NormalizeColor(color)
	if type(color) == "string" and color:match("^%x%x%x%x%x%x$") then
		return color:lower()
	end
	return nil
end
ns.NormalizeColor = NormalizeColor

-- Spell (or item) IDs from a list or from text such as "10060, 1459 1460". Returns the IDs
-- (no duplicates, at most MAX_SPELLS) in the order given.
function ns.ParseSpellIDs(input)
	local ids, seen = {}, {}
	local function add(v)
		v = tonumber(v)
		if v and v >= 1 and v < 2 ^ 31 and v == math.floor(v) and not seen[v] and #ids < MAX_SPELLS then
			seen[v] = true
			ids[#ids + 1] = v
		end
	end
	if type(input) == "table" then
		for _, v in ipairs(input) do
			add(v)
		end
	elseif type(input) == "string" then
		for word in input:gmatch("%d+") do
			add(word)
		end
	end
	return ids
end

-- A clean copy of a saved message, or nil if it can't be used.
local function SanitizeRule(rule)
	if type(rule) ~= "table" or not EVENT_SET[rule.event] then
		return nil
	end
	local text = type(rule.text) == "string" and rule.text or ""
	text = Truncate((text:gsub("[\r\n]", " ")), MAX_TEXT_BYTES)
	local clean = {
		event = rule.event,
		text = text,
		enabled = rule.enabled ~= false,
		color = NormalizeColor(rule.color),
	}
	-- The sound it plays (Sounds.lua): "eui:<key>" or "lsm:<name>"; none when unset.
	if type(rule.sound) == "string" and #rule.sound <= 120 and rule.sound:find("^%a+:.") then
		clean.sound = rule.sound
	end
	if ns.ID_EVENTS[rule.event] then
		clean.spells = ns.ParseSpellIDs(rule.spells)
	end
	return clean
end

-- The messages a new install starts with: off, as every feature is (the setup wizard's Combat
-- messages switches them on).
local function DefaultRules()
	return {
		{ event = "combatStart", text = L.DEFAULT_COMBAT_START, enabled = false },
		{ event = "combatEnd", text = L.DEFAULT_COMBAT_END, enabled = false },
	}
end

--- A profile's settings, messages and buff lists, checked (in place): a missing or bad setting
--- takes its default; without messages, the two combat ones (off); without lists, none.
function ns.CleanProfile(profile)
	-- The space between the trinkets grew with the bar until it had a setting of its own: a profile from
	-- before keeps the one it showed.
	if profile.trinketGap == nil and type(profile.trinketScale) == "number" then
		profile.trinketGap = math.floor(ns.DEFAULTS.trinketGap * profile.trinketScale / 100 + 0.5)
	end
	for key, default in pairs(ns.DEFAULTS) do
		local value = Normalize(key, profile[key])
		if value == nil then
			value = default
		end
		profile[key] = value
	end
	if type(profile.rules) ~= "table" then
		profile.rules = DefaultRules()
	else
		local rules = {}
		for _, rule in ipairs(profile.rules) do
			rules[#rules + 1] = SanitizeRule(rule)
		end
		profile.rules = rules
	end
	if ns.BuffPresets then
		ns.BuffPresets.CleanProfile(profile)
	end
	return profile
end

-- Loads (or creates) the saved variables. Called at ADDON_LOADED.
function ns.InitDB()
	local db = TimmyUIDB
	if type(db) ~= "table" then
		db = {}
		TimmyUIDB = db
	end
	-- A new install: TimmyUI hasn't saved here before (the Professions part may have made the
	-- table first, but not the schema). It gets the setup wizard; an install from before
	-- doesn't, and keeps its settings as they are.
	local fresh = db.schema == nil
	if type(db.setupDone) ~= "boolean" then
		db.setupDone = not fresh
	end
	local labels = {}
	if type(db.flightLabelNames) == "table" then
		for name, label in pairs(db.flightLabelNames) do
			if type(name) == "string" then
				labels[name] = ns.CleanFlightLabel(label)
			end
		end
	end
	db.flightLabelNames = labels
	-- Items whose bind prompt you confirmed (Loot > Remember bind confirmations): [item ID] =
	-- its name (or true), or [item name] = true.
	local items = {}
	if type(db.bindItems) == "table" then
		for key, value in pairs(db.bindItems) do
			local isID = type(key) == "number" and key > 0 and key == math.floor(key)
			local isName = type(key) == "string" and key ~= ""
			if
				(isID and (value == true or (type(value) == "string" and value ~= ""))) or (isName and value == true)
			then
				items[key] = value
			end
		end
	end
	db.bindItems = items
	db.bindLog = nil -- a trace from an earlier test build
	-- The instance log, since removed: its saved runs and setting.
	db.instanceRuns, db.instanceRunNext, db.keepInstanceLog = nil, nil, nil
	-- Shops and flight maps opened straight away, since removed (EllesmereUI's QoL does it).
	db.autoVendor, db.autoTaxi = nil, nil
	-- Each character's waypoint (Waypoints): [GUID] = { map, x, y (0-100), title, from }, the ones
	-- that hold up.
	local ways = {}
	if type(db.savedWaypoints) == "table" then
		for owner, way in pairs(db.savedWaypoints) do
			if
				type(owner) == "string"
				and type(way) == "table"
				and type(way.map) == "number"
				and way.map > 0
				and type(way.x) == "number"
				and way.x >= 0
				and way.x <= 100
				and type(way.y) == "number"
				and way.y >= 0
				and way.y <= 100
				and (way.title == nil or type(way.title) == "string")
				and (way.from == nil or type(way.from) == "string")
			then
				ways[owner] = way
			end
		end
	end
	db.savedWaypoints = ways
	db.waypoint = nil -- a single slot in an earlier test build
	-- Each character's last reset of the loot history's Gold earned: [GUID] = the drops in the
	-- game's loot history then, { ["encounterID:lootListKey"] = item link }; those don't count.
	local resets = {}
	if type(db.lootGoldReset) == "table" then
		for owner, drops in pairs(db.lootGoldReset) do
			if type(owner) == "string" and type(drops) == "table" then
				local kept = {}
				for key, link in pairs(drops) do
					if type(key) == "string" and type(link) == "string" then
						kept[key] = link
					end
				end
				resets[owner] = kept
			end
		end
	end
	db.lootGoldReset = resets
	-- Each character's loot dice hidden until the next dungeon or raid: [GUID] = { map = the
	-- dungeon or raid it was hidden in (none outside one), left = when the character left it }.
	local hidden = {}
	if type(db.lootDiceHidden) == "table" then
		for owner, entry in pairs(db.lootDiceHidden) do
			if
				type(owner) == "string"
				and type(entry) == "table"
				and (entry.map == nil or type(entry.map) == "number")
				and (entry.left == nil or type(entry.left) == "number")
			then
				hidden[owner] = { map = entry.map, left = entry.left }
			end
		end
	end
	db.lootDiceHidden = hidden
	-- The XP bar's session (XP/XPBar.lua), kept over a /reload: { guid, start, gained, and the
	-- level, xp and max last seen, played, playedAt, playedLevel }; GetTime() times.
	local session = db.xpSession
	local valid = type(session) == "table"
		and type(session.guid) == "string"
		and type(session.start) == "number"
		and type(session.gained) == "number"
	if valid then
		for _, field in ipairs({ "level", "xp", "max", "played", "playedAt", "playedLevel" }) do
			if session[field] ~= nil and type(session[field]) ~= "number" then
				valid = false
			end
		end
	end
	db.xpSession = valid and session or nil
	-- The game's map pin as Waypoints last saw it, for each character: { map, x, y } or false.
	local pins = {}
	if type(db.seenPins) == "table" then
		for owner, pin in pairs(db.seenPins) do
			if type(owner) == "string" then
				if pin == false then
					pins[owner] = false
				elseif
					type(pin) == "table"
					and type(pin.map) == "number"
					and type(pin.x) == "number"
					and type(pin.y) == "number"
				then
					pins[owner] = pin
				end
			end
		end
	end
	db.seenPins = pins
	-- Buff lists, each profile's (until 0.1.1 the account's): the account's go to the profiles, and
	-- those from before potions get their built-in preset's (Buffs/Presets.lua), before Profiles.Init
	-- below reads them.
	if ns.BuffPresets then
		ns.BuffPresets.MoveToProfiles(db)
		ns.BuffPresets.AddPotions(db)
	end
	-- Each character's trinket rotation, the trinkets' own settings and saved queues
	-- (Trinkets/Rotation.lua cleans them).
	if ns.TrinketRotation then
		ns.TrinketRotation.Load(db)
	end
	-- Auction sales on the minimap, since removed: each character's sales of the last week.
	db.auctionSales = nil
	-- Each guild's members as last seen, and who joined and left (Guild/Log.lua cleans them).
	if ns.GuildLog then
		ns.GuildLog.Load(db)
	end
	-- The log of who won what from the loot council (LootCouncil/Log.lua), before the session, which adds to it.
	if ns.LootLog then
		ns.LootLog.Load(db)
	end
	-- The loot council you set, and the session you follow (LootCouncil/Session.lua cleans them).
	if ns.LootSession then
		ns.LootSession.Load(db)
	end
	-- What each character left on the bosses of the instance they were in last (Loot/BossLoot.lua cleans it).
	if ns.BossLoot then
		ns.BossLoot.Load(db)
	end
	-- Each character's best in slot list (Bis/List.lua cleans them).
	if ns.BisList then
		ns.BisList.Load(db)
	end
	-- The loot filter and Invite to Guild, since removed: the filter's list, and the game's auto loot
	-- key if the filter never could give it back (put back at login, ns.RestoreAutoLoot).
	local mine = db.lootFilterYours
	if type(mine) == "table" and type(mine.key) == "string" and mine.key ~= "" then
		ns.leftoverAutoLoot = { key = mine.key, auto = mine.auto == true }
	end
	db.lootFilterItems, db.lootFilterWords, db.lootFilterYours = nil, nil, nil
	-- Schema 3: the trinket bar's first build saved its item tooltips' default (next to the button)
	-- in every profile, and those tooltips covered the trinket list: they go off.
	if db.schema == 2 and type(db.profiles) == "table" then
		for _, profile in pairs(db.profiles) do
			if type(profile) == "table" and profile.trinketTips == "AUTO" then
				profile.trinketTips = "OFF"
			end
		end
	end
	-- Settings of removed features (loot shown at the cursor, the loot filter, Invite to Guild, auction
	-- sales on the minimap), in every profile and from before profiles.
	local holders = { db }
	if type(db.profiles) == "table" then
		for _, profile in pairs(db.profiles) do
			if type(profile) == "table" then
				holders[#holders + 1] = profile
			end
		end
	end
	for _, holder in ipairs(holders) do
		local removed = { "lootToast", "lootToastTime", "lootFilter", "lootFilterRolls", "guildInvite", "ahSales" }
		for _, key in ipairs(removed) do
			holder[key] = nil
		end
		-- Schema 4: the minimap button's first build saved its default, then off, in every profile.
		if db.schema == 3 then
			holder.minimapButton = nil
		end
	end
	-- The settings and messages: this character's profile, as ns.db (Core/Profiles.lua).
	ns.Profiles.Init(db)
	db.schema = SCHEMA
end

--- The removed loot filter switched the game's auto loot off while it was on, and gave it back as
--- you logged out. If it never could (the game shut down first), your auto loot key (and Auto Loot,
--- if it was on) come back now, at login, once.
function ns.RestoreAutoLoot()
	local mine = ns.leftoverAutoLoot
	ns.leftoverAutoLoot = nil
	if not (mine and GetModifiedClick and SetModifiedClick) then
		return
	end
	local ok, key = pcall(GetModifiedClick, "AUTOLOOTTOGGLE")
	if ok and key == "NONE" and mine.key ~= "NONE" then
		pcall(SetModifiedClick, "AUTOLOOTTOGGLE", mine.key)
	end
	if mine.auto and not GetCVarBool("autoLootDefault") and SetCVar then
		pcall(SetCVar, "autoLootDefault", "1")
	end
end

function ns.Get(key)
	return ns.db[key]
end

-- Stores a setting if it is valid. Returns whether it was.
function ns.Set(key, value)
	value = Normalize(key, value)
	if value == nil then
		return false
	end
	if ns.db[key] ~= value then
		ns.db[key] = value
		ns.Fire("SETTING_CHANGED", key, value)
	end
	return true
end

-- Back to the default look and position (messages are kept).
function ns.ResetSettings()
	for key, default in pairs(ns.DEFAULTS) do
		ns.Set(key, default)
	end
end

------------------------------------------------------------------------------
-- Your own flight path labels, by the flight point's English name

-- A label as typed: trimmed, without escape characters, at most MAX_LABEL_LETTERS letters;
-- nil when nothing is left.
function ns.CleanFlightLabel(text)
	if type(text) ~= "string" then
		return nil
	end
	text = text:gsub("[|%c]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	local letters = {}
	for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		if #letters == MAX_LABEL_LETTERS then
			break
		end
		letters[#letters + 1] = char
	end
	text = table.concat(letters):gsub("%s+$", "")
	return text ~= "" and text or nil
end

-- Gives flight point `name` your own label; empty text goes back to its default.
function ns.SetFlightLabel(name, text)
	local label = ns.CleanFlightLabel(text)
	if ns.db.flightLabelNames[name] ~= label then
		ns.db.flightLabelNames[name] = label
		ns.Fire("SETTING_CHANGED", "flightLabelNames")
	end
end

function ns.ResetFlightLabels()
	if next(ns.db.flightLabelNames) then
		wipe(ns.db.flightLabelNames)
		ns.Fire("SETTING_CHANGED", "flightLabelNames")
	end
end

------------------------------------------------------------------------------
-- Messages ("rules": an event, spell IDs for buff events, text and colour)

function ns.Rules()
	return ns.db.rules
end

-- Adds a message. Returns its index, or nil if it is not valid.
function ns.AddRule(rule)
	local clean = SanitizeRule(rule)
	if not clean then
		return nil
	end
	local rules = ns.db.rules
	rules[#rules + 1] = clean
	ns.Fire("RULES_CHANGED")
	return #rules
end

-- Changes some fields of message `index` (event, spells, text, enabled, color, sound; false
-- for color or sound: back to none).
function ns.UpdateRule(index, fields)
	local rules = ns.db.rules
	local rule = rules[index]
	if not rule then
		return false
	end
	local merged = {}
	for k, v in pairs(rule) do
		merged[k] = v
	end
	for k, v in pairs(fields) do
		merged[k] = v
	end
	if fields.color == false then
		merged.color = nil
	end
	if fields.sound == false then
		merged.sound = nil
	end
	local clean = SanitizeRule(merged)
	if not clean then
		return false
	end
	-- Keep the same table: other modules may still be holding it.
	for k in pairs(rule) do
		rule[k] = nil
	end
	for k, v in pairs(clean) do
		rule[k] = v
	end
	ns.Fire("RULES_CHANGED")
	return true
end

-- Moves message `index` one place up (-1) or down (+1). Returns whether it moved.
function ns.MoveRule(index, offset)
	local rules = ns.db.rules
	local target = index + offset
	if not rules[index] or not rules[target] then
		return false
	end
	rules[index], rules[target] = rules[target], rules[index]
	ns.Fire("RULES_CHANGED")
	return true
end

function ns.RemoveRule(index)
	local rules = ns.db.rules
	if not rules[index] then
		return false
	end
	table.remove(rules, index)
	ns.Fire("RULES_CHANGED")
	return true
end

-- Enabled messages for `event` (buff and cooldown messages only once they have an ID).
function ns.ActiveRules(event)
	local out = {}
	for _, rule in ipairs(ns.db.rules) do
		if rule.enabled and rule.event == event and (not ns.ID_EVENTS[event] or #rule.spells > 0) then
			out[#out + 1] = rule
		end
	end
	return out
end

function ns.SpellName(id)
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
	if type(name) == "string" and name ~= "" then
		return name
	end
	return nil
end

function ns.SpellIcon(id)
	return C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id) or nil
end

local requested = {} -- item ID -> true once its name was asked for

-- An item's name, or nil until the game has it: the name of an item you haven't seen this
-- session comes from the server (asked for here, once; ITEM_DATA_LOAD_RESULT says it came).
function ns.ItemName(id)
	if not (C_Item and C_Item.GetItemNameByID) then
		return nil
	end
	local ok, name = pcall(C_Item.GetItemNameByID, id)
	if ok and type(name) == "string" and name ~= "" then
		return name
	end
	if not requested[id] and C_Item.RequestLoadItemDataByID and ns.ItemExists(id) then
		requested[id] = true
		pcall(C_Item.RequestLoadItemDataByID, id)
	end
	return nil
end

function ns.ItemIcon(id)
	if not (C_Item and C_Item.GetItemIconByID) then
		return nil
	end
	local ok, icon = pcall(C_Item.GetItemIconByID, id)
	return ok and icon or nil
end

-- Whether the game knows item `id` (from its own data: no name needed).
function ns.ItemExists(id)
	if not (C_Item and C_Item.GetItemInfoInstant) then
		return false
	end
	local ok, itemID = pcall(C_Item.GetItemInfoInstant, id)
	return ok and itemID ~= nil
end

-- A message's IDs are spell IDs, or item IDs for "item ready": their names, icons, and whether
-- the game knows them.
function ns.IDName(rule, id)
	if ns.ITEM_EVENTS[rule.event] then
		return ns.ItemName(id)
	end
	return ns.SpellName(id)
end

function ns.IDIcon(rule, id)
	if ns.ITEM_EVENTS[rule.event] then
		return ns.ItemIcon(id)
	end
	return ns.SpellIcon(id)
end

function ns.IDKnown(rule, id)
	if ns.ITEM_EVENTS[rule.event] then
		return ns.ItemExists(id)
	end
	return ns.SpellName(id) ~= nil
end

-- Whether `id` is an item ID of one of the messages.
function ns.IsRuleItem(id)
	for _, rule in ipairs(ns.db.rules) do
		if ns.ITEM_EVENTS[rule.event] then
			for _, item in ipairs(rule.spells) do
				if item == id then
					return true
				end
			end
		end
	end
	return false
end

-- The name, or "Spell 123" / "Item 123" until there is one.
function ns.IDLabel(rule, id)
	local unknown = ns.ITEM_EVENTS[rule.event] and L.UNKNOWN_ITEM or L.UNKNOWN_SPELL
	return ns.IDName(rule, id) or unknown:format(id)
end

-- The text a message shows: its own, or "+Spell"/"-Spell" for an empty buff message.
function ns.RuleText(rule)
	if rule.text ~= "" then
		return rule.text
	end
	return ns.DefaultText(rule)
end

function ns.DefaultText(rule)
	if rule.event == "combatStart" then
		return L.DEFAULT_COMBAT_START
	elseif rule.event == "combatEnd" then
		return L.DEFAULT_COMBAT_END
	elseif rule.event == "range" then
		return L.DEFAULT_RANGE
	end
	local id = rule.spells and rule.spells[1]
	local name = id and ns.IDLabel(rule, id) or "?"
	local format = ({ buffGained = L.GAINED_FORMAT, buffExpired = L.EXPIRED_FORMAT })[rule.event] or L.READY_FORMAT
	return format:format(name)
end

function ns.RuleColorHex(rule)
	return rule.color or ns.DEFAULT_COLORS[rule.event]
end

function ns.HexToRGB(hex)
	local r, g, b = hex:match("^(%x%x)(%x%x)(%x%x)$")
	return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255
end

function ns.RGBToHex(r, g, b)
	local function byte(v)
		return math.min(255, math.max(0, math.floor(v * 255 + 0.5)))
	end
	return string.format("%02x%02x%02x", byte(r), byte(g), byte(b))
end

-- What the feed shows for a message: text, colour and icon.
function ns.MessageFor(rule)
	local r, g, b = ns.HexToRGB(ns.RuleColorHex(rule))
	local icon = rule.spells and rule.spells[1] and ns.IDIcon(rule, rule.spells[1]) or nil
	return { text = ns.RuleText(rule), r = r, g = g, b = b, icon = icon }
end

-- The dungeon or raid the character is in: its kind ("party" or "raid") and map ID (0 when the
-- game doesn't say); nil outside one.
function ns.GroupInstance()
	if not (IsInInstance and GetInstanceInfo) then
		return nil
	end
	local inside, kind = IsInInstance()
	if inside and (kind == "party" or kind == "raid") then
		local map = select(8, GetInstanceInfo())
		if issecretvalue and issecretvalue(map) or type(map) ~= "number" then
			map = 0
		end
		return kind, map
	end
	return nil
end

-- `name` in the colour of `class` (a class file name such as "MAGE"); unchanged without one.
function ns.ClassColored(name, class)
	if type(class) == "string" and C_ClassColor and C_ClassColor.GetClassColor then
		local ok, color = pcall(C_ClassColor.GetClassColor, class)
		if ok and color then
			return color:WrapTextInColorCode(name)
		end
	end
	return name
end

--- The local clock at `when` (time()), as the game's clock shows it (24-hour or with AM/PM).
function ns.Clock(when)
	local ok, military = pcall(GetCVarBool, "timeMgrUseMilitaryTime")
	if ok and military then
		return date("%H:%M", when)
	end
	return (date("%I:%M %p", when):gsub("^0", ""))
end

-- A message format of the game ("%s has been reset.") as an anchored Lua pattern that
-- captures each value (%s, %d, and numbered ones such as %1$s). Nil for no format.
function ns.FormatPattern(format)
	if type(format) ~= "string" or format == "" then
		return nil
	end
	local out, i = {}, 1
	while i <= #format do
		local spec = format:match("^%%%d+%$[sd]", i) or format:match("^%%[sd]", i)
		local c = format:sub(i, i)
		if spec then
			out[#out + 1] = spec:sub(-1) == "d" and "(%d+)" or "(.-)"
			i = i + #spec
		elseif format:sub(i, i + 1) == "%%" then
			out[#out + 1] = "%%"
			i = i + 2
		elseif c:find("^[%^%$%(%)%%%.%[%]%*%+%-%?]") then
			out[#out + 1] = "%" .. c
			i = i + 1
		else
			out[#out + 1] = c
			i = i + 1
		end
	end
	return "^" .. table.concat(out) .. "$"
end

------------------------------------------------------------------------------
-- Aura secrecy
--
-- In combat (and in encounters, keystones and PvP matches) the game hides aura data from
-- addons: lookups of a spell's aura return nothing even when it is on you. Spells the game
-- flags as never secret stay readable.

local function SafeValue(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok or (issecretvalue and issecretvalue(value)) then
		return nil
	end
	return value
end

-- True while aura data is generally hidden from addons.
function ns.AurasSecret()
	if not (C_Secrets and C_Secrets.ShouldAurasBeSecret) then
		return false
	end
	return SafeValue(C_Secrets.ShouldAurasBeSecret) ~= false
end

-- True if an aura of spell `id` would be hidden from addons right now.
function ns.SpellAuraSecret(id)
	if not (C_Secrets and C_Secrets.ShouldSpellAuraBeSecret) then
		return ns.AurasSecret()
	end
	return SafeValue(C_Secrets.ShouldSpellAuraBeSecret, id) ~= false
end

-- True if spell `id` is on you as an aura. Only meaningful when it isn't secret.
function ns.HasAura(id)
	local aura = SafeValue(C_UnitAuras.GetPlayerAuraBySpellID, id)
	return aura ~= nil
end

-- The aura of spell `id` on you (duration, expirationTime, ...), or nil when it isn't there
-- or can't be read right now.
function ns.AuraData(id)
	if ns.SpellAuraSecret(id) then
		return nil
	end
	local aura = SafeValue(C_UnitAuras.GetPlayerAuraBySpellID, id)
	if type(aura) ~= "table" then
		return nil
	end
	if issecretvalue and (issecretvalue(aura.duration) or issecretvalue(aura.expirationTime)) then
		return nil
	end
	return aura
end

------------------------------------------------------------------------------
-- Events

local hub = CreateFrame("Frame")
local handlers = {}

local function Dispatch(list, ...)
	for _, fn in ipairs(list) do
		securecallfunction(fn, ...)
	end
end

hub:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if list then
		Dispatch(list, ...)
	end
end)

-- Calls fn(...) on a game event. `unit` limits a unit event to that unit. Events this
-- client doesn't know are skipped.
function ns.RegisterEvent(event, fn, unit)
	local list = handlers[event]
	if not list then
		local ok
		if unit then
			ok = pcall(hub.RegisterUnitEvent, hub, event, unit)
		else
			ok = pcall(hub.RegisterEvent, hub, event)
		end
		if not ok then
			return false
		end
		list = {}
		handlers[event] = list
	end
	list[#list + 1] = fn
	return true
end

-- The addon's own notifications: SETTING_CHANGED(key, value), RULES_CHANGED.
local listeners = {}

function ns.On(name, fn)
	listeners[name] = listeners[name] or {}
	table.insert(listeners[name], fn)
end

function ns.Fire(name, ...)
	local list = listeners[name]
	if list then
		Dispatch(list, ...)
	end
end

function ns.Print(text)
	print("|cff4fb3ff" .. L.TITLE .. "|r: " .. text)
end
