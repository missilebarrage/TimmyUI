-- Buff presets: named lists of what you want on you for a kind of run ("Arcane Dungeon",
-- "Arcane Fire Raid"), each profile's own (Core/Profiles.lua): characters sharing a profile share
-- its lists, and switching profiles switches them. A preset holds:
--   party      the class buffs it expects or not, only where that differs from the class
--              defaults (Data.lua): the same preset suits whoever uses it
--   blessings  the paladin blessings it wants, the most wanted first (nil: the defaults)
--   entries    items (elixirs, flasks, food: their buff counts), weapon enhancements (oils,
--              stones: a temporary enchant on that weapon counts) and other buffs (by spell)
--   potions    items that only have to be in your bags (mana potions, Dark and Demonic Runes...):
--              { ids } each, any of them counts; never counted as buffs
-- The profile picks one for dungeons and one for raids ("This profile uses it in"), and has the list
-- the counter uses now: entering a dungeon or a raid makes that place's pick the one in use, and the
-- counter's right-click switches it without changing the picks. Saved in each profile: buffPresets (the
-- lists), buffPresetNext (the next list's ID), buffPicks = { dungeon = ID, raid = ID }, buffActive (the
-- list in use: an ID, or 0 for none; nil: never switched, the pick for here) and buffWhere (where it was
-- last switched: "outside", "dungeon" or "raid").
-- A preset travels as an export string: "!TUIB1!" and the game's own encoding (CBOR,
-- compressed, base64), read back through the same checks as saved data.
local _, ns = ...
local L = ns.L
local Data = ns.BuffData

local Presets = {}
ns.BuffPresets = Presets

local MAX_PRESETS = 50
local MAX_ENTRIES = 40
local MAX_POTIONS = 20
local MAX_NAME_LETTERS = 32
local MAX_BLESSINGS = 3
local MAX_STRING = 20000 -- letters in a pasted export string
local MAX_DATA = 65536 -- bytes it may unpack to
local MAX_ID = 2 ^ 31 - 1
local PREFIX = "!TUIB1!"
local VERSION = 1

local KINDS = { item = true, weapon = true, spell = true }
local SLOTS = { main = true, off = true }
local CONTEXTS = { dungeon = true, raid = true }
local PLACES = { outside = true, dungeon = true, raid = true }

local function Changed()
	ns.Fire("BUFF_PRESETS_CHANGED")
end
-- Another profile: its own lists, and in a dungeon or a raid its pick for there (Presets.Arrive).
ns.On("PROFILE_CHANGED", function()
	Presets.Arrive()
	Changed()
end)

local function ValidID(id)
	return type(id) == "number" and id >= 1 and id <= MAX_ID and id == math.floor(id)
end

------------------------------------------------------------------------------
-- Cleaning (saved data and imports alike)

