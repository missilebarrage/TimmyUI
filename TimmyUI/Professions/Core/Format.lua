local _, timmyUI = ...
local ns = timmyUI.Craft

--- Text formatting: money (with the game's coin icons) and colors.
---@class CraftFormat
local Format = ns.Format

local GOLD, SILVER = 10000, 100

local COLOR = {
	gain = "33d633",
	loss = "ff4c4c",
	unknown = "8c8c8c",
}
Format.COLOR = COLOR

--- Wraps text in a color escape (hex "rrggbb").
---@param text string
---@param hex string
---@return string
function Format.Color(text, hex)
	return "|cff" .. hex .. text .. "|r"
end

-- The game's own coin formats (GlobalStrings): an amount and its coin icon, sized to the text.
local COIN = {
	gold = GOLD_AMOUNT_TEXTURE or "%d|TInterface\\MoneyFrame\\UI-GoldIcon:%d:%d:2:0|t",
	silver = SILVER_AMOUNT_TEXTURE or "%d|TInterface\\MoneyFrame\\UI-SilverIcon:%d:%d:2:0|t",
	copper = COPPER_AMOUNT_TEXTURE or "%d|TInterface\\MoneyFrame\\UI-CopperIcon:%d:%d:2:0|t",
}
-- Colorblind mode shows letters instead of coins, as Blizzard's money strings do.
local SYMBOL = {
	gold = GOLD_AMOUNT_SYMBOL or "g",
	silver = SILVER_AMOUNT_SYMBOL or "s",
	copper = COPPER_AMOUNT_SYMBOL or "c",
}

local function Colorblind()
	local cvar = C_CVar
	return cvar ~= nil and cvar.GetCVar ~= nil and cvar.GetCVar("colorblindMode") == "1"
end

--- Copper amount with coin icons: 1(g) 20(s) 5(c). With compact, only the two largest units are
--- shown (rounded toward zero): 1(g) 20(s), 35(s) 10(c), 48(c).
---@param copper number
---@param options table? { compact = boolean, signed = boolean }
---@return string
function Format.Money(copper, options)
	options = options or {}
	local letters = Colorblind()
	local function Unit(amount, coin)
		if letters then
			return amount .. SYMBOL[coin]
		end
		return COIN[coin]:format(amount, 0, 0)
	end
	local negative = copper < 0
	local amount = math.floor(math.abs(copper) + 0.5)
	local gold = math.floor(amount / GOLD)
	local silver = math.floor((amount % GOLD) / SILVER)
	local copperLeft = amount % SILVER
	local parts = {}
	if gold > 0 then
		parts[#parts + 1] = Unit(gold, "gold")
	end
	if silver > 0 and not (options.compact and #parts >= 2) then
		parts[#parts + 1] = Unit(silver, "silver")
	end
	if (copperLeft > 0 or #parts == 0) and not (options.compact and (#parts >= 2 or gold > 0)) then
		parts[#parts + 1] = Unit(copperLeft, "copper")
	end
	local text = table.concat(parts, " ")
	if negative and amount > 0 then
		text = "-" .. text
	elseif options.signed and amount > 0 then
		text = "+" .. text
	end
	return text
end

--- A signed amount colored green (gain) or red (loss).
---@param copper number
---@param compact boolean?
---@return string
function Format.Profit(copper, compact)
	local text = Format.Money(copper, { compact = compact, signed = true })
	if copper > 0 then
		return Format.Color(text, COLOR.gain)
	elseif copper < 0 then
		return Format.Color(text, COLOR.loss)
	end
	return text
end

--- "?" in the unknown color, for values that can't be computed yet.
---@return string
function Format.Unknown()
	return Format.Color("?", COLOR.unknown)
end

--- Time left, the two largest units, rounded up to the minute: "2 d 4 h", "3 d", "15 h 20 min",
--- "23 h", "12 min".
---@param seconds number
---@return string
function Format.TimeLeft(seconds)
	local L = ns.L
	local minutes = math.ceil(seconds / 60)
	local days, hours = math.floor(minutes / 1440), math.floor(minutes % 1440 / 60)
	if days > 0 then
		return hours > 0 and L.CD_DAYS_HOURS:format(days, hours) or L.CD_DAYS:format(days)
	elseif hours > 0 then
		return minutes % 60 > 0 and L.CD_HOURS_MINUTES:format(hours, minutes % 60) or L.CD_HOURS:format(hours)
	end
	return L.CD_MINUTES:format(minutes)
end

--- A character's name in their class color (plain when the class is unknown).
---@param name string
---@param class string?
---@return string
function Format.ClassColored(name, class)
	if C_ClassColor and C_ClassColor.GetClassColor and type(class) == "string" then
		local ok, color = pcall(C_ClassColor.GetClassColor, class)
		if ok and color then
			return color:WrapTextInColorCode(name)
		end
	end
	return name
end
