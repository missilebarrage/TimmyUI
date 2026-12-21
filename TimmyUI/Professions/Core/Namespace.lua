local addonName, timmyUI = ...

-- Professions (formerly the Craft Forever addon) keeps its own namespace inside TimmyUI.
local ns = {}
timmyUI.Craft = ns

-- The addon's name, which Auctionator's API asks for.
ns.NAME = addonName
--- The name people see: in chat, on Auctionator's shopping lists.
ns.ADDON_TITLE = "Grey Tools"
ns.TITLE = "Professions"
--- Saved-variables schema (TimmyUIDB.craft.schema).
ns.SCHEMA = 2

-- Every module table exists before any module file runs, so files can capture each other
-- as locals regardless of load order.
ns.Events = {}
ns.Database = {}
ns.Compat = {}
ns.Format = {}
ns.Pricing = {}
ns.PriceHistory = {}
ns.AuctionFavorites = {}
ns.Recipes = {}
ns.Economics = {}
ns.RecipeSet = {}
ns.Style = {}
ns.Rows = {}
ns.RecipeList = {}
ns.Reagents = {}
ns.Costs = {}
ns.SideTabs = {}
ns.Prices = {}
ns.PriceDetail = {}
ns.Integration = {}
ns.Cooldowns = {}
ns.CooldownLines = {}
ns.CooldownTab = {}
ns.CooldownReminder = {}
ns.Options = {}

--- Localized strings. Locales/enUS.lua is the source of truth; a missing key shows the key itself.
ns.L = setmetatable({}, {
	__index = function(_, key)
		return key
	end,
})

do
	local version = C_AddOns and C_AddOns.GetAddOnMetadata(addonName, "Version")
	-- An unpackaged checkout still carries the packager token (e.g. "@project-version@").
	if type(version) ~= "string" or version == "" or version:find("^@") then
		version = "dev"
	end
	ns.VERSION = version
end

local issecretvalue = issecretvalue

--- Returns the value when it is a readable, finite number; otherwise nil.
---@return number?
function ns.Num(value)
	if issecretvalue and issecretvalue(value) then
		return nil
	end
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return value
end

--- Returns the value when it is a readable string; otherwise nil.
---@return string?
function ns.Str(value)
	if issecretvalue and issecretvalue(value) then
		return nil
	end
	if type(value) ~= "string" then
		return nil
	end
	return value
end

function ns.Print(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = tostring((select(i, ...)))
	end
	print("|cff4fb3ff" .. ns.ADDON_TITLE .. "|r: " .. table.concat(parts, " "))
end