-- `text` cut to at most `max` letters (UTF-8), without trailing spaces.
local function Letters(text, max)
	local letters = {}
	for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		if #letters == max then
			break
		end
		letters[#letters + 1] = char
	end
	return (table.concat(letters):gsub("%s+$", ""))
end

-- A name as typed: no escape sequences or control characters, trimmed, at most
-- MAX_NAME_LETTERS letters; nil when nothing is left.
local function CleanName(text)
	if type(text) ~= "string" then
		return nil
	end
	text = Letters(text:gsub("[|%c]", ""):gsub("^%s+", ""), MAX_NAME_LETTERS)
	return text ~= "" and text or nil
end
Presets.CleanName = CleanName

-- A clean entry, or nil.
local function SanitizeEntry(raw)
	if type(raw) ~= "table" or not KINDS[raw.kind] then
		return nil
	end
	local entry = { kind = raw.kind, ids = ns.ParseSpellIDs(type(raw.ids) == "table" and raw.ids or {}) }
	if raw.kind == "weapon" then
		entry.slot = SLOTS[raw.slot] and raw.slot or "main"
	end
	return entry
end

-- A clean potion (its items, the best first), or nil.
local function SanitizePotion(raw)
	if type(raw) ~= "table" then
		return nil
	end
	return { kind = "potion", ids = ns.ParseSpellIDs(type(raw.ids) == "table" and raw.ids or {}) }
end

--- A clean copy of a preset (without its ID), or nil when it can't be used.
function Presets.Sanitize(raw)
	if type(raw) ~= "table" then
		return nil
	end
	local clean = { name = CleanName(raw.name) or L.BUFFS_PRESET_NAME, party = {}, entries = {}, potions = {} }
	if type(raw.party) == "table" then
		for key, on in pairs(raw.party) do
			if Data.BY_KEY[key] and type(on) == "boolean" then
				clean.party[key] = on
			end
		end
	end
	if type(raw.blessings) == "table" then
		local list, seen = {}, {}
		for _, kind in ipairs(raw.blessings) do
			if Data.BLESSINGS[kind] and not seen[kind] and #list < MAX_BLESSINGS then
				seen[kind] = true
				list[#list + 1] = kind
			end
		end
		clean.blessings = list
	end
	if type(raw.entries) == "table" then
		for _, rawEntry in ipairs(raw.entries) do
			if #clean.entries == MAX_ENTRIES then
				break
			end
			clean.entries[#clean.entries + 1] = SanitizeEntry(rawEntry)
		end
	end
	if type(raw.potions) == "table" then
		for _, rawPotion in ipairs(raw.potions) do
			if #clean.potions == MAX_POTIONS then
				break
			end
			clean.potions[#clean.potions + 1] = SanitizePotion(rawPotion)
		end
	end
	return clean
end

-- `name`, or "name (2)", "name (3)"... whichever no other preset has (case aside).
local function UniqueName(list, name, except)
	local taken = {}
	for _, preset in ipairs(list) do
		if preset ~= except then
			taken[preset.name:lower()] = true
		end
	end
	if not taken[name:lower()] then
		return name
	end
	for n = 2, MAX_PRESETS + 1 do
		local suffix = " (" .. n .. ")"
		local candidate = Letters(name, MAX_NAME_LETTERS - #suffix) .. suffix
		if not taken[candidate:lower()] then
			return candidate
		end
	end
	return name
end

--- Cleans a profile's presets and picks (ns.CleanProfile, at ADDON_LOADED and for a new profile):
--- broken entries go, IDs are made unique, names too, and picks of presets that are gone are
--- dropped.
function Presets.CleanProfile(profile)
	local list, used, highest = {}, {}, 0
	local saved = type(profile.buffPresets) == "table" and profile.buffPresets or {}
	for _, raw in ipairs(saved) do
		if #list == MAX_PRESETS then
			break
		end
		local clean = Presets.Sanitize(raw)
		if clean then
			local id = type(raw) == "table" and raw.id
			if ValidID(id) and not used[id] then
				used[id] = true
				highest = math.max(highest, id)
				clean.id = id
			end
			list[#list + 1] = clean
		end
	end
	local nextID = ValidID(profile.buffPresetNext) and profile.buffPresetNext or 1
	nextID = math.max(nextID, highest + 1)
	for _, preset in ipairs(list) do
		if not preset.id then
			preset.id = nextID
			nextID = nextID + 1
		end
	end
	local named = {}
	for _, preset in ipairs(list) do
		preset.name = UniqueName(named, preset.name)
		named[#named + 1] = preset
	end
	profile.buffPresets = list
	profile.buffPresetNext = nextID
	local picks = {}
	if type(profile.buffPicks) == "table" then
		for context in pairs(CONTEXTS) do
			if used[profile.buffPicks[context]] then
				picks[context] = profile.buffPicks[context]
			end
		end
	end
	profile.buffPicks = picks
	if not (profile.buffActive == 0 or used[profile.buffActive]) then
		profile.buffActive = nil
	end
	if not PLACES[profile.buffWhere] then
		profile.buffWhere = nil
	end
	return profile
end

--- Buff lists, each profile's (until 0.1.1 the account's; at ADDON_LOADED, before Core/Profiles.lua
--- reads the profiles): the account's lists go to the profiles of the characters that picked one (with
--- their picks), or to every profile when none did; nothing is lost. Before profiles existed,
--- the lists stay where Profiles.Init makes the Default profile from them, with a character's picks.
--- Profiles may share the account's tables here: Presets.CleanProfile, run on each profile right
--- after, builds each one's own.
function Presets.MoveToProfiles(db)
	local lists, nextID, picksFor = db.buffPresets, db.buffPresetNext, db.buffPresetFor
	db.buffPresets, db.buffPresetNext, db.buffPresetFor = nil, nil, nil
	if type(lists) ~= "table" or #lists == 0 then
		return -- none to move
	end
	-- Each character's picks, in a fixed order (one profile can have several characters).
	local guids = {}
	for guid, pick in pairs(type(picksFor) == "table" and picksFor or {}) do
		if type(guid) == "string" and guid ~= "" and type(pick) == "table" then
			guids[#guids + 1] = guid
		end
	end
	table.sort(guids)
	if type(db.profiles) ~= "table" then
		-- From before profiles: everyone used the same settings; a character's picks come along.
		local first = guids[1]
		db.buffPresets, db.buffPresetNext = lists, nextID
		db.buffPicks = first and picksFor[first] or nil
		return
	end
	local keys = type(db.profileKeys) == "table" and db.profileKeys or {}
	local fallback = type(db.defaultProfile) == "string" and db.defaultProfile or "Default"
	local picker = {} -- [profile name] = the character whose picks it takes
	for _, guid in ipairs(guids) do
		local name = type(keys[guid]) == "string" and keys[guid] or fallback
		if type(db.profiles[name]) == "table" and not picker[name] then
			picker[name] = guid
		end
	end
	for name, profile in pairs(db.profiles) do
		if type(profile) == "table" and (picker[name] or next(picker) == nil) then
			local own = profile.buffPresets
			if type(own) == "table" and #own > 0 then
				-- It has lists already (an older TimmyUI ran in between): the account's join them, and
				-- Presets.CleanProfile gives any clashing ID or name a new one.
				for _, preset in ipairs(lists) do
					own[#own + 1] = preset
				end
			else
				profile.buffPresets, profile.buffPresetNext = lists, nextID
				profile.buffPicks = picker[name] and picksFor[picker[name]] or nil
			end
		end
	end
end

--- Until 0.1.5 lists had no potions (at ADDON_LOADED, after MoveToProfiles): one still named after a
--- built-in preset (Templates.lua; "Arcane Mage: Raid", or a copy of it, "Arcane Mage: Raid (2)")
--- gets that preset's. Presets.CleanProfile, run right after, gives every list potions of its own (maybe
--- none), so this happens once.
function Presets.AddPotions(db)
	local potions = {}
	for _, template in ipairs(Data.TEMPLATES) do
		potions[template.name] = template.preset.potions
	end
	local function Fill(lists)
		for _, list in ipairs(type(lists) == "table" and lists or {}) do
			if type(list) == "table" and list.potions == nil and type(list.name) == "string" then
				list.potions = potions[(list.name:gsub(" %(%d+%)$", ""))]
			end
		end
	end
	Fill(db.buffPresets)
	for _, profile in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		if type(profile) == "table" then
			Fill(profile.buffPresets)
		end
	end
end

------------------------------------------------------------------------------
-- Presets

--- Every preset, in the order they were made.
function Presets.All()
	return ns.db.buffPresets
end

local function Find(id)
	for index, preset in ipairs(ns.db.buffPresets) do
		if preset.id == id then
			return preset, index
		end
	end
	return nil
end

--- The preset with ID `id`, or nil.
function Presets.Get(id)
	return (Find(id))
end

--- Adds a preset (cleaned first; its name made unique). Returns its ID, or nil and why not
--- ("FULL": 50 presets already).
function Presets.Add(raw)
	local list = ns.db.buffPresets
	if #list >= MAX_PRESETS then
		return nil, "FULL"
	end
	local clean = Presets.Sanitize(raw)
	if not clean then
		return nil, "BROKEN"
	end
	clean.name = UniqueName(list, clean.name)
	clean.id = ns.db.buffPresetNext
	ns.db.buffPresetNext = clean.id + 1
	list[#list + 1] = clean
	Changed()
	return clean.id
end

--- A copy of preset `id` under a free name. Returns the copy's ID.
function Presets.Copy(id)
	local preset = Find(id)
	if not preset then
		return nil
	end
	return Presets.Add(preset)
end

--- Renames preset `id` (cleaned, made unique). Returns whether it took a name.
function Presets.Rename(id, text)
	local preset = Find(id)
	local name = CleanName(text)
	if not (preset and name) then
		return false
	end
	name = UniqueName(ns.db.buffPresets, name, preset)
	if preset.name ~= name then
		preset.name = name
		Changed()
	end
	return true
end

--- Removes preset `id`; the profile's picks of it go too.
function Presets.Remove(id)
	local preset, index = Find(id)
	if not preset then
		return false
	end
	table.remove(ns.db.buffPresets, index)
	local picks = ns.db.buffPicks
	for context in pairs(CONTEXTS) do
		if picks[context] == id then
			picks[context] = nil
		end
	end
	if ns.db.buffActive == id then
		ns.db.buffActive = nil -- the pick for here, from now on
	end
	Changed()
	return true
end

------------------------------------------------------------------------------
-- Class buffs and blessings in a preset

--- Whether `preset` (nil: none) expects class buff `key` of a player of class `class`.
function Presets.Party(preset, key, class)
	local on = preset and preset.party[key]
	if on ~= nil then
		return on
	end
	return Data.Default(key, class)
end

--- Makes preset `id` expect class buff `key` or not; kept only when it differs from what
--- class `class` expects by default.
function Presets.SetParty(id, key, on, class)
	local preset = Find(id)
	if not (preset and Data.BY_KEY[key]) then
		return false
	end
	local value = on and true or false
	if value == Data.Default(key, class) then
		value = nil
	end
	if preset.party[key] ~= value then
		preset.party[key] = value
		Changed()
	end
	return true
end

local function SameList(a, b)
	if #a ~= #b then
		return false
	end
	for i = 1, #a do
		if a[i] ~= b[i] then
			return false
		end
	end
	return true
end

--- The blessings `preset` (nil: none) wants for class `class`, the most wanted first.
function Presets.WantedBlessings(preset, class)
	return preset and preset.blessings or Data.DefaultBlessings(class)
end

--- Makes preset `id` want blessing `kind` or not (in Data.BLESSING_ORDER).
function Presets.SetBlessing(id, kind, on, class)
	local preset = Find(id)
	if not (preset and Data.BLESSINGS[kind]) then
		return false
	end
	local wanted = {}
	for _, each in ipairs(Presets.WantedBlessings(preset, class)) do
		wanted[each] = true
	end
	wanted[kind] = on and true or nil
	local list = {}
	for _, each in ipairs(Data.BLESSING_ORDER) do
		if wanted[each] then
			list[#list + 1] = each
		end
	end
	if SameList(list, Data.DefaultBlessings(class)) then
		list = nil
	end
	local before = preset.blessings
	if not (before == nil and list == nil) and not (before and list and SameList(before, list)) then
		preset.blessings = list
		Changed()
	end
	return true
end

--- Back to the class defaults for class buffs and blessings.
function Presets.ResetParty(id)
	local preset = Find(id)
	if not preset then
		return false
	end
	if next(preset.party) or preset.blessings then
		preset.party, preset.blessings = {}, nil
		Changed()
	end
	return true
end

------------------------------------------------------------------------------
-- Entries and potions: the functions below take `which` list they mean, "entries" (unless given)
-- or "potions".

-- Preset `preset`'s list `which`, how its entries are cleaned, and how many it holds.
local function Lists(preset, which)
	if which == "potions" then
		return preset.potions, SanitizePotion, MAX_POTIONS
	end
	return preset.entries, SanitizeEntry, MAX_ENTRIES
end

--- Adds an entry to preset `id`. Returns its index, or nil.
function Presets.AddEntry(id, raw, which)
	local preset = Find(id)
	if not preset then
		return nil
	end
	local list, Clean, most = Lists(preset, which)
	local entry = Clean(raw)
	if not entry or #list >= most then
		return nil
	end
	list[#list + 1] = entry
	Changed()
	return #list
end

--- Changes some fields of entry `index` of preset `id` (kind, ids, slot).
function Presets.UpdateEntry(id, index, fields, which)
	local preset = Find(id)
	if not preset then
		return false
	end
	local list, Clean = Lists(preset, which)
	local entry = list[index]
	if not entry then
		return false
	end
	local merged = { kind = entry.kind, ids = entry.ids, slot = entry.slot }
	for key, value in pairs(fields) do
		merged[key] = value
	end
	local clean = Clean(merged)
	if not clean then
		return false
	end
	-- The same table: the page's rows may still hold it.
	entry.kind, entry.ids, entry.slot = clean.kind, clean.ids, clean.slot
	Changed()
	return true
end

--- Moves entry `index` one place up (-1) or down (+1).
function Presets.MoveEntry(id, index, offset, which)
	local preset = Find(id)
	local entries = preset and Lists(preset, which)
	local target = index + offset
	if not (entries and entries[index] and entries[target]) then
		return false
	end
	entries[index], entries[target] = entries[target], entries[index]
	Changed()
	return true
end

function Presets.RemoveEntry(id, index, which)
	local preset = Find(id)
	local entries = preset and Lists(preset, which)
	if not (entries and entries[index]) then
		return false
	end
	table.remove(entries, index)
	Changed()
	return true
end

--- Whether item `itemID` is in any preset (its data arriving matters then).
function Presets.HasItem(itemID)
	for _, preset in ipairs(ns.db.buffPresets) do
		for _, entries in ipairs({ preset.entries, preset.potions }) do
			for _, entry in ipairs(entries) do
				if entry.kind ~= "spell" then
					for _, id in ipairs(entry.ids) do
						if id == itemID then
							return true
						end
					end
				end
			end
		end
	end
	return false
end

------------------------------------------------------------------------------
-- The profile's picks

--- Which pick applies now: "raid" in a raid instance, "dungeon" in a dungeon; elsewhere by
--- the group ("raid" in a raid group, else "dungeon").
function Presets.Context()
	local kind = ns.GroupInstance()
	if kind == "raid" then
		return "raid"
	elseif kind == "party" then
		return "dungeon"
	end
	return IsInRaid and IsInRaid() and "raid" or "dungeon"
end

--- The profile's preset ID for `context` ("dungeon" or "raid"), or nil.
function Presets.Assigned(context)
	local id = ns.db.buffPicks[context]
	return id and Find(id) and id or nil
end

--- Makes preset `id` (nil: none) the profile's pick for `context`. Picked while you are there, it is the
--- list in use too.
function Presets.Assign(context, id)
	if not CONTEXTS[context] or (id ~= nil and not Find(id)) then
		return false
	end
	local picks = ns.db.buffPicks
	if picks[context] ~= id then
		picks[context] = id
		if id and context == Presets.Place() and ns.db.buffActive ~= nil then
			ns.db.buffActive = id
		end
		Changed()
	end
	return true
end

--- Where you are, as a list's pick goes: "dungeon", "raid" or "outside".
function Presets.Place()
	local kind = ns.GroupInstance()
	return kind == "raid" and "raid" or kind == "party" and "dungeon" or "outside"
end

--- The list in use now, or nil (none: class buffs only). Never switched: the pick for here (outside,
--- the dungeons' one; the raids' in a raid group).
function Presets.Active()
	local id = ns.db.buffActive
	if id == nil then
		id = Presets.Assigned(Presets.Context())
	end
	return id and id ~= 0 and Find(id) or nil
end

--- Uses list `id` (nil: none) from now on, whatever the picks for dungeons and raids say, until you enter
--- a dungeon or a raid (the counter's right-click).
function Presets.Use(id)
	if id ~= nil and not Find(id) then
		return false
	end
	ns.db.buffActive, ns.db.buffWhere = id or 0, Presets.Place()
	Changed()
	return true
end

--- As you arrive somewhere (after a loading screen): entering a dungeon or a raid, that place's pick is the
--- list in use (none picked: the one in use stays).
function Presets.Arrive()
	local place = Presets.Place()
	if place == ns.db.buffWhere then
		return
	end
	ns.db.buffWhere = place
	local pick = place ~= "outside" and Presets.Assigned(place)
	if pick and pick ~= ns.db.buffActive then
		ns.db.buffActive = pick
		Changed()
	end
end

--- " (dungeons)", " (raids)", " (dungeons, raids)" or "": where the profile uses list `id`.
function Presets.Marks(id)
	local dungeon, raid = Presets.Assigned("dungeon") == id, Presets.Assigned("raid") == id
	if dungeon and raid then
		return L.BUFF_MARK_BOTH
	elseif dungeon then
		return L.BUFF_MARK_DUNGEONS
	elseif raid then
		return L.BUFF_MARK_RAIDS
	end
	return ""
end

------------------------------------------------------------------------------
-- Export strings

local function Encoding()
	local E = C_EncodingUtil
	if
		type(E) == "table"
		and E.SerializeCBOR
		and E.DeserializeCBOR
		and E.CompressString
		and E.DecompressString
		and E.EncodeBase64
		and E.DecodeBase64
	then
		return E
	end
	return nil
end

local function Deflate()
	return Enum and Enum.CompressionMethod and Enum.CompressionMethod.Deflate or 0
end

--- Whether this client can make and read export strings.
function Presets.CanShare()
	return Encoding() ~= nil
end

--- Preset `id` as an export string, or nil.
function Presets.Export(id)
	local preset, E = Find(id), Encoding()
	if not (preset and E) then
		return nil
	end
	local data = { v = VERSION, name = preset.name, party = preset.party, entries = preset.entries }
	data.blessings, data.potions = preset.blessings, preset.potions -- TimmyUI up to 0.1.5 skips the potions
	local ok, text = pcall(function()
		return PREFIX .. E.EncodeBase64(E.CompressString(E.SerializeCBOR(data), Deflate()))
	end)
	return ok and type(text) == "string" and text or nil
end

--- Reads an export string: a clean preset, or nil and why not ("EMPTY", "TOO_LONG",
--- "NOT_OURS", "BROKEN", "NEWER", "UNSUPPORTED").
function Presets.Decode(text)
	local E = Encoding()
	if not E then
		return nil, "UNSUPPORTED"
	end
	if type(text) ~= "string" then
		return nil, "EMPTY"
	end
	text = text:gsub("%s+", "")
	if text == "" then
		return nil, "EMPTY"
	elseif #text > MAX_STRING then
		return nil, "TOO_LONG"
	elseif text:sub(1, #PREFIX) ~= PREFIX then
		return nil, "NOT_OURS"
	end
	local ok, packed = pcall(E.DecodeBase64, text:sub(#PREFIX + 1))
	if not ok or type(packed) ~= "string" or packed == "" then
		return nil, "BROKEN"
	end
	local data
	ok, data = pcall(E.DecompressString, packed, Deflate())
	if not ok or type(data) ~= "string" or data == "" or #data > MAX_DATA then
		return nil, "BROKEN"
	end
	local value
	ok, value = pcall(E.DeserializeCBOR, data)
	if not ok or type(value) ~= "table" or type(value.v) ~= "number" then
		return nil, "BROKEN"
	end
	if value.v > VERSION then
		return nil, "NEWER"
	elseif value.v ~= VERSION then
		return nil, "BROKEN"
	end
	local clean = Presets.Sanitize(value)
	if not clean then
		return nil, "BROKEN"
	end
	return clean
end

--- The name a preset would get if added now.
function Presets.FreeName(name)
	return UniqueName(ns.db.buffPresets, name)
end

--- Adds the preset in export string `text`. Returns its ID, or nil and why not.
function Presets.Import(text)
	local clean, reason = Presets.Decode(text)
	if not clean then
		return nil, reason
	end
	return Presets.Add(clean)
end
