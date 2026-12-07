local _, timmyUI = ...
local ns = timmyUI.Craft

--- Profession cooldowns of every character on the account: Mooncloth, the alchemists' shared
--- transmute cooldown, the leatherworkers' Salt Shaker and Forever's Essence of Innovation.
--- The game only tells the logged-in character's cooldowns, so each character's are saved
--- (TimmyUIDB.craft.cooldowns, by character GUID) whenever it is online: at login, after one
--- of these crafts and when a profession window opens. A character has a cooldown once the
--- game says it knows the craft, has it on cooldown, saw it being made, or (the Salt Shaker)
--- the character carries the item; it then stays listed.
---
--- Each character's entry: { name, realm, class, ready = { [key] = time() the cooldown is
--- ready (0: ready when first seen) }, told = { [key] = the ready time last said in chat },
--- spells = { [spell] = true: the crafts it knows } }. The name has the surname where the game
--- gives one (WoW Forever, where first names repeat): "Tim Ashvale". One saved before (a first name
--- alone) takes the full name TimmyUI's profiles know.
---
--- Gold per day (Cooldowns.Gold): a craft's profit (Economics: what it makes sells for, minus what
--- its reagents cost) over the days between two of it. A character's transmute cooldown counts the
--- best transmute it knows.
---@class CraftCooldowns
local Cooldowns = ns.Cooldowns
local Events = ns.Events
local Database = ns.Database
local L = ns.L

local LONG = 60 -- seconds: a shorter cooldown (such as the global cooldown) isn't a craft's
local SETTLE = 2 -- seconds after a login or a craft before the cooldowns are read
local DRIFT = 5 -- seconds a running cooldown's end may move between two readings
-- A cooldown that started before the computer did reads 2^32 milliseconds too late.
local WRAP = 2 ^ 32 / 1000

-- A craft for gold per day, in Economics' recipe shape: its spell, the days between two (each
-- cooldown is an hour short of whole days, so those days), the item it makes and its reagents
-- ({ item, count }), as the client's own tables have them.
local function Craft(spell, days, product, reagents)
	local list = {}
	for index, reagent in ipairs(reagents) do
		list[index] = { item = reagent[1], count = reagent[2] }
	end
	return { spell = spell, days = days, product = product, qmin = 1, qmax = 1, reagents = list }
end

local EARTH, FIRE, WATER, AIR, LIFE, UNDEATH = 7076, 7078, 7080, 7082, 12803, 12808

--- The cooldowns: key, chat name, the spells that share it, the item whose use starts it, the
--- item whose icon shows it (the Cooldowns tab) and its crafts: Mooncloth, Philosopher's Stone,
--- Salt Shaker, Essence of Innovation.
--- Live client tables (build 71091): Mooncloth 95 h; Arcanite and Legionite 47 h, the elemental
--- transmutes 23 h and Refined Scale of Onyxia 2 h, all one shared cooldown; the Salt Shaker
--- 71 h; Essence of Innovation 23 h. Refined Scale of Onyxia isn't a craft for gold (its scale
--- drops from Onyxia).
Cooldowns.TRACKED = {
	{
		key = "mooncloth",
		name = L.CD_MOONCLOTH,
		spells = { 18560 },
		icon = 14342,
		crafts = { Craft(18560, 4, 14342, { { 14256, 2 } }) }, -- 2 Felcloth
	},
	{
		key = "transmute",
		name = L.CD_TRANSMUTE,
		spells = { 17187, 1317279, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566, 22430 },
		icon = 9149,
		crafts = {
			Craft(17187, 2, 12360, { { 12359, 1 }, { 12363, 1 } }), -- Arcanite: Thorium Bar, Arcane Crystal
			Craft(1317279, 2, 251290, { { 251291, 1 }, { 248819, 1 } }), -- Legionite: Heavy Thorium Bar, Fel Crystal
			Craft(17559, 1, FIRE, { { AIR, 1 } }),
			Craft(17560, 1, EARTH, { { FIRE, 1 } }),
			Craft(17561, 1, WATER, { { EARTH, 1 } }),
			Craft(17562, 1, AIR, { { WATER, 1 } }),
			Craft(17563, 1, WATER, { { UNDEATH, 1 } }),
			Craft(17564, 1, UNDEATH, { { WATER, 1 } }),
			Craft(17565, 1, EARTH, { { LIFE, 1 } }),
			Craft(17566, 1, LIFE, { { EARTH, 1 } }),
		},
	},
	{
		key = "saltShaker",
		name = L.CD_SALT_SHAKER,
		spells = { 19566 },
		item = 15846,
		icon = 15846,
		crafts = { Craft(19566, 3, 15409, { { 8150, 1 } }) }, -- Deeprock Salt
	},
	{
		key = "innovation",
		name = L.CD_INNOVATION,
		spells = { 1225470 },
		icon = 257348,
		-- The four elemental essences, Pristine Scale, Viridian Dye and an Azerothium Bar.
		crafts = {
			Craft(1225470, 1, 257348, {
				{ EARTH, 1 },
				{ FIRE, 1 },
				{ WATER, 1 },
				{ AIR, 1 },
				{ 249429, 1 },
				{ 249431, 1 },
				{ 249726, 1 },
			}),
		},
	},
}

