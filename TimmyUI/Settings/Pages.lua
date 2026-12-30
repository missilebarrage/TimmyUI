-- The settings window's pages (Window.lua builds them), as data: the sidebar's groups, and for
-- each page its name, a line about it, its settings and the editors on its tabs.
--
-- A page's settings are a list of items: { type = "header", text }, or a control:
-- { type = "toggle" | "check" | "slider" | "dropdown", key, label, tooltip }, with min, max,
-- step and format for a slider and choices for a dropdown; they read and write TimmyUI's
-- setting `key` (ns.Get, ns.Set) unless they bring their own get and set. A button:
-- { type = "button", label, text, tooltip, onClick (given the button) }. Two items share a row, side by side. A
-- dropdown's choices can be a function (read as it opens); `disabled` (a function) dims a setting
-- while it returns why it can't be used. A header's Defaults button puts the settings under it back to their
-- defaults (ns.DEFAULTS, or an item's own `default`), and its Reset position button's frame (`reset`).
local _, ns = ...
local L = ns.L

local Pages = {}
ns.SettingsPages = Pages

local function Seconds(value)
	return string.format("%.1f s", value)
end

local function WholeSeconds(value)
	return string.format("%d s", value)
end

local function Percent(value)
	return string.format("%d%%", value)
end

local function Pixels(value)
	return string.format("%d px", value)
end

local function Number(value)
	return string.format("%d", value)
end

local function Header(text)
	return { type = "header", text = text }
end

local function Toggle(key, label, tooltip)
	return { type = "toggle", key = key, label = label, tooltip = tooltip }
end

local function Check(key, label, tooltip)
	return { type = "check", key = key, label = label, tooltip = tooltip }
end

local function Slider(key, label, tooltip, format)
	local range = ns.RANGES[key]
	return {
		type = "slider",
		key = key,
		label = label,
		tooltip = tooltip,
		min = range[1],
		max = range[2],
		step = range[3],
		format = format or Number,
	}
end

local function Dropdown(key, label, tooltip, choices)
	return { type = "dropdown", key = key, label = label, tooltip = tooltip, choices = choices }
end

local function Button(label, text, tooltip, onClick)
	return { type = "button", label = label, text = text, tooltip = tooltip, onClick = onClick }
end

--- Move: the window goes so the frames can be seen, and they unlock.
function Pages.MoveFrames()
	ns.Window.Close()
	if not ns.Mover.IsUnlocked() then
		ns.Mover.Toggle()
	end
end
local MoveFrames = Pages.MoveFrames

local function Move(tooltip)
	return Button(L.OPTION_MOVE, L.BUTTON_MOVE, tooltip or L.MOVE_FRAMES_TOOLTIP, MoveFrames)
end

local function Reset(tooltip, reset, said)
	local item = Button(L.OPTION_RESET, L.BUTTON_RESET, tooltip, function()
		reset()
		ns.Print(said)
	end)
	item.reset = reset
	return item
end

local function Test(tooltip, test)
	return Button(L.OPTION_TEST, L.BUTTON_TEST, tooltip, test)
end

-- A sound: none, then those Alerts > Messages offers; a pick is heard.
local function Sound(key, label, tooltip)
	local item = Dropdown(key, label, tooltip, function()
		local choices = { { "none", L.SOUND_NONE } }
		for _, choice in ipairs(ns.Sounds.Choices()) do
			choices[#choices + 1] = { choice.key, choice.name }
		end
		return choices
	end)
	item.set = function(value)
		ns.Set(key, value)
		ns.Sounds.Play(value)
	end
	return item
end

-- Opens tab `tab` of page `page`.
local function OpenTab(page, tab)
	return function()
		ns.Window.Open(page, tab)
	end
end

------------------------------------------------------------------------------
-- The pages

local function General()
	local font = Dropdown("font", L.OPTION_FONT, L.OPTION_FONT_TOOLTIP, ns.Fonts.Choices)
	-- Picking a font shows it straight away, in everything /grey test shows.
	font.set = function(value)
		local before = ns.Get("font")
		ns.Set("font", value)
		if ns.Get("font") ~= before then
			ns.Commands.Test()
		end
	end
	local items = { Header(L.HEADER_FONT), font }
	if ns.MinimapButton then -- its file loads after a restart when an update added it mid-session
		items[#items + 1] = Header(L.MINIMAP_BUTTON_HEADER)
		items[#items + 1] = Toggle("minimapButton", L.OPTION_MINIMAP_BUTTON, L.OPTION_MINIMAP_BUTTON_TOOLTIP)
	end
	if ns.Version then -- as the minimap button's
		items[#items + 1] = Header(L.VERSION_HEADER)
		items[#items + 1] = Toggle("versionWarning", L.OPTION_VERSION_WARNING, L.OPTION_VERSION_WARNING_TOOLTIP)
	end
	return items
end

local function Alerts()
	return {
		Header(L.HEADER_TIMING),
		Slider("hold", L.OPTION_HOLD, L.OPTION_HOLD_TOOLTIP, Seconds),
		Slider("fade", L.OPTION_FADE, L.OPTION_FADE_TOOLTIP, Seconds),
		Header(L.HEADER_LOOK),
		Slider("fontSize", L.OPTION_FONT_SIZE, L.OPTION_FONT_SIZE_TOOLTIP),
		Dropdown("outline", L.OPTION_OUTLINE, L.OPTION_OUTLINE_TOOLTIP, {
			{ "NONE", L.OUTLINE_NONE },
			{ "OUTLINE", L.OUTLINE_OUTLINE },
			{ "THICKOUTLINE", L.OUTLINE_THICKOUTLINE },
		}),
		Toggle("icons", L.OPTION_ICONS, L.OPTION_ICONS_TOOLTIP),
		Dropdown("grow", L.OPTION_GROW, L.OPTION_GROW_TOOLTIP, {
			{ "UP", L.GROW_UP },
			{ "DOWN", L.GROW_DOWN },
		}),
		Header(L.HEADER_POSITION),
		Move(L.OPTION_MOVE_TOOLTIP),
		Reset(L.OPTION_RESET_TOOLTIP, ns.Feed.ResetPosition, L.POSITION_RESET),
		Test(L.OPTION_TEST_TOOLTIP, ns.Feed.Test),
	}
end

local function PvP()
	return {
		Header(L.KILL_FEED),
		Toggle("killFeed", L.KILL_FEED_ENABLE, L.KILL_FEED_ENABLE_TOOLTIP),
		Move(),
		Reset(L.KILL_FEED_RESET_TOOLTIP, ns.KillFeed.ResetPosition, L.KILL_FEED_POSITION_RESET),
		Test(L.KILL_FEED_TEST_TOOLTIP, ns.KillFeed.Test),
	}
end

local function FlightPath()
	return {
		Header(L.HEADER_FLIGHT_MAP),
		Toggle("flightLabels", L.OPTION_FLIGHT_LABELS, L.OPTION_FLIGHT_LABELS_TOOLTIP),
		Slider("flightLabelSize", L.OPTION_FLIGHT_LABEL_SIZE, L.OPTION_FLIGHT_LABEL_SIZE_TOOLTIP),
		Button(
			L.OPTION_EDIT_LABELS,
			L.BUTTON_EDIT_LABELS,
			L.OPTION_EDIT_LABELS_TOOLTIP,
			OpenTab("flightPath", "labels")
		),
		Header(L.HEADER_DEPARTURES),
		Toggle("announceFlights", L.OPTION_ANNOUNCE_FLIGHTS, L.OPTION_ANNOUNCE_FLIGHTS_TOOLTIP),
	}
end

local function Waypoints()
	return {
		Header(L.SECTION_WAYPOINTS),
		Toggle("waypoints", L.OPTION_WAYPOINTS, L.OPTION_WAYPOINTS_TOOLTIP),
		Toggle("wayShiftClick", L.OPTION_WAY_SHIFT_CLICK, L.OPTION_WAY_SHIFT_CLICK_TOOLTIP),
		Toggle("wayCorpse", L.OPTION_WAY_CORPSE, L.OPTION_WAY_CORPSE_TOOLTIP),
		Move(),
		Reset(L.WAY_RESET_TOOLTIP, ns.WayArrow and ns.WayArrow.ResetPosition or function() end, L.WAY_POSITION_RESET),
	}
end

local function Quests()
	return {
		Header(L.SECTION_QUESTS),
		Toggle("questAccept", L.OPTION_QUEST_ACCEPT, L.OPTION_QUEST_ACCEPT_TOOLTIP),
		Toggle("questComplete", L.OPTION_QUEST_COMPLETE, L.OPTION_QUEST_COMPLETE_TOOLTIP),
		Toggle("questShare", L.OPTION_QUEST_SHARE, L.OPTION_QUEST_SHARE_TOOLTIP),
	}
end

local function XPBar()
	return {
		Header(L.SECTION_XP_BAR),
		Toggle("xpBar", L.OPTION_XP_BAR, L.OPTION_XP_BAR_TOOLTIP),
		Slider("xpBarWidth", L.OPTION_XP_BAR_WIDTH, L.OPTION_XP_BAR_WIDTH_TOOLTIP, Pixels),
		Move(),
		Reset(L.XP_BAR_RESET_TOOLTIP, ns.XPBar.ResetPosition, L.XP_BAR_POSITION_RESET),
	}
end

local function Dungeons()
	return {
		Header(L.HEADER_RESETS),
		Toggle("announceReset", L.OPTION_ANNOUNCE_RESET, L.OPTION_ANNOUNCE_RESET_TOOLTIP),
		Header(L.DJ_TRACKER_HEADER),
		Toggle("djTracker", L.OPTION_DJ_TRACKER, L.OPTION_DJ_TRACKER_TOOLTIP),
		Slider("djTrackerBg", L.OPTION_DJ_TRACKER_BG, L.OPTION_DJ_TRACKER_BG_TOOLTIP, Percent),
	}
end

local function Buffs()
	return {
		Header(L.HEADER_BUFF_COUNTER),
		Toggle("buffs", L.OPTION_BUFFS, L.OPTION_BUFFS_TOOLTIP),
		Toggle("buffsEverywhere", L.OPTION_BUFFS_EVERYWHERE, L.OPTION_BUFFS_EVERYWHERE_TOOLTIP),
		Button(L.OPTION_BUFF_PRESETS, L.BUTTON_BUFF_PRESETS, L.OPTION_BUFF_PRESETS_TOOLTIP, OpenTab("buffs", "lists")),
		Move(),
		Reset(L.BUFFS_RESET_TOOLTIP, ns.Buffs.ResetPosition, L.BUFFS_POSITION_RESET),
	}
end

-- Opens the BiS Tracker (Bis/Window.lua) instead of the settings.
local function OpenBis()
	if ns.BisWindow then
		ns.Window.Close()
		ns.BisWindow.Show()
	else
		ns.Print(L.RESTART_NEEDED)
	end
end

-- `fn(board, ...)` with the loot council's window (LootCouncil/Board.lua), or, when its file didn't load (an
-- update installed while the game ran), the line saying to restart the game.
local function WithBoard(fn)
	return function(...)
		if ns.LootBoard then
			fn(ns.LootBoard, ...)
		else
			ns.Print(L.RESTART_NEEDED)
		end
	end
end

-- The boss loot reminder's rows; none until a restart when an update added its file while the game ran.
local function BossLoot()
	if not ns.BossLoot then
		return {}
	end
	return {
		Header(L.BOSS_LOOT),
		Toggle("bossLoot", L.OPTION_BOSS_LOOT, L.OPTION_BOSS_LOOT_TOOLTIP),
		Sound("bossLootSound", L.OPTION_BOSS_LOOT_SOUND, L.OPTION_BOSS_LOOT_SOUND_TOOLTIP),
		Move(),
		Reset(L.BOSS_LOOT_RESET_TOOLTIP, ns.BossLoot.ResetPosition, L.BOSS_LOOT_POSITION_RESET),
		Test(L.BOSS_LOOT_TEST_TOOLTIP, ns.BossLoot.Test),
	}
end

local function Loot()
	local rows = BossLoot()
	for _, row in ipairs({
		Header(L.LOOT_ROLLS),
		Toggle("lootRolls", L.OPTION_LOOT_ROLLS, L.OPTION_LOOT_ROLLS_TOOLTIP),
		Toggle("lootDetails", L.OPTION_LOOT_DETAILS, L.OPTION_LOOT_DETAILS_TOOLTIP),
		Toggle("lootHistoryButton", L.OPTION_LOOT_HISTORY_BUTTON, L.OPTION_LOOT_HISTORY_BUTTON_TOOLTIP),
		Dropdown("lootGrow", L.OPTION_LOOT_GROW, L.OPTION_LOOT_GROW_TOOLTIP, {
			{ "DOWN", L.LOOT_GROW_DOWN },
			{ "UP", L.LOOT_GROW_UP },
		}),
		Slider("lootTextSize", L.OPTION_LOOT_TEXT_SIZE, L.OPTION_LOOT_TEXT_SIZE_TOOLTIP),
		Slider("lootWidth", L.OPTION_LOOT_WIDTH, L.OPTION_LOOT_WIDTH_TOOLTIP, Pixels),
		Slider("lootHide", L.OPTION_LOOT_HIDE, L.OPTION_LOOT_HIDE_TOOLTIP, WholeSeconds),
		Move(),
		Reset(L.LOOT_RESET_TOOLTIP, ns.LootRolls.ResetPosition, L.LOOT_POSITION_RESET),
		Test(L.LOOT_TEST_TOOLTIP, ns.LootRolls.Test),
		Header(L.LOOT_POPUP),
		Toggle("lootPrice", L.OPTION_LOOT_PRICE, L.OPTION_LOOT_PRICE_TOOLTIP),
		Header(L.LOOT_BINDS),
		Toggle("rememberBinds", L.OPTION_REMEMBER_BINDS, L.OPTION_REMEMBER_BINDS_TOOLTIP),
		Button(L.OPTION_FORGET_BINDS, L.BUTTON_FORGET_BINDS, L.OPTION_FORGET_BINDS_TOOLTIP, function()
			ns.Print(L.BINDS_FORGOTTEN:format(ns.BindConfirm.Forget()))
		end),
		Header(L.LOOT_COUNCIL),
		Toggle("lootCouncil", L.OPTION_LC_POPUPS, L.OPTION_LC_POPUPS_TOOLTIP),
		Toggle("lootCouncilRun", L.OPTION_LC_RUN, L.OPTION_LC_RUN_TOOLTIP),
		Toggle("lootCouncilAnnounce", L.OPTION_LC_ANNOUNCE, L.OPTION_LC_ANNOUNCE_TOOLTIP),
		Toggle("lootCouncilMasterWarn", L.OPTION_LC_MASTER_WARN, L.OPTION_LC_MASTER_WARN_TOOLTIP),
		Button(
			L.OPTION_LC_COUNCIL,
			L.BUTTON_LC_COUNCIL,
			L.OPTION_LC_COUNCIL_TOOLTIP,
			WithBoard(function(board, button)
				board.CouncilMenu(button)
			end)
		),
		Button(
			L.OPTION_LC_OPEN,
			L.BUTTON_LC_OPEN,
			L.OPTION_LC_OPEN_TOOLTIP,
			WithBoard(function(board)
				ns.Window.Close()
				board.Open()
			end)
		),
		Button(
			L.OPTION_TEST,
			L.BUTTON_LC_TEST,
			L.LC_TEST_TOOLTIP,
			WithBoard(function(board)
				ns.Window.Close()
				board.Test()
			end)
		),
		Header(L.BIS_TITLE),
		Button(L.OPTION_BIS_OPEN, L.BUTTON_BIS_OPEN, L.OPTION_BIS_OPEN_TOOLTIP, OpenBis),
	}) do
		rows[#rows + 1] = row
	end
	return rows
end

local function Mail()
	return {
		Header(L.MAIL_HINT_TITLE),
		Toggle("mailSkipPlayers", L.OPTION_MAIL_SKIP_PLAYERS, L.OPTION_MAIL_SKIP_PLAYERS_TOOLTIP),
	}
end

local TIP_KINDS = {
	"tipItem",
	"tipSpell",
	"tipAura",
	"tipNPC",
	"tipQuest",
	"tipCurrency",
	"tipAchievement",
	"tipMount",
	"tipObject",
	"tipOther",
}

local function Tooltips()
	local items = {
		Header(L.HEADER_TOOLTIP_IDS),
		Toggle("tipIDs", L.OPTION_TIP_IDS, L.OPTION_TIP_IDS_TOOLTIP),
		Header(L.TIP_KINDS),
	}
	for _, key in ipairs(TIP_KINDS) do
		local text = L.TIP_KIND_OPTIONS[key]
		items[#items + 1] = Check(key, text[1], text[2])
	end
	return items
end

local function Guild()
	return {
		Header(L.HEADER_GUILD_ROSTER),
		Toggle("guildSearch", L.OPTION_GUILD_SEARCH, L.OPTION_GUILD_SEARCH_TOOLTIP),
		Header(L.HEADER_GUILD_LOG),
		Toggle("guildLog", L.OPTION_GUILD_LOG, L.OPTION_GUILD_LOG_TOOLTIP),
		Toggle("guildLogLogin", L.OPTION_GUILD_LOG_LOGIN, L.OPTION_GUILD_LOG_LOGIN_TOOLTIP),
		Button(
			L.OPTION_GUILD_LOG_VIEW,
			L.BUTTON_GUILD_LOG_VIEW,
			L.OPTION_GUILD_LOG_VIEW_TOOLTIP,
			ns.GuildLogWindow.Show
		),
	}
end

local function Misc()
	return {
		Header(L.HEADER_ERRORS),
		Toggle("muteErrors", L.OPTION_MUTE_ERRORS, L.OPTION_MUTE_ERRORS_TOOLTIP),
		Header(L.SIT_HEADER),
		Toggle("sitButton", L.OPTION_SIT_BUTTON, L.OPTION_SIT_BUTTON_TOOLTIP),
		Move(),
		Reset(L.SIT_RESET_TOOLTIP, ns.SitButton.ResetPosition, L.SIT_POSITION_RESET),
		Header(L.DAILY_RESET_HEADER),
		Toggle("dailyReset", L.OPTION_DAILY_RESET, L.OPTION_DAILY_RESET_TOOLTIP),
		Button(L.OPTION_DAILY_RESET_WHEN, L.BUTTON_DAILY_RESET_WHEN, L.DAILY_RESET_WHEN_TOOLTIP, function()
			ns.DailyReset.ShowNext()
		end),
	}
end

-- A page whose part didn't load (an update installed mid-session adds files only after a
-- restart) is left out.
local function Has(...)
	local parts = { ... }
	return function()
		for _, part in ipairs(parts) do
			if not ns[part] then
				return false
			end
		end
		return true
	end
end

local function Professions()
	return ns.Craft.Options.Rows()
end

-- "Off" at 0, else seconds.
local function Soon(value)
	if value == 0 then
		return L.TRINKET_SOON_OFF
	end
	return WholeSeconds(value)
end

-- The game's key bindings, open on its own window (the TimmyUI section has the trinket keys).
local function OpenBindings()
	local id = Settings and Settings.KEYBINDINGS_CATEGORY_ID
	if id and Settings.OpenToCategory and not InCombatLockdown() then
		ns.Window.Close()
		Settings.OpenToCategory(id)
	else
		ns.Print(L.TRINKET_BINDINGS_WHERE)
	end
end

local function Trinkets()
	local enable = Toggle("trinkets", L.OPTION_TRINKETS, L.OPTION_TRINKETS_TOOLTIP)
	-- Forever Trinket Menu does the same job: TimmyUI's stays off while it is loaded.
	enable.disabled = function()
		return ns.Trinkets.Standalone() and L.TRINKET_STANDALONE_SHORT or nil
	end
	local sound = Sound("trinketSound", L.OPTION_TRINKET_SOUND, L.OPTION_TRINKET_SOUND_TOOLTIP)
	return {
		Header(L.HEADER_TRINKET_BAR),
		enable,
		Dropdown("trinketShow", L.OPTION_TRINKET_SHOW, L.OPTION_TRINKET_SHOW_TOOLTIP, {
			{ "ALWAYS", L.TRINKET_SHOW_ALWAYS },
			{ "COMBAT", L.TRINKET_SHOW_COMBAT },
			{ "NOCOMBAT", L.TRINKET_SHOW_NOCOMBAT },
		}),
		Dropdown("trinketLayout", L.OPTION_TRINKET_LAYOUT, L.OPTION_TRINKET_LAYOUT_TOOLTIP, {
			{ "HORIZONTAL", L.TRINKET_HORIZONTAL },
			{ "VERTICAL", L.TRINKET_VERTICAL },
		}),
		Slider("trinketScale", L.OPTION_TRINKET_SCALE, L.OPTION_TRINKET_SCALE_TOOLTIP, Percent),
		Slider("trinketAlpha", L.OPTION_TRINKET_ALPHA, L.OPTION_TRINKET_ALPHA_TOOLTIP, Percent),
		Slider("trinketCombatAlpha", L.OPTION_TRINKET_COMBAT_ALPHA, L.OPTION_TRINKET_COMBAT_ALPHA_TOOLTIP, Percent),
		Slider("trinketGap", L.OPTION_TRINKET_GAP, L.OPTION_TRINKET_GAP_TOOLTIP, Pixels),
		Toggle("trinketBackground", L.OPTION_TRINKET_BACKGROUND, L.OPTION_TRINKET_BACKGROUND_TOOLTIP),
		Toggle("trinketNumbers", L.OPTION_TRINKET_NUMBERS, L.OPTION_TRINKET_NUMBERS_TOOLTIP),
		Toggle("trinketKeys", L.OPTION_TRINKET_KEYS, L.OPTION_TRINKET_KEYS_TOOLTIP),
		Toggle("trinketLocked", L.OPTION_TRINKET_LOCKED, L.OPTION_TRINKET_LOCKED_TOOLTIP),
		Button(L.OPTION_TRINKET_BINDINGS, L.BUTTON_TRINKET_BINDINGS, L.OPTION_TRINKET_BINDINGS_TOOLTIP, OpenBindings),
		Move(),
		Reset(L.TRINKET_RESET_TOOLTIP, ns.TrinketBar.ResetPosition, L.TRINKET_POSITION_RESET),
		Header(L.HEADER_TRINKET_LIST),
		Dropdown("trinketOpen", L.OPTION_TRINKET_OPEN, L.OPTION_TRINKET_OPEN_TOOLTIP, {
			{ "HOVER", L.TRINKET_OPEN_HOVER },
			{ "SHIFT", L.TRINKET_OPEN_SHIFT },
			{ "CLICK", L.TRINKET_OPEN_CLICK },
		}),
		Dropdown("trinketSide", L.OPTION_TRINKET_SIDE, L.OPTION_TRINKET_SIDE_TOOLTIP, {
			{ "AUTO", L.TRINKET_SIDE_AUTO },
			{ "UP", L.TRINKET_SIDE_UP },
			{ "DOWN", L.TRINKET_SIDE_DOWN },
			{ "LEFT", L.TRINKET_SIDE_LEFT },
			{ "RIGHT", L.TRINKET_SIDE_RIGHT },
		}),
		Slider("trinketColumns", L.OPTION_TRINKET_COLUMNS, L.OPTION_TRINKET_COLUMNS_TOOLTIP),
		Slider("trinketListScale", L.OPTION_TRINKET_LIST_SCALE, L.OPTION_TRINKET_LIST_SCALE_TOOLTIP, Percent),
		Dropdown("trinketTips", L.OPTION_TRINKET_TIPS, L.OPTION_TRINKET_TIPS_TOOLTIP, {
			{ "AUTO", L.TRINKET_TIPS_AUTO },
			{ "GAME", L.TRINKET_TIPS_GAME },
			{ "MOUSE", L.TRINKET_TIPS_MOUSE },
			{ "OFF", L.TRINKET_TIPS_OFF },
		}),
		Toggle("trinketHideWorn", L.OPTION_TRINKET_HIDE_WORN, L.OPTION_TRINKET_HIDE_WORN_TOOLTIP),
		Toggle("trinketKeepOrder", L.OPTION_TRINKET_KEEP_ORDER, L.OPTION_TRINKET_KEEP_ORDER_TOOLTIP),
		Toggle("trinketClassic", L.OPTION_TRINKET_CLASSIC, L.OPTION_TRINKET_CLASSIC_TOOLTIP),
		Toggle("trinketShiftHides", L.OPTION_TRINKET_SHIFT_HIDES, L.OPTION_TRINKET_SHIFT_HIDES_TOOLTIP),
		Header(L.HEADER_TRINKET_ALERTS),
		Toggle("trinketPulse", L.OPTION_TRINKET_PULSE, L.OPTION_TRINKET_PULSE_TOOLTIP),
		Toggle("trinketFlash", L.OPTION_TRINKET_FLASH, L.OPTION_TRINKET_FLASH_TOOLTIP),
		sound,
		Toggle("trinketChat", L.OPTION_TRINKET_CHAT, L.OPTION_TRINKET_CHAT_TOOLTIP),
		Slider("trinketSoon", L.OPTION_TRINKET_SOON, L.OPTION_TRINKET_SOON_TOOLTIP, Soon),
		Test(L.TRINKET_TEST_TOOLTIP, ns.TrinketAlerts.Test),
		Header(L.HEADER_TRINKET_ROTATION),
		Toggle("trinketWaitEffect", L.OPTION_TRINKET_WAIT_EFFECT, L.OPTION_TRINKET_WAIT_EFFECT_TOOLTIP),
		Slider("trinketDelay", L.OPTION_TRINKET_DELAY, L.OPTION_TRINKET_DELAY_TOOLTIP, WholeSeconds),
		Toggle("trinketStopOnSwap", L.OPTION_TRINKET_STOP_ON_SWAP, L.OPTION_TRINKET_STOP_ON_SWAP_TOOLTIP),
		Toggle("trinketHoldHand", L.OPTION_TRINKET_HOLD_HAND, L.OPTION_TRINKET_HOLD_HAND_TOOLTIP),
		Button(
			L.OPTION_TRINKET_ROTATION,
			L.BUTTON_TRINKET_ROTATION,
			L.OPTION_TRINKET_ROTATION_TOOLTIP,
			OpenTab("trinkets", "rotation")
		),
	}
end

-- Page `key`: name, description, rows (its settings), tabs (editors: { key, name, attach =
-- function(host) builds it in host }), canvas (the whole page is one editor), available.
Pages.LIST = {
	{ key = "general", name = L.SECTION_GENERAL, description = L.PAGE_GENERAL, rows = General },
	{
		key = "alerts",
		name = L.SECTION_ALERTS,
		description = L.PAGE_ALERTS,
		rows = Alerts,
		tabs = {
			{
				key = "messages",
				name = L.MESSAGES,
				attach = function(host)
					ns.MessagesPage.Attach(host)
				end,
			},
		},
	},
	{ key = "pvp", name = L.SECTION_PVP, description = L.PAGE_PVP, rows = PvP },
	{
		key = "trinkets",
		name = L.SECTION_TRINKETS,
		description = L.PAGE_TRINKETS,
		rows = Trinkets,
		available = Has("Trinkets", "TrinketBar", "TrinketAlerts", "TrinketRotationPage"),
		tabs = {
			{
				key = "rotation",
				name = L.TRINKET_ROTATION,
				attach = function(host)
					ns.TrinketRotationPage.Attach(host)
				end,
			},
		},
	},
	{
		key = "flightPath",
		name = L.SECTION_FLIGHT_PATH,
		description = L.PAGE_FLIGHT_PATH,
		rows = FlightPath,
		tabs = {
			{
				key = "labels",
				name = L.FLIGHT_LABELS,
				attach = function(host)
					ns.LabelsPage.Attach(host)
				end,
			},
		},
	},
	{ key = "waypoints", name = L.SECTION_WAYPOINTS, description = L.PAGE_WAYPOINTS, rows = Waypoints },
	{ key = "quests", name = L.SECTION_QUESTS, description = L.PAGE_QUESTS, rows = Quests },
	{
		key = "xpBar",
		name = L.SECTION_XP_BAR,
		description = L.PAGE_XP_BAR,
		rows = XPBar,
		available = Has("XPBar"),
	},
	{ key = "dungeons", name = L.SECTION_DUNGEONS, description = L.PAGE_DUNGEONS, rows = Dungeons },
	{
		key = "buffs",
		name = L.SECTION_BUFFS,
		description = L.PAGE_BUFFS,
		rows = Buffs,
		available = Has("Buffs", "BuffsPage"),
		tabs = {
			{
				key = "lists",
				name = L.BUFF_PRESETS,
				attach = function(host)
					ns.BuffsPage.Attach(host)
				end,
			},
		},
	},
	{ key = "loot", name = L.SECTION_LOOT, description = L.PAGE_LOOT, rows = Loot },
	{
		key = "guild",
		name = L.SECTION_GUILD,
		description = L.PAGE_GUILD,
		rows = Guild,
		available = Has("GuildLog", "GuildLogWindow", "GuildLogTab", "GuildRoster"),
	},
	{
		key = "professions",
		name = L.SECTION_PROFESSIONS,
		description = L.PAGE_PROFESSIONS,
		rows = Professions,
		available = function()
			return ns.Craft ~= nil and ns.Craft.Options ~= nil and ns.Craft.Options.Rows ~= nil
		end,
	},
	{ key = "mail", name = L.SECTION_MAIL, description = L.PAGE_MAIL, rows = Mail },
	{ key = "tooltips", name = L.SECTION_TOOLTIPS, description = L.PAGE_TOOLTIPS, rows = Tooltips },
	{ key = "misc", name = L.SECTION_MISC, description = L.PAGE_MISC, rows = Misc },
	{
		key = "performance",
		name = L.SECTION_PERFORMANCE,
		description = L.PAGE_PERFORMANCE,
		available = Has("Performance"),
		canvas = function(host)
			ns.Performance.Attach(host)
		end,
	},
	-- The sidebar's Profiles row (it is in no group).
	{
		key = "profiles",
		name = L.SECTION_PROFILES,
		description = L.PAGE_PROFILES,
		available = Has("ProfilesPage"),
		canvas = function(host)
			ns.ProfilesPage.Attach(host)
		end,
	},
}

-- The sidebar's groups, in order, with their pages.
Pages.GROUPS = {
	{ name = L.GROUP_ALERTS, pages = { "alerts", "pvp", "trinkets" } },
	{ name = L.GROUP_TRAVEL, pages = { "flightPath", "waypoints" } },
	{ name = L.GROUP_QUESTING, pages = { "quests", "xpBar" } },
	{ name = L.GROUP_DUNGEONS, pages = { "dungeons", "buffs", "loot" } },
	{ name = L.GROUP_SOCIAL, pages = { "guild" } },
	{ name = L.GROUP_ECONOMY, pages = { "professions", "mail" } },
	{ name = L.GROUP_INTERFACE, pages = { "general", "tooltips", "misc", "performance" } },
}

local byKey = {}
for _, page in ipairs(Pages.LIST) do
	byKey[page.key] = page
end

--- Page `key`, or the page named `key` ("Flight Path"), when it is there.
function Pages.Find(key)
	local page = byKey[key]
	if not page then
		for _, each in ipairs(Pages.LIST) do
			if each.name == key then
				page = each
			end
		end
	end
	if page and (not page.available or page.available()) then
		return page
	end
	return nil
end

--- The pages that are there, in the sidebar's order.
function Pages.Ordered()
	local list = {}
	for _, group in ipairs(Pages.GROUPS) do
		for _, key in ipairs(group.pages) do
			local page = Pages.Find(key)
			if page then
				list[#list + 1] = page
			end
		end
	end
	return list
end
