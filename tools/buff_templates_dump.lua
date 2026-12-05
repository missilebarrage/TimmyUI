-- Prints TimmyUI's built-in buff presets (TimmyUI/Buffs/Templates.lua) as JSON for the data
-- check (buff_templates.py), with what they may refer to: the class buff keys, the blessing
-- kinds and the items with buffs of their own (Data.ITEM_BUFFS); and the tables it checks against
-- the game's (the weapon enhancements, Data.STAND_INS).
-- Usage: lua buff_templates_dump.lua <repository root>
local root = arg[1] or "."
local Json = dofile(root .. "/tools/json.lua")

local ns = {}
function ns.SpellName()
	return nil
end
for _, file in ipairs({ "Buffs/Data.lua", "Buffs/WeaponItems.lua", "Buffs/Templates.lua" }) do
	local chunk = assert(loadfile(root .. "/TimmyUI/" .. file))
	chunk("TimmyUI", ns)
end

local data = ns.BuffData
local keys, items = {}, {}
for key in pairs(data.BY_KEY) do
	keys[#keys + 1] = key
end
table.sort(keys)
for item in pairs(data.ITEM_BUFFS) do
	items[#items + 1] = item
end
table.sort(items)
-- Item IDs as object keys (JSON has only string keys).
local function Keyed(map)
	local out = {}
	for item, value in pairs(map or {}) do
		out[tostring(item)] = value
	end
	return out
end
io.write(Json.Encode({
	templates = data.TEMPLATES,
	partyKeys = keys,
	blessings = data.BLESSING_ORDER,
	itemBuffs = items,
	weaponEnchants = Keyed(data.WEAPON_ENCHANTS),
	weaponImbues = Keyed(data.WEAPON_IMBUES),
	weaponTypes = Keyed(data.WEAPON_TYPES),
	weaponSpells = Keyed(data.WEAPON_SPELLS),
	standIns = Keyed(data.STAND_INS),
}))