local bySpell = {} ---@type table<integer, table>
local byKey = {} ---@type table<string, table>
for _, def in ipairs(Cooldowns.TRACKED) do
	byKey[def.key] = def
	for _, spell in ipairs(def.spells) do
		bySpell[spell] = def
	end
end

local seen = {} ---@type table<string, boolean> cooldowns this character was seen to have this session
local learned = {} ---@type table<integer, boolean> crafts it was seen to know this session
local waiting = false -- a reading asked for during a fight, done when it ends

-- The saved table: character GUID -> entry.
local function Saved()
	return Database.Section("cooldowns")
end

-- Calls the game API `t[name]` safely: false when the client lacks it or it fails.
local function Call(t, name, ...)
	local fn = type(t) == "table" and t[name]
	if type(fn) ~= "function" then
		return false
	end
	return pcall(fn, ...)
end

local function Valid(entry)
	if type(entry) ~= "table" or type(entry.ready) ~= "table" or type(entry.told) ~= "table" then
		return false
	end
	for _, list in ipairs({ entry.ready, entry.told }) do
		for key, value in pairs(list) do
			if not byKey[key] or type(value) ~= "number" then
				list[key] = nil
			end
		end
	end
	if type(entry.spells) ~= "table" then
		entry.spells = nil
	end
	for spell, known in pairs(entry.spells or {}) do
		if not bySpell[spell] or known ~= true then
			entry.spells[spell] = nil
		end
	end
	return true
end

-- This character's name, with its surname where the game gives one: as TimmyUI's profiles name it,
-- or (this part alone) from the game.
local function PlayerName()
	local Profiles = timmyUI.Profiles
	if Profiles and Profiles.PlayerName then
		local ok, name = pcall(Profiles.PlayerName)
		if ok and ns.Str(name) and name ~= "" then
			return name
		end
	end
	local name, surname = UnitName("player")
	name, surname = ns.Str(name), ns.Str(surname)
	if name and surname and surname ~= "" then
		return name .. " " .. surname
	end
	return name
end

-- The names TimmyUI's profiles know, by character GUID (with surnames).
local function KnownNames()
	local names = {}
	local Profiles = timmyUI.Profiles
	if Profiles and Profiles.Characters then
		local ok, list = pcall(Profiles.Characters)
		for _, info in ipairs(ok and type(list) == "table" and list or {}) do
			if type(info) == "table" and type(info.guid) == "string" and ns.Str(info.name) and info.name ~= "" then
				names[info.guid] = info.name
			end
		end
	end
	return names
end

-- The logged-in character's entry with its name, realm and class; nil until it has a cooldown
-- (`create` makes it).
local function Mine(create)
	local guid = ns.Str(UnitGUID("player"))
	if not guid then
		return nil
	end
	local characters = Saved()
	local entry = characters[guid]
	if not Valid(entry) then
		if not create then
			return nil
		end
		entry = { ready = {}, told = {} }
		characters[guid] = entry
	end
	entry.name = PlayerName() or entry.name
	entry.realm = ns.Str(GetRealmName and GetRealmName()) or entry.realm
	local _, class = UnitClass("player")
	entry.class = ns.Str(class) or entry.class
	return entry
end

-- A cooldown's end as a time() value from the game's start and duration (GetTime() clock): 0
-- when none is running, nil when the game hides it (during a fight).
local function Ends(start, duration)
	start, duration = ns.Num(start), ns.Num(duration)
	if not (start and duration) then
		return nil
	end
	if duration <= LONG then
		return 0
	end
	local now = GetTime()
	if start - now > WRAP / 2 then
		start = start - WRAP
	end
	local left = start + duration - now
	if left <= 0 then
		return 0
	end
	return math.floor(time() + left + 0.5)
end

