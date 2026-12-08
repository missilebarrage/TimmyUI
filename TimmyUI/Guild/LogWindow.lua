-- The guild changelog in a window of its own, in the popover look: the same list as on the guild window's
-- tab (Guild/LogList.lua). It opens by itself at login when someone joined or left meanwhile (an option),
-- and with /timmy > Guild and /tui guild, which can't open the guild window: opened by an addon, its
-- roster couldn't change ranks or notes. Drag it by any empty part; its X or Escape closes it.
local _, ns = ...
local L = ns.L
local Popover = ns.Popover
local Log = ns.GuildLog
local LogList = ns.GuildLogList

local LogWindow = {}
ns.GuildLogWindow = LogWindow

local LOOK = { width = 480, how = 258, when = 400 }
local MAX_VIEW = 420 -- the list scrolls past this height

local popover, fonts, log

local function Build()
	local guild = Log.Guild()
	popover.subtitle:SetText(guild and guild.name or "")
	popover:Size(LOOK.width, log:Read(), MAX_VIEW)
end

local function Create()
	fonts = Popover.NewFonts("TimmyUIGuildLog")
	popover = Popover.New({
		name = "TimmyUIGuildLog",
		title = L.GUILD_LOG_TITLE,
		fonts = fonts,
		wheelStep = function()
			return LogList.STEP
		end,
	})
	log = LogList.New(popover, LOOK)
	popover:Window()
	local frame = popover.frame
	frame:SetScript("OnHide", Log.Seen)
	-- Beside the profession cooldowns' reminder when that came up at login too.
	local reminder = ns.Craft and ns.Craft.CooldownReminder
	reminder = reminder and reminder.Frame and reminder.Frame()
	if reminder and reminder:IsShown() then
		frame:SetPoint("TOPLEFT", reminder, "TOPRIGHT", 10, 0)
	else
		frame:SetPoint("TOP", UIParent, "TOP", 0, -160)
	end
end

function LogWindow.Show()
	if not popover then
		Create()
	end
	popover.offset = 0
	Build()
	popover.frame:Show()
	popover.frame:Raise() -- over the settings window, when it was opened there
end

function LogWindow.IsShown()
	return popover ~= nil and popover.frame:IsShown()
end

function LogWindow.Toggle()
	if LogWindow.IsShown() then
		popover.frame:Hide()
	else
		LogWindow.Show()
	end
end

function LogWindow.Init()
	ns.On("GUILD_LOG_CHANGED", function(login)
		if login and ns.db.guildLogLogin and Log.New() > 0 then
			LogWindow.Show()
		elseif LogWindow.IsShown() then
			Build()
		end
	end)
	ns.On("SETTING_CHANGED", function(key)
		if key == "font" and fonts then
			Popover.ApplyFonts(fonts)
		end
	end)
end

--- For tests: the list as it shows (LogList's Shown), with { shown, subtitle, frame, close }.
function LogWindow.Shown()
	local out = log and log:Shown() or { titles = {}, rows = {} }
	out.shown = LogWindow.IsShown()
	if popover then
		out.subtitle, out.frame, out.close = popover.subtitle:GetText(), popover.frame, popover.close
	end
	return out
end
