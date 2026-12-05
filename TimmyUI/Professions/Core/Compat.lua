local _, timmyUI = ...
local ns = timmyUI.Craft

--- Thin, defensive wrappers around client APIs: every call is guarded against missing
--- functions (the Forever client drops deprecated globals) and secret values.
---@class CraftCompat
local Compat = ns.Compat

--- A spell's localized name (recipes are spells; the client always has these).
---@param spellID integer
---@return string?
function Compat.SpellName(spellID)
	local spell = C_Spell
	if spell and spell.GetSpellName then
		return ns.Str(spell.GetSpellName(spellID))
	end
end

--- An item's sell price and bind type, or nil while the client hasn't loaded the item.
---@param itemID integer
---@return number? sellPrice
---@return integer? bindType
function Compat.ItemSale(itemID)
	local item = C_Item
	if not (item and item.GetItemInfo) then
		return nil
	end
	local name, _, _, _, _, _, _, _, _, _, sellPrice, _, _, bindType = item.GetItemInfo(itemID)
	if not name then
		return nil
	end
	return ns.Num(sellPrice) or 0, ns.Num(bindType) or 0
end

--- Asks the client to load an item; ITEM_DATA_LOAD_RESULT fires when it arrives.
---@param itemID integer
function Compat.RequestItem(itemID)
	local item = C_Item
	if item and item.RequestLoadItemDataByID then
		item.RequestLoadItemDataByID(itemID)
	end
end

--- The player's faction: "A", "H", or "" (neutral, e.g. a Pandaren before choosing).
---@return string
function Compat.PlayerFaction()
	local faction = UnitFactionGroup and UnitFactionGroup("player")
	return faction == "Alliance" and "A" or faction == "Horde" and "H" or ""
end