local function SpellEnds(spell)
	local ok, info = Call(C_Spell, "GetSpellCooldown", spell)
	if not ok or type(info) ~= "table" then
		return nil
	end
	return Ends(info.startTime, info.duration)
end

local function ItemEnds(item)
	local ok, start, duration = Call(C_Item, "GetItemCooldown", item)
	if not ok then
		return nil
	end
	return Ends(start, duration)
end

-- When cooldown `def` is ready for the logged-in character (see Ends), or nil when unreadable.
local function Read(def)
	local ends = 0
	for _, spell in ipairs(def.spells) do
		local spellEnds = SpellEnds(spell)
		if not spellEnds then
			return nil
		end
		ends = math.max(ends, spellEnds)
	end
	if def.item then
		local itemEnds = ItemEnds(def.item)
		if not itemEnds then
			return nil
		end
		ends = math.max(ends, itemEnds)
	end
	return ends
end

-- Whether the logged-in character knows craft `spell`.
local function Knows(spell)
	if learned[spell] then
		return true
	end
	local ok, known = Call(C_SpellBook, "IsSpellKnown", spell)
	return ok and known == true
end

-- Whether the game says the logged-in character has cooldown `def`.
local function Has(def)
	for _, spell in ipairs(def.spells) do
		local ok, known = Call(C_SpellBook, "IsSpellKnown", spell)
		if ok and known == true then
			return true
		end
	end
	if def.item then
		local ok, count = Call(C_Item, "GetItemCount", def.item, true)
		if ok and (ns.Num(count) or 0) > 0 then
			return true
		end
	end
	return false
end

--- Saves the logged-in character's cooldowns. During a fight (the game hides cooldowns) it waits
--- for the end of it. Fires CF_COOLDOWNS_CHANGED when something changed.
function Cooldowns.Record()
	if InCombatLockdown() then
		waiting = true
		return
	end
	local entry = Mine(false)
	local changed = false
	for _, def in ipairs(Cooldowns.TRACKED) do
		local ends = Read(def)
		local ready = entry and entry.ready[def.key]
		local new
		if ends and ends > 0 then
			-- Running: a new one, or the end moved.
			if not ready or math.abs(ready - ends) > DRIFT then
				new = ends
			end
		elseif ends and not ready and (seen[def.key] or Has(def)) then
			new = 0 -- has it, ready
		end
		-- No cooldown while one was saved as running: these crafts can't end early, so the
		-- game hasn't sent it yet (just logged in); the saved end stands.
		if new then
			entry = entry or Mine(true)
			if entry then
				entry.ready[def.key], changed = new, true
			end
		end
	end
	-- The crafts of its cooldowns it knows (its transmute cooldown counts its best transmute).
	for spell, def in pairs(entry and bySpell or {}) do
		if entry.ready[def.key] and not (entry.spells and entry.spells[spell]) and Knows(spell) then
			entry.spells = entry.spells or {}
			entry.spells[spell], changed = true, true
		end
	end
	if changed then
		Events.Fire("CF_COOLDOWNS_CHANGED")
	end
end

---@class CraftCooldownGold
---@field perDay number? copper a day; nil when unknown
---@field craft table? the craft counted (or, prices missing, the first that could be)
---@field evaluation CraftEvaluation? that craft's cost, value and profit
---@field unseen boolean? the character's crafts of this cooldown aren't known yet

--- Gold per day of character `entry`'s cooldown `def`: its craft's profit over the days between
--- two; a transmute cooldown, the best transmute the character knows.
---@return CraftCooldownGold
function Cooldowns.Gold(entry, def)
	local crafts = def.crafts or {}
	local best, first
	for _, craft in ipairs(crafts) do
		if #crafts == 1 or (entry.spells and entry.spells[craft.spell]) then
			local evaluation = ns.Economics.Evaluate(craft)
			first = first or { craft = craft, evaluation = evaluation }
			local perDay = evaluation.profit and evaluation.profit / craft.days
			if perDay and (not best or perDay > best.perDay) then
				best = { perDay = perDay, craft = craft, evaluation = evaluation }
			end
		end
	end
	return best or first or { unseen = true } -- a transmute cooldown, its transmutes not seen yet
end

