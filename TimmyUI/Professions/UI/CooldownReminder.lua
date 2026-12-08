local _, timmyUI = ...
local ns = timmyUI.Craft

--- Professions > Reminder at login: at the first login of a session (not a /reload), a window with
--- every character's profession cooldowns that are ready or will be within 8 hours: each character
--- in their class colour, then those cooldowns with the time left, or Ready. In TimmyUI's popover
--- look (Core/Popover.lua); its X or Escape closes it. Nothing shows when none is that close; during
--- a fight it waits for the end.
---@class CraftCooldownReminder
local Reminder = ns.CooldownReminder
local Cooldowns = ns.Cooldowns
local Database = ns.Database
local Events = ns.Events
local Format = ns.Format
local L = ns.L

local WITHIN = 8 * 3600 -- seconds: cooldowns ready within this are listed
local DELAY = 4 -- seconds after the loading screen (this character's cooldowns are read by then)
local WIDTH = 240
local ROW = 20
local ICON = 16
local INDENT = 8 -- a cooldown's row, under its character
local MAX_VIEW = 320 -- the list scrolls past this height
local READY = "40ff40"

local popover, fonts
local rows = {} -- the list's lines (reused): { icon, name, left }
local shown = 0 -- lines in use
local waiting = false -- the window waits for the end of a fight

--- Every character with a cooldown ready within 8 hours, by name: { { entry, cooldowns = { { def,
--- left } } } }, left in seconds (0: ready).
---@param now number time()
function Reminder.Due(now)
	local out = {}
	for _, character in ipairs(Cooldowns.List(now)) do
		local due = {}
		for _, cooldown in ipairs(character.cooldowns) do
			if cooldown.left < WITHIN then
				due[#due + 1] = cooldown
			end
		end
		if #due > 0 then
			out[#out + 1] = { entry = character.entry, cooldowns = due }
		end
	end
	return out
end

local function Create()
	local Popover = timmyUI.Popover
	fonts = Popover.NewFonts("TimmyUICooldownReminder")
	popover = Popover.New({
		name = "TimmyUICooldownReminder",
		title = L.CD_PAGE_TITLE,
		fonts = fonts,
		wheelStep = function()
			return 2 * ROW
		end,
	})
	popover.subtitle:SetText(L.CD_REMINDER_WITHIN)
	popover.frame:SetPoint("TOP", UIParent, "TOP", 0, -160)
end

-- List line `index` at `y`: a character (no icon) or one of its cooldowns.
local function Line(index, y, icon, name, left)
	local line = rows[index]
	if not line then
		local Popover = timmyUI.Popover
		line = {
			icon = popover.list:CreateTexture(nil, "ARTWORK"),
			name = Popover.Text(popover.list, fonts.body),
			left = Popover.Text(popover.list, fonts.body, "RIGHT"),
		}
		line.icon:SetSize(ICON, ICON)
		line.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		rows[index] = line
	end
	local middle = -(y + ROW / 2)
	line.icon:ClearAllPoints()
	line.icon:SetPoint("LEFT", popover.list, "TOPLEFT", INDENT, middle)
	line.icon:SetTexture(icon)
	line.icon:SetShown(icon ~= nil)
	line.name:ClearAllPoints()
	line.name:SetPoint("LEFT", popover.list, "TOPLEFT", icon and INDENT + ICON + 6 or 0, middle)
	line.name:SetText(name)
	line.name:Show()
	line.left:ClearAllPoints()
	line.left:SetPoint("RIGHT", popover.list, "TOPLEFT", WIDTH, middle)
	line.left:SetText(left or "")
	line.left:Show()
	return line
end

--- Shows the window with the cooldowns ready within 8 hours. Returns whether it shows (nothing
--- that close, or TimmyUI's popovers missing: no).
function Reminder.Show()
	local due = Reminder.Due(time())
	if #due == 0 or not timmyUI.Popover then
		return false
	end
	if not popover then
		Create()
	end
	timmyUI.Popover.ApplyFonts(fonts)
	local y, index = 0, 0
	for _, character in ipairs(due) do
		index = index + 1
		Line(index, y, nil, Format.ClassColored(character.entry.name, character.entry.class))
		y = y + ROW
		for _, cooldown in ipairs(character.cooldowns) do
			local left = cooldown.left > 0 and Format.TimeLeft(cooldown.left) or Format.Color(L.CD_READY_NOW, READY)
			index = index + 1
			Line(index, y, ns.Prices.ItemIcon(cooldown.def.icon), cooldown.def.name, left)
			y = y + ROW
		end
	end
	for i = index + 1, #rows do
		rows[i].icon:Hide()
		rows[i].name:Hide()
		rows[i].left:Hide()
	end
	shown = index
	popover:Size(WIDTH, y, MAX_VIEW)
	popover.frame:Show()
	return true
end

-- At login, once the setting is on: the window (after the fight, during one).
local function AtLogin()
	if not Database.Get("cooldownReminder") then
		return
	end
	if InCombatLockdown() then
		waiting = true
		return
	end
	Reminder.Show()
end

--- For tests: the window (nil until it first shows), line `index`'s widgets, and its lines as
--- "name | time left".
function Reminder.Frame()
	return popover and popover.frame
end

function Reminder.Row(index)
	return rows[index]
end

function Reminder.Lines()
	local out = {}
	for i = 1, shown do
		local left = rows[i].left:GetText() or ""
		out[i] = (rows[i].name:GetText() or "") .. (left ~= "" and " | " .. left or "")
	end
	return out
end

function Reminder.Init()
	Events.On("PLAYER_ENTERING_WORLD", function(isInitialLogin)
		if isInitialLogin then
			C_Timer.After(DELAY, AtLogin)
		end
	end)
	Events.On("PLAYER_REGEN_ENABLED", function()
		if waiting then
			waiting = false
			AtLogin()
		end
	end)
end
