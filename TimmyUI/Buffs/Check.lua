-- Buffs: which of the buffs you could have are on you. Counted, in this order:
--   self buffs    the preset's buffs by spell (Mage Armor, a shaman's weapon spells...)
--   party buffs   class buffs, a preset's (or your class's default) ones that are on you, or that
--                 someone in the group can give you (their class, online, high enough level, and for
--                 a party-only buff in your party; you yourself once you know the spell), then
--                 blessings, one per paladin who can give one of the kinds you want
--   items         the preset's items and weapon enhancements, with how many you have in your bags,
--                 bank and Warbank (the account bank)
-- After them, not counted: the preset's potions, with whether they're in your bags and how many you have.
-- Left out: a scroll a stronger class buff makes needless (Data.STAND_INS: that buff is on you, or
-- counts here), and a weapon entry with nothing in hand it goes on (a staff's imbue scroll with a
-- sword, an off-hand oil without an off-hand weapon).
-- Read only while the game lets addons see auras (not in combat or a boss encounter).
local _, ns = ...
local L = ns.L
local Data = ns.BuffData
local Presets = ns.BuffPresets

local Check = {}
ns.BuffCheck = Check

local MAX_AURAS = 40
local MAX_GIVERS = 3 -- names in a hint before "+N"
local EXPIRING = 300 -- seconds left that count as running out (amber, and a click renews it)
local WEAPON_CLASS = 2 -- the item class of weapons
local SLOTS = { main = 16, off = 17 } -- inventory slots

local function Plain(value, kind)
	if issecretvalue and issecretvalue(value) or type(value) ~= kind then
		return nil
	end
	return value
end

------------------------------------------------------------------------------
-- Auras and the group

-- The buffs on you: { byID = { [spellID] = aura }, byName = { [name] = aura }, hidden = how many
-- the game keeps from addons }, each aura { id, name, icon, expires (GetTime, 0 = no end) } (the
-- longest-lasting of a name). Nil while the game hides them all. Some buffs it always hides (none of
-- those counted here): they are left out.
local function ReadAuras()
	if ns.AurasSecret() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
		return nil
	end
	local byID, byName, hidden = {}, {}, 0
	for index = 1, MAX_AURAS do
		local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
		if not ok then
			return nil
		end
		if type(data) == "nil" then
			break
		end
		data = Plain(data, "table") and (not canaccesstable or canaccesstable(data)) and data or nil
		local id = data and Plain(data.spellId, "number")
		local name = data and Plain(data.name, "string")
		if id and name then
			local aura = {
				id = id,
				name = name,
				icon = Plain(data.icon, "number") or Plain(data.icon, "string"),
				expires = Plain(data.expirationTime, "number") or 0,
			}
			byID[id] = byID[id] or aura
			local other = byName[name]
			if not other or (other.expires ~= 0 and (aura.expires == 0 or aura.expires > other.expires)) then
				byName[name] = aura
			end
		else
			hidden = hidden + 1
		end
	end
	return { byID = byID, byName = byName, hidden = hidden }
end

-- The aura of any of spells `ids` on you, or of any of the names in `names` (a set; may be nil).
local function Find(auras, ids, names)
	for _, id in ipairs(ids) do
		if auras.byID[id] then
			return auras.byID[id]
		end
	end
	for name in pairs(names or {}) do
		if auras.byName[name] then
			return auras.byName[name]
		end
	end
	return nil
end

local function MyClass()
	return Plain(select(2, UnitClass("player")), "string")
end

-- Whether you know any of spells `ids`.
local function Knows(ids)
	local known = C_SpellBook and C_SpellBook.IsSpellKnown or IsSpellKnown
	if type(known) ~= "function" then
		return false
	end
	for _, id in ipairs(ids) do
		local ok, yes = pcall(known, id)
		if ok and yes == true then
			return true
		end
	end
	return false
end

-- The first of spells `ids` you know, or nil.
local function FirstKnown(ids)
	for _, id in ipairs(ids) do
		if Knows({ id }) then
			return id
		end
	end
	return nil
end

