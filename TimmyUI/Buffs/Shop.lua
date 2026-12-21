-- Buffs, shopping: while the auction house is open and Auctionator is there, the list window (Buffs/List.lua)
-- has a Shop button. A click searches the auction house for everything the list in use wants you to carry
-- (its items, oils and stones, and potions: every alternative, once each), in Auctionator's Shopping tab, as
-- the Search button Auctionator adds to the professions window does: a temporary shopping list of exact
-- names, named after your list. Items that can't be sold (bound when picked up, quest items) are left out.
local _, ns = ...
local L = ns.L
local Presets = ns.BuffPresets

local Shop = {}
ns.BuffShop = Shop

local BIND_PICKUP, BIND_QUEST = 1, 4 -- GetItemInfo's bind types that never reach the auction house

local open = false -- the auction house is open

-- Auctionator's public API with its shopping searches, or nil.
local function API()
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if type(api) == "table" and type(api.MultiSearchAdvanced) == "function" then
		return api
	end
	return nil
end

--- Whether the list window has its Shop button now: the auction house open, Auctionator there, a list in
--- use.
function Shop.Available()
	return open and API() ~= nil and Presets.Active() ~= nil
end

local function Sellable(id)
	local bind = C_Item.GetItemInfo and select(14, C_Item.GetItemInfo(id))
	return bind ~= BIND_PICKUP and bind ~= BIND_QUEST -- (not known yet: it may be)
end

--- What list `preset` wants you to carry: item IDs in its order, its entries' then its potions', each once.
function Shop.Items(preset)
	local ids, seen = {}, {}
	for _, entries in ipairs({ preset.entries or {}, preset.potions or {} }) do
		for _, entry in ipairs(entries) do
			for _, id in ipairs(entry.kind ~= "spell" and entry.ids or {}) do
				if not seen[id] then
					seen[id] = true
					ids[#ids + 1] = id
				end
			end
		end
	end
	return ids
end

--- The Shop button: searches for the list in use in Auctionator's Shopping tab. Returns whether it did.
function Shop.Search()
	local preset, api = Presets.Active(), API()
	if not (open and preset and api) then
		return false
	end
	local terms, named, missing = {}, {}, 0
	for _, id in ipairs(Shop.Items(preset)) do
		if Sellable(id) then
			local name = ns.ItemName(id) -- asks the game for a name it doesn't have yet
			if not name then
				missing = missing + 1
			elseif not named[name] and not name:find('[;%^"]') then -- (Auctionator's separators)
				named[name] = true
				terms[#terms + 1] = { searchString = name, isExact = true, categoryKey = "" }
			end
		end
	end
	if missing > 0 then
		ns.Print(L.BUFFS_SHOP_LOADING:format(missing))
	end
	if #terms == 0 then
		if missing == 0 then
			ns.Print(L.BUFFS_SHOP_EMPTY)
		end
		return false
	end
	local ok = pcall(api.MultiSearchAdvanced, L.TITLE .. ": " .. preset.name, terms)
	if not ok then
		ns.Print(L.BUFFS_SHOP_FAILED)
	end
	return ok
end

-- The auction house opened or closed: the list window, if open, with or without its button.
local function Changed(shown)
	open = shown
	local result = ns.Buffs and ns.Buffs.Result()
	if result and ns.BuffList and ns.BuffList.IsShown() then
		ns.BuffList.Update(result)
	end
end

function Shop.Init()
	ns.RegisterEvent("AUCTION_HOUSE_SHOW", function()
		Changed(true)
	end)
	ns.RegisterEvent("AUCTION_HOUSE_CLOSED", function()
		Changed(false)
	end)
end