--- Cooldowns that are ready and not said yet, each marked as said: { { entry, defs = { def... } } },
--- by character name.
---@param now number time()
function Cooldowns.TakeReady(now)
	local out = {}
	for _, entry in ipairs(Cooldowns.Characters()) do
		local defs = {}
		for _, def in ipairs(Cooldowns.TRACKED) do
			local ready = entry.ready[def.key]
			if ready and ready <= now and entry.told[def.key] ~= ready then
				entry.told[def.key] = ready
				defs[#defs + 1] = def
			end
		end
		if #defs > 0 then
			out[#out + 1] = { entry = entry, defs = defs }
		end
	end
	return out
end

--- When the next cooldown is ready (a time() value), or nil when none is running.
---@param now number time()
function Cooldowns.NextReady(now)
	local soonest
	for _, entry in ipairs(Cooldowns.Characters()) do
		for _, ready in pairs(entry.ready) do
			if ready > now and (not soonest or ready < soonest) then
				soonest = ready
			end
		end
	end
	return soonest
end

--- Every character with a cooldown, by name: { { entry, cooldowns = { { def, left } } } }, left
--- in seconds (0: ready).
---@param now number time()
function Cooldowns.List(now)
	local out = {}
	for _, entry in ipairs(Cooldowns.Characters()) do
		local cooldowns = {}
		for _, def in ipairs(Cooldowns.TRACKED) do
			local ready = entry.ready[def.key]
			if ready then
				cooldowns[#cooldowns + 1] = { def = def, left = math.max(0, ready - now) }
			end
		end
		if #cooldowns > 0 then
			out[#out + 1] = { entry = entry, cooldowns = cooldowns }
		end
	end
	return out
end

--- The saved characters, by name (broken entries are dropped). A name the profiles know better (with
--- its surname) replaces the saved one.
function Cooldowns.Characters()
	local list = {}
	local saved = Saved()
	local known = KnownNames()
	for guid, entry in pairs(saved) do
		if type(guid) == "string" and Valid(entry) and type(entry.name) == "string" then
			entry.name = known[guid] or entry.name
			list[#list + 1] = entry
		else
			saved[guid] = nil
		end
	end
	table.sort(list, function(a, b)
		if a.name ~= b.name then
			return a.name < b.name
		end
		return (a.realm or "") < (b.realm or "")
	end)
	return list
end

--- Forgets the character named `name` (any realm, any case): its first name and surname ("Tim
--- Ashvale"), or a first name alone, which forgets everyone who has it. Returns how many.
---@param name string
---@return integer
function Cooldowns.Forget(name)
	local wanted, count = name:lower(), 0
	local characters = Saved()
	Cooldowns.Characters() -- names known better first
	local function Named(entry, full)
		local saved = type(entry) == "table" and type(entry.name) == "string" and entry.name:lower()
		if not saved then
			return false
		end
		return full and saved == wanted or (not full and saved:match("^%S+") == wanted)
	end
	local full = false
	for _, entry in pairs(characters) do
		full = full or Named(entry, true)
	end
	for guid, entry in pairs(characters) do
		if Named(entry, full) then
			characters[guid] = nil
			count = count + 1
		end
	end
	if count > 0 then
		Events.Fire("CF_COOLDOWNS_CHANGED")
	end
	return count
end

local function RecordSoon()
	Events.Debounce("cooldowns", SETTLE, Cooldowns.Record)
end

-- You made one of the crafts: you have it, and its cooldown is read once the game set it.
local function OnCast(_, _, spell)
	spell = ns.Num(spell)
	local def = spell and bySpell[spell]
	if def then
		seen[def.key], learned[spell] = true, true
		RecordSoon()
	end
end

-- A profession window: the crafts it lists as learned.
local function OnTradeSkill()
	for spell, def in pairs(bySpell) do
		local ok, info = Call(C_TradeSkillUI, "GetRecipeInfo", spell)
		if ok and type(info) == "table" and info.learned == true then
			seen[def.key], learned[spell] = true, true
		end
	end
	RecordSoon()
end

function Cooldowns.Init()
	Events.On("PLAYER_ENTERING_WORLD", RecordSoon)
	-- Your own casts only (the event comes for every unit, a busy raid's too). A client that
	-- doesn't know the event leaves just this out.
	local casts = CreateFrame("Frame")
	if pcall(casts.RegisterUnitEvent, casts, "UNIT_SPELLCAST_SUCCEEDED", "player") then
		casts:SetScript("OnEvent", function(_, _, ...)
			OnCast(...)
		end)
	end
	Events.On("TRADE_SKILL_SHOW", OnTradeSkill)
	Events.On("TRADE_SKILL_LIST_UPDATE", OnTradeSkill)
	Events.On("PLAYER_REGEN_ENABLED", function()
		if waiting then
			waiting = false
			RecordSoon()
		end
	end)
	RecordSoon()
end
