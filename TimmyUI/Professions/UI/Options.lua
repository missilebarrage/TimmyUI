local _, timmyUI = ...
local ns = timmyUI.Craft

--- The settings window's Professions page (/timmy > Economy > Professions, Settings/Window.lua
--- builds it from these rows). Settings live in TimmyUIDB.craft.settings and also change from
--- the recipe list's sort menu; the page follows those changes (CF_SETTINGS_CHANGED).
---@class CraftOptions
local Options = ns.Options
local Database = ns.Database
local L = ns.L

local function Get(key)
	return function()
		return Database.Get(key)
	end
end

-- Database checks a value and announces the change.
local function Set(key)
	return function(value)
		Database.Set(key, value)
	end
end

local function Header(text)
	return { type = "header", text = text }
end

local function Toggle(key, label, tooltip)
	return {
		type = "toggle",
		key = key,
		label = label,
		tooltip = tooltip,
		get = Get(key),
		set = Set(key),
		default = Database.DEFAULTS[key],
	}
end

local function Dropdown(key, label, tooltip, choices)
	return {
		type = "dropdown",
		key = key,
		label = label,
		tooltip = tooltip,
		choices = choices,
		get = Get(key),
		set = Set(key),
		default = Database.DEFAULTS[key],
	}
end

local function Slider(key, label, tooltip, format)
	local range = Database.RANGES[key]
	return {
		type = "slider",
		key = key,
		label = label,
		tooltip = tooltip,
		min = range[1],
		max = range[2],
		step = 1,
		format = function(value)
			return string.format(format, value)
		end,
		get = Get(key),
		set = Set(key),
		default = Database.DEFAULTS[key],
	}
end

--- The page's settings, as the window's rows (Settings/Pages.lua describes them).
function Options.Rows()
	return {
		Header(L.OPTIONS_LIST),
		Toggle("listOverlay", L.OPTION_LIST_OVERLAY, L.OPTION_LIST_OVERLAY_TOOLTIP),
		Dropdown("sortMode", L.SORT_TITLE, L.OPTION_SORT_TOOLTIP, {
			{ "category", L.SORT_CATEGORY },
			{ "profit", L.SORT_PROFIT },
		}),
		Toggle("showProfit", L.OPTION_SHOW_PROFIT, L.OPTION_SHOW_PROFIT_TOOLTIP),
		Dropdown("rowHeight", L.OPTION_ROW_HEIGHT, L.OPTION_ROW_HEIGHT_TOOLTIP, {
			{ 16, L.OPTION_ROW_COMPACT },
			{ 20, L.OPTION_ROW_NORMAL },
		}),
		Toggle("colorByDifficulty", L.OPTION_COLOR_DIFFICULTY, L.OPTION_COLOR_DIFFICULTY_TOOLTIP),
		Toggle("skillUpIcons", L.OPTION_SKILL_ICONS, L.OPTION_SKILL_ICONS_TOOLTIP),
		Header(L.OPTIONS_RECIPE_PANEL),
		Toggle("showCosts", L.OPTION_SHOW_COSTS, L.OPTION_SHOW_COSTS_TOOLTIP),
		Header(L.OPTIONS_PRICES),
		Toggle("pricesTab", L.OPTION_PRICES_TAB, L.OPTION_PRICES_TAB_TOOLTIP),
		Slider("staleDays", L.OPTION_STALE_DAYS, L.OPTION_STALE_DAYS_TOOLTIP, L.DAYS_FORMAT),
		Toggle("ignoreStale", L.OPTION_IGNORE_STALE, L.OPTION_IGNORE_STALE_TOOLTIP),
		Header(L.OPTIONS_COOLDOWNS),
		Toggle("cooldownAlerts", L.OPTION_COOLDOWN_ALERTS, L.OPTION_COOLDOWN_ALERTS_TOOLTIP),
		Toggle("cooldownCountdown", L.OPTION_COOLDOWN_COUNTDOWN, L.OPTION_COOLDOWN_COUNTDOWN_TOOLTIP),
		Toggle("cooldownReminder", L.OPTION_COOLDOWN_REMINDER, L.OPTION_COOLDOWN_REMINDER_TOOLTIP),
		Toggle("cooldownsTab", L.OPTION_COOLDOWNS_TAB, L.OPTION_COOLDOWNS_TAB_TOOLTIP),
		{
			type = "button",
			label = L.OPTION_COOLDOWN_LIST,
			text = L.BUTTON_COOLDOWN_LIST,
			tooltip = L.OPTION_COOLDOWN_LIST_TOOLTIP,
			onClick = function()
				ns.CooldownLines.ShowList()
			end,
		},
	}
end

--- Opens the settings window on this page (not possible during combat).
function Options.Open()
	if InCombatLockdown() then
		ns.Print(L.OPTIONS_IN_COMBAT)
		return
	end
	if timmyUI.Window then
		timmyUI.Window.Open("professions")
	end
end