--- The group (you included): { { unit, name, class, level, online, subgroup, me } } and your
--- subgroup (1 outside a raid).
function Check.Roster()
	local members, mine = {}, 1
	local function Member(unit, name, class, level, online, subgroup)
		members[#members + 1] = {
			unit = unit,
			name = Plain(name, "string"),
			class = Plain(class, "string"),
			level = Plain(level, "number") or 0,
			online = online ~= false,
			subgroup = Plain(subgroup, "number") or 1,
			me = UnitIsUnit and UnitIsUnit(unit, "player") == true or unit == "player",
		}
		return members[#members]
	end
	if IsInRaid and IsInRaid() then
		for index = 1, Plain(GetNumGroupMembers(), "number") or 0 do
			local name, _, subgroup, level, _, class, _, online = GetRaidRosterInfo(index)
			local member = Member("raid" .. index, name, class, level, online, subgroup)
			if member.me then
				mine = member.subgroup
				member.online = true
			end
		end
	else
		local _, class = UnitClass("player")
		Member("player", UnitName("player"), class, UnitLevel("player"), true, 1)
		for index = 1, Plain(GetNumSubgroupMembers and GetNumSubgroupMembers(), "number") or 0 do
			local unit = "party" .. index
			local _, partyClass = UnitClass(unit)
			Member(unit, UnitName(unit), partyClass, UnitLevel(unit), UnitIsConnected(unit) ~= false, 1)
		end
	end
	return members, mine
end

-- Whether `member` can give a spell of `ids` learnt at `level`: you once you know it; others
-- once high enough (an unknown level counts).
local function Able(member, ids, level)
	if not member.online then
		return false
	end
	if member.me then
		return Knows(ids)
	end
	return member.level <= 0 or member.level >= level
end

-- Group members who could give `buff` (Data.PARTY entry) to you.
local function Givers(roster, mine, buff)
	local out = {}
	for _, member in ipairs(roster) do
		if
			member.class == buff.class
			and (not buff.party or member.subgroup == mine)
			and Able(member, buff.ids, buff.level)
		then
			out[#out + 1] = member
		end
	end
	return out
end

-- "Velyndra, You" for a hint: class-coloured names, at most MAX_GIVERS, then "+N".
local function GiverText(givers)
	local parts = {}
	for index, member in ipairs(givers) do
		if index > MAX_GIVERS then
			parts[#parts + 1] = L.BUFFS_MORE:format(#givers - MAX_GIVERS)
			break
		end
		local name = member.me and L.BUFFS_YOU or (member.name or "?"):gsub("%-.*$", "")
		parts[#parts + 1] = ns.ClassColored(name, member.class)
	end
	return table.concat(parts, ", ")
end

local function YouAmong(givers)
	for _, member in ipairs(givers) do
		if member.me then
			return true
		end
	end
	return false
end

-- A click casts the first of `ids` you know on you.
local function CastAction(ids)
	local id = FirstKnown(ids)
	local name = id and ns.SpellName(id)
	return name and { type = "spell", spell = name, unit = "player" } or nil
end

------------------------------------------------------------------------------
-- Blessings

-- How many of the wanted kinds the paladins can give at once, each paladin one kind: the
-- biggest matching of paladins to kinds (augmenting paths; a handful of each).
local function Slots(paladins, kinds)
	local owner = {} -- kind -> paladin index
	local function Try(index, seen)
		for _, kind in ipairs(kinds) do
			if paladins[index].can[kind] and not seen[kind] then
				seen[kind] = true
				if not owner[kind] or Try(owner[kind], seen) then
					owner[kind] = index
					return true
				end
			end
		end
		return false
	end
	local count = 0
	for index = 1, #paladins do
		if Try(index, {}) then
			count = count + 1
		end
	end
	return count
end

-- Adds `row` to the section `category` ("self", "party" or "items") of `rows` (the list in its fixed
-- order), and to the count: to `have` or `missing`.
local function Push(out, row, category)
	row.category = category
	out.rows[#out.rows + 1] = row
	local list = row.have and out.have or out.missing
	list[#list + 1] = row
end

local function Blessings(out, auras, roster, wanted)
	local paladins = {}
	for _, member in ipairs(roster) do
		if member.class == "PALADIN" and member.online then
			local can = {}
			for _, kind in ipairs(wanted) do
				local blessing = Data.BLESSINGS[kind]
				can[kind] = Able(member, blessing.ids, blessing.level)
			end
			paladins[#paladins + 1] = { member = member, can = can }
		end
	end
	local rows, haveCount = {}, 0 -- kind -> row
	for _, kind in ipairs(wanted) do
		local blessing = Data.BLESSINGS[kind]
		local aura = Find(auras, blessing.ids, Data.Names(blessing.ids))
		if aura then
			haveCount = haveCount + 1
			rows[kind] = {
				key = "blessing:" .. kind,
				kind = "blessing",
				have = true,
				name = aura.name,
				icon = aura.icon or ns.SpellIcon(blessing.ids[1]),
				expires = aura.expires,
				spell = aura.id,
				action = CastAction(blessing.ids), -- kept only while it runs out
			}
		end
	end
	local short = math.max(Slots(paladins, wanted), haveCount) - haveCount
	for _, kind in ipairs(wanted) do
		if short <= 0 then
			break
		end
		if not rows[kind] then
			local blessing = Data.BLESSINGS[kind]
			local able = {}
			for _, paladin in ipairs(paladins) do
				if paladin.can[kind] then
					able[#able + 1] = paladin.member
				end
			end
			if #able > 0 then
				short = short - 1
				rows[kind] = {
					key = "blessing:" .. kind,
					kind = "blessing",
					name = ns.SpellName(blessing.ids[1]) or kind,
					icon = ns.SpellIcon(blessing.ids[1]),
					hint = GiverText(able),
					available = true, -- someone here can give it
					spell = blessing.ids[1],
					action = YouAmong(able) and CastAction(blessing.ids) or nil,
				}
			end
		end
	end
	-- In the order the blessings are wanted, whether on you or not.
	for _, kind in ipairs(wanted) do
		if rows[kind] then
			Push(out, rows[kind], "party")
		end
	end
end

------------------------------------------------------------------------------
-- Entries

-- How many of item `id` you have in your bags, with the banks the flags name (as
-- C_Item.GetItemCount takes them).
local function ItemCount(id, bank, uses, reagentBank, accountBank)
	local ok, count = pcall(C_Item.GetItemCount, id, bank, uses, reagentBank, accountBank)
	return ok and Plain(count, "number") or 0
end

-- How many of items `ids` you have: in your bags, in your bank and in your Warbank.
local function Counts(ids)
	local bags, bank, account = 0, 0, 0
	for _, id in ipairs(ids) do
		local carried = ItemCount(id)
		bags = bags + carried
		bank = bank + math.max(0, ItemCount(id, true, false, true) - carried)
		account = account + math.max(0, ItemCount(id, false, false, false, true) - carried)
	end
	return bags, bank, account
end

-- The first of items `ids` in your bags, or nil.
local function InBags(ids)
	for _, id in ipairs(ids) do
		if ItemCount(id) > 0 then
			return id
		end
	end
	return nil
end

-- A row for items `ids`: named after the first one in your bags (or the first of them), with how many
-- of them you have.
local function ItemsRow(key, kind, ids)
	local first = InBags(ids) or ids[1]
	local bags, bank, account = Counts(ids)
	return {
		key = key,
		kind = kind,
		name = ns.ItemName(first) or L.UNKNOWN_ITEM:format(first),
		icon = ns.ItemIcon(first),
		item = first,
		bags = bags,
		bank = bank,
		account = account,
	}
end

-- What item `id` puts on you: { ids, names } to look for, or nil while its data loads.
local function ItemBuff(id)
	local listed = Data.ITEM_BUFFS[id]
	if listed then
		return { ids = listed }
	end
	if not (C_Item and C_Item.GetItemSpell) then
		return nil
	end
	local ok, name, spell = pcall(C_Item.GetItemSpell, id)
	name, spell = ok and Plain(name, "string"), ok and Plain(spell, "number")
	if not spell then
		ns.ItemName(id) -- asks the game for the item once; ITEM_DATA_LOAD_RESULT follows
		return nil
	end
	if Data.IsFoodSpell(name) then
		local wellFed = Data.WellFedName()
		return { ids = {}, names = wellFed and { [wellFed] = true } or {} }
	end
	return { ids = { spell }, names = name and { [name] = true } or nil }
end

-- Whether all of items `ids` are needless: scrolls of a stat whose class buff (Data.STAND_INS),
-- always the stronger one, is in `covers` (a set of class buff keys).
local function Covered(ids, covers)
	for _, id in ipairs(ids) do
		local key = Data.STAND_INS[id]
		if not (key and covers[key]) then
			return false -- this one stacks with it, or nothing covers it
		end
	end
	return #ids > 0
end

local function ItemRow(entry, index, auras, covers)
	local found, loading
	for _, id in ipairs(entry.ids) do
		local buff = ItemBuff(id)
		if buff then
			found = found or Find(auras, buff.ids, buff.names)
		else
			loading = true
		end
	end
	if not found and Covered(entry.ids, covers) then
		return nil -- the class buff of its stat is on you, or someone here gives it
	end
	local row = ItemsRow("entry:" .. index, "item", entry.ids)
	if found then
		row.have, row.expires = true, found.expires
	elseif loading then
		row.hint, row.available = L.BUFFS_LOADING, true
	else
		row.available = row.bags > 0
	end
	if row.bags > 0 then
		row.action = { type = "item", item = "item:" .. row.item }
	end
	return row
end

-- One of the preset's potions: yours once any of its items is in your bags. No action: a click on a
-- checklist shouldn't drink it.
local function PotionRow(potion, index)
	local row = ItemsRow("potion:" .. index, "potion", potion.ids)
	row.category, row.have = "potions", row.bags > 0
	return row
end

-- The item in inventory slot `slot` if it is a weapon, and its weapon subclass (10 a staff,
-- 15 a dagger...); nil when it holds no weapon.
local function Weapon(slot)
	local id = GetInventoryItemID and Plain(GetInventoryItemID("player", slot), "number")
	if not id then
		return nil
	end
	local ok, _, _, _, _, _, class, subclass = pcall(C_Item.GetItemInfoInstant, id)
	if not (ok and class == WEAPON_CLASS) then
		return nil
	end
	return id, Plain(subclass, "number")
end

-- The items of `ids` that go on a weapon of subclass `subclass` (a mage's imbue scroll only on a
-- staff, a weightstone only on a blunt weapon; most on any).
local function Fitting(ids, subclass)
	local out = {}
	for _, id in ipairs(ids) do
		local mask = Data.WEAPON_TYPES[id]
		if not mask or not subclass or math.floor(mask / 2 ^ subclass) % 2 == 1 then
			out[#out + 1] = id
		end
	end
	return out
end

-- The enchants a weapon entry's items put on a weapon, as a set, or nil when none is known (then
-- any enchant counts). Forever's imbues (poisons, Spellstones...) sit beside an oil or a stone,
-- so an entry for each can be on the same hand.
local function WantedEnchants(ids)
	local wanted
	for _, id in ipairs(ids) do
		local enchant = Data.WEAPON_ENCHANTS[id] or Data.WEAPON_IMBUES[id]
		if enchant then
			wanted = wanted or {}
			wanted[enchant] = true
		end
	end
	return wanted
end

-- An enchant (`wanted`, or any) on weapon slot `slot` ("main" or "off"): an oil or stone, an imbue
-- or a shaman's weapon spell. Its end (GetTime) and enchant ID, or nil.
local function WeaponEnchantEnd(slot, wanted)
	local Item, enums = C_Item, Enum or {}
	if not (Item and Item.GetWeaponEnchantInfo) then
		return nil
	end
	local slots = enums.WeaponSlot or { MainHand = 0, OffHand = 1 }
	local types = enums.ItemEnchantType or { Temporary = 2, Imbue = 3 }
	local ok, list = pcall(Item.GetWeaponEnchantInfo, slot == "off" and slots.OffHand or slots.MainHand)
	if not ok or type(list) ~= "table" then
		return nil
	end
	for _, info in ipairs(list) do
		local kind, left = Plain(info.enchantType, "number"), Plain(info.timeLeft, "number")
		local enchant = Plain(info.enchantID, "number")
		if
			info.hasEnchant == true
			and (kind == types.Temporary or kind == types.Imbue)
			and left
			and left > 0
			and (not wanted or (enchant and wanted[enchant]))
		then
			return GetTime() + left / 1000, enchant
		end
	end
	return nil
end

local function WeaponRow(entry, index)
	local inventory = SLOTS[entry.slot] or SLOTS.main
	local weapon, subclass = Weapon(inventory)
	if not weapon then
		return nil -- nothing to put it on
	end
	local ids = Fitting(entry.ids, subclass)
	if #entry.ids > 0 and #ids == 0 then
		return nil -- none of it goes on this weapon (a staff's scroll, a dagger in hand)
	end
	local first = InBags(ids) or ids[1]
	local bags, bank, account = Counts(ids)
	local where = entry.slot == "off" and L.BUFFS_OFF_HAND or L.BUFFS_MAIN_HAND
	local row = {
		key = "entry:" .. index,
		kind = "weapon",
		name = first and (ns.ItemName(first) or L.UNKNOWN_ITEM:format(first)) or L.BUFFS_ANY_ENHANCEMENT,
		icon = first and ns.ItemIcon(first)
			or (GetInventoryItemTexture and GetInventoryItemTexture("player", inventory)),
		item = first,
		inventory = inventory,
		where = where,
		bags = bags,
		bank = bank,
		account = account,
	}
	local ends = WeaponEnchantEnd(entry.slot, WantedEnchants(entry.ids))
	if ends then
		row.have, row.expires = true, ends
	else
		row.available = not first or bags > 0
	end
	local use = InBags(ids)
	if use then
		row.action = { type = "macro", macrotext = ("/use item:%d\n/use %d"):format(use, inventory) }
	end
	return row
end

-- The imbues a spell entry's spells put on a weapon (a shaman's Windfury Weapon...), as a set, when
-- all of them are such spells (Data.WEAPON_SPELLS); nil otherwise.
local function WeaponSpells(ids)
	local wanted
	for _, id in ipairs(ids) do
		local enchant = Data.WEAPON_SPELLS[id]
		if not enchant then
			return nil
		end
		wanted = wanted or {}
		wanted[enchant] = true
	end
	return wanted
end

-- A shaman's weapon spells: one of their imbues on either weapon, named after the one that's on.
-- Left out with no weapon in hand.
local function WeaponSpellRow(entry, index, wanted)
	if not Weapon(SLOTS.main) then
		return nil
	end
	local ends, enchant = WeaponEnchantEnd("main", wanted)
	if not ends then
		ends, enchant = WeaponEnchantEnd("off", wanted)
	end
	local shown = entry.ids[1]
	for _, id in ipairs(entry.ids) do
		if enchant and Data.WEAPON_SPELLS[id] == enchant then
			shown = id
			break
		end
	end
	local row = {
		key = "entry:" .. index,
		kind = "weapon",
		name = ns.SpellName(shown) or L.UNKNOWN_SPELL:format(shown),
		icon = ns.SpellIcon(shown),
		spell = shown,
		action = CastAction(entry.ids),
	}
	if ends then
		row.have, row.expires = true, ends
	else
		row.available = row.action ~= nil -- you can cast it
	end
	return row
end

local function SpellRow(entry, index, auras)
	local weaponSpells = WeaponSpells(entry.ids)
	if weaponSpells then
		return WeaponSpellRow(entry, index, weaponSpells)
	end
	-- Well Fed only by its exact ID: 30 different buffs share that name.
	local names = {}
	local wellFed = Data.WellFedName()
	for name in pairs(Data.Names(entry.ids)) do
		if name ~= wellFed then
			names[name] = true
		end
	end
	local aura = Find(auras, entry.ids, names)
	local first = entry.ids[1]
	local row = {
		key = "entry:" .. index,
		kind = "spell",
		name = aura and aura.name or ns.SpellName(first) or L.UNKNOWN_SPELL:format(first),
		icon = aura and aura.icon or ns.SpellIcon(first),
		spell = aura and aura.id or first,
		action = CastAction(entry.ids),
	}
	if aura then
		row.have, row.expires = true, aura.expires
	else
		row.available = row.action ~= nil -- you can cast it
	end
	return row
end

------------------------------------------------------------------------------
-- The count

--- Everything `preset` (nil: none, the class defaults alone) expects: { total, active, rows (in
--- a fixed order: self buffs, party buffs, items, potions), have = the buffs on you, missing = the
--- rest of them (neither has the potions), nextExpiry, hidden = how many buffs on you the game keeps
--- from addons }, or { unknown = true } while auras are hidden.
--- A row: { key, kind, category ("self", "party", "items" or "potions"), have (a potion: in your
--- bags), available (missing, but you could fix it now: in your bags, yours to cast, or someone here
--- can give it), name, icon, hint (who can give it, or Loading...), expires (GetTime; 0 = no end),
--- expiring, where (the hand a weapon enhancement goes on), bags, bank, account (an item's or a
--- potion's: how many you have there), action = the secure button's attributes for a click (nil:
--- none), spell / item / inventory (tooltip) }.
function Check.Evaluate(preset)
	local auras = ReadAuras()
	if not auras then
		return { unknown = true }
	end
	local class = MyClass()
	local roster, mine = Check.Roster()
	local out = { rows = {}, have = {}, missing = {}, preset = preset, hidden = auras.hidden }
	local entries = preset and preset.entries or {}
	-- One of the preset's entries, in its section (the next weapon enchant to run out noted).
	local function Entry(row, category)
		if row then
			Push(out, row, category)
			if row.kind == "weapon" and row.have and (not out.nextExpiry or row.expires < out.nextExpiry) then
				out.nextExpiry = row.expires
			end
		end
	end
	for index, entry in ipairs(entries) do
		if entry.kind == "spell" and #entry.ids > 0 then
			Entry(SpellRow(entry, index, auras), "self")
		end
	end
	local covers = {} -- class buff keys that are on you or count here (Data.STAND_INS)
	for _, buff in ipairs(Data.PARTY) do
		local aura = Find(auras, buff.ids, Data.Names(buff.ids))
		if aura then
			covers[buff.key] = true
		end
		if Presets.Party(preset, buff.key, class) then
			if aura then
				Push(out, {
					key = buff.key,
					kind = "party",
					have = true,
					name = aura.name,
					icon = aura.icon or ns.SpellIcon(buff.ids[1]),
					expires = aura.expires,
					spell = aura.id,
					action = CastAction(buff.ids), -- kept only while it runs out
				}, "party")
			else
				local givers = Givers(roster, mine, buff)
				if #givers > 0 then
					covers[buff.key] = true
					Push(out, {
						key = buff.key,
						kind = "party",
						name = ns.SpellName(buff.ids[1]) or buff.key,
						icon = ns.SpellIcon(buff.ids[1]),
						hint = GiverText(givers),
						available = true, -- someone here can give it
						spell = buff.ids[1],
						action = YouAmong(givers) and CastAction(buff.ids) or nil,
					}, "party")
				end
			end
		end
	end
	Blessings(out, auras, roster, Presets.WantedBlessings(preset, class))
	for index, entry in ipairs(entries) do
		if entry.kind == "weapon" then
			Entry(WeaponRow(entry, index), "items")
		elseif entry.kind == "item" and #entry.ids > 0 then
			Entry(ItemRow(entry, index, auras, covers), "items")
		end
	end
	for index, potion in ipairs(preset and preset.potions or {}) do
		if #potion.ids > 0 then
			out.rows[#out.rows + 1] = PotionRow(potion, index)
		end
	end
	-- Running out: amber, and a click renews it (rows with an action keep it only then).
	local now = GetTime()
	for _, row in ipairs(out.have) do
		row.expiring = row.expires ~= nil and row.expires > 0 and row.expires - now <= EXPIRING
		if not row.expiring then
			row.action = nil
		end
	end
	out.active, out.total = #out.have, #out.have + #out.missing
	return out
end

Check.EXPIRING = EXPIRING
