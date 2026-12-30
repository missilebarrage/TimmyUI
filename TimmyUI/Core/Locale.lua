local _, ns = ...

-- English text. Other languages can override these keys later.
local L = {}
ns.L = L

L.TITLE = "Grey Tools"

-- Sections (option pages)
L.SECTION_GENERAL = "General"
L.SECTION_ALERTS = "Alerts"
L.SECTION_PVP = "PvP"
L.SECTION_FLIGHT_PATH = "Flight Path"
L.SECTION_MISC = "Misc"
L.SECTION_TOOLTIPS = "Tooltips"
L.SECTION_QUESTS = "Quests"
L.SECTION_XP_BAR = "XP Bar"
L.SECTION_DUNGEONS = "Dungeons"
L.SECTION_BUFFS = "Buffs"
L.SECTION_WAYPOINTS = "Waypoints"
L.SECTION_LOOT = "Loot"
L.SECTION_MAIL = "Mail"
L.SECTION_PERFORMANCE = "Performance"
L.SECTION_PROFESSIONS = "Professions"
L.SECTION_TRINKETS = "Trinkets"
L.SECTION_GUILD = "Guild"

-- The settings window (Settings/Window.lua): the sidebar's groups, the pages' section titles
-- and a line about each page.
L.WINDOW_SETUP = "Setup Wizard"
L.WINDOW_MOVE = "Move Frames"
L.WINDOW_VERSION = "Version %s"
L.TAB_SETTINGS = "Settings"
L.BUTTON_RELOAD = "Reload UI"
L.BUTTON_DEFAULTS = "Defaults"
L.DEFAULTS_TITLE = "%s: back to its defaults?"
L.DEFAULTS_TEXT = "Every setting in this section goes back to its default."
L.DEFAULTS_TEXT_POSITION = "Every setting in this section goes back to its default, and its frame to its usual spot."
L.BUTTON_CLOSE = "Close"
L.OPTIONS_STUB = "Grey Tools' settings have a window of their own. Open it here, or type /grey anytime."
L.BUTTON_OPEN_SETTINGS = "Open Grey Tools"
L.OPTIONS_CLOSED_FOR_COMBAT = "The settings closed for combat. /grey opens them again afterwards."
L.GROUP_ALERTS = "Alerts & Combat"
L.GROUP_TRAVEL = "Travel"
L.GROUP_QUESTING = "Questing"
L.GROUP_DUNGEONS = "Dungeons & Raids"
L.GROUP_SOCIAL = "Social"
L.GROUP_ECONOMY = "Economy"
L.GROUP_INTERFACE = "Interface"
L.HEADER_FONT = "Font"
L.HEADER_TIMING = "Timing"
L.HEADER_LOOK = "Look"
L.HEADER_POSITION = "Position"
L.HEADER_FLIGHT_MAP = "Flight Map"
L.HEADER_DEPARTURES = "Departures"
L.HEADER_RESETS = "Instance Resets"
L.HEADER_BUFF_COUNTER = "Buff Counter"
L.HEADER_ERRORS = "Errors"
L.HEADER_TOOLTIP_IDS = "Tooltip IDs"
L.PAGE_GENERAL = "Settings for all of Grey Tools."
L.PAGE_ALERTS = "Your messages in the middle of the screen."
L.PAGE_PVP = "A feed of your killing blows on other players."
L.PAGE_FLIGHT_PATH = "Labels on the flight master's map, and where you fly said in party chat."
L.PAGE_WAYPOINTS = "/way: a marker on the world map and an arrow that leads you there."
L.PAGE_QUESTS = "Quests accepted, handed in and shared for you."
L.PAGE_XP_BAR = "A bar of your experience: time played, XP per hour and the time to your next level."
L.PAGE_DUNGEONS = "Instance resets told to your group, and a modern look for DungeonJournal's Dungeon Tracker."
L.PAGE_BUFFS = "A counter of the buffs you could have in dungeons and raids, with your lists of consumables."
L.PAGE_LOOT =
	"A panel of your group's loot rolls, prices on roll popups, bind confirmations remembered, and a loot council."
L.PAGE_PROFESSIONS = "Recipe profits, reagent costs, auction prices and cooldowns."
L.PAGE_MAIL = "The inbox's Open All button."
L.PAGE_TRINKETS = "A bar for your two trinkets, with swaps, a rotation and ready alerts."
L.PAGE_TOOLTIPS = "The game's IDs at the bottom of tooltips."
L.PAGE_GUILD = "Search and filters on the guild roster, and a changelog of who joined and left."
L.PAGE_MISC = "Lua errors, a Sit button at campfires and the daily reset."
L.PAGE_PERFORMANCE = "How much memory each addon uses."
L.CANCEL = "Cancel"

-- Profiles (Core/Profiles.lua, Settings/ProfilesPage.lua)
L.SECTION_PROFILES = "Profiles"
L.WINDOW_PROFILES = "Profiles"
L.WINDOW_PROFILE = "Profile: %s"
L.PAGE_PROFILES = "Your settings saved by name: each character uses one, and several can share one."
L.PROFILES_THIS_CHARACTER = "This character"
L.PROFILES_USES = "%s uses"
L.PROFILES_USES_TOOLTIP = "Switching applies at once: every setting, frame and message follows."
L.PROFILES_IN_USE = "Profile in use"
L.PROFILES_NAME = "Name"
L.PROFILES_NEW = "New profile"
L.PROFILES_NEW_TOOLTIP =
	"Copies the profile in use for this character. Type a name above first, or it takes the character's."
L.PROFILES_COPY_FROM = "Copy from..."
L.PROFILES_COPY_FROM_TOOLTIP =
	"Another profile's settings, frame positions, messages and buff lists replace this one's."
L.PROFILES_RESET = "Reset"
L.PROFILES_RESET_TOOLTIP = "Back to the defaults: every feature off, the frames in their first places, no buff lists."
L.PROFILES_DELETE = "Delete"
L.PROFILES_DELETE_TOOLTIP = "Characters that use it go to the profile for new characters."
L.PROFILES_DELETE_DEFAULT = "New characters use this profile: pick another one for them first."
L.PROFILES_USED_BY = "Used by %s."
L.PROFILES_USED_BY_NONE = "No character uses it yet."
L.PROFILES_AND = "%s and %s"
L.PROFILES_NEW_CHARACTERS = "New characters"
L.PROFILES_NEW_CHARACTERS_USE = "New characters use"
L.PROFILES_NEW_CHARACTERS_TOOLTIP = "The profile of characters that haven't picked one."
L.PROFILES_CHARACTERS = "Other characters"
L.PROFILES_NO_CHARACTERS = "Your other characters show here once they have logged in."
L.PROFILES_FORGET = "Forget this character"
L.PROFILES_FORGET_TOOLTIP =
	"Off this list, and its pick gone: it uses the profile for new characters when it logs in again."
L.PROFILES_NAME_TAKEN = 'There is already a profile named "%s".'
L.PROFILES_NAME_EMPTY = "A profile needs a name."
L.PROFILES_COPY_TITLE = 'Copy from "%s"?'
L.PROFILES_COPY_TEXT =
	'The settings, frame positions, messages and buff lists of "%s" replace those of "%s". This can\'t be undone.'
L.PROFILES_COPY = "Copy"
L.PROFILES_RESET_TITLE = 'Reset "%s"?'
L.PROFILES_RESET_TEXT =
	"Every setting goes back to its default and this profile's buff lists are deleted. This can't be undone."
L.PROFILES_DELETE_TITLE = 'Delete "%s"?'
L.PROFILES_DELETE_TEXT = 'Characters that use it go to "%s". This can\'t be undone.'
L.PROFILE_NEW = "Profile"
L.PROFILE_LIST = "Profile: %s. Profiles: %s. /grey profile <name> switches."
L.PROFILE_SWITCHED = 'Now using profile "%s".'
L.PROFILE_MISSING = 'No profile named "%s".'
L.PROFILE_COMBAT = "Profiles switch after combat."

-- The setup wizard (Settings/Wizard.lua)
L.WIZARD_STEP = "STEP %d OF %d"
L.WIZARD_WELCOME_TITLE = "Welcome to Grey Tools"
L.WIZARD_WELCOME_SUBTITLE = "Pick the features you want. The rest stays off."
L.WIZARD_PICK_TITLE = "Pick your features"
L.WIZARD_PICK_SUBTITLE_1 = "Alerts, travel, questing and the interface."
L.WIZARD_PICK_SUBTITLE_2 = "Dungeons, raids, loot, your guild and professions."
L.WIZARD_DONE_TITLE = "Ready"
L.WIZARD_DONE_SUBTITLE = "Click Finish to switch on what you picked."
L.WIZARD_DONE_SOME = "On after Finish: %s."
L.WIZARD_DONE_NONE = "Nothing picked: Grey Tools stays out of your way until you switch something on in /grey."
L.WIZARD_COUNT = "%d / %d"
L.WIZARD_CHECK_ALL = "Check All"
L.WIZARD_UNCHECK_ALL = "Uncheck All"
L.WIZARD_BACK = "Back"
L.WIZARD_NEXT = "Next"
L.WIZARD_FINISH = "Finish"
L.WIZARD_SKIP = "Skip setup"
L.WIZARD_CANCEL = "Cancel"
L.WIZARD_FOOTNOTE = "You can change all of this later in /grey."
L.WIZARD_FINISHED = "%d features on. /grey opens the settings."
L.WIZARD_FINISHED_NONE = "Setup done: everything is off. /grey opens the settings."
L.WIZARD_SKIPPED = "Setup skipped. /grey setup brings it back; /grey opens the settings."
L.WIZARD_COMBAT_TOOLTIP = "+Combat and -Combat on screen as fights start and end."
-- Each feature: its name and a line about it.
L.WIZARD_FEATURES = {
	combat = { "Combat messages", "+Combat and -Combat as fights start and end." },
	killFeed = { "Kill feed", "Your killing blows on other players." },
	flightLabels = { "Flight path labels", "Short names on the flight map: WPL, STV, SW..." },
	announceFlights = { "Flight departures", "Where you fly and when you land, in party chat." },
	waypoints = { "Waypoints (/way)", "A map marker and an arrow that leads you there." },
	questAccept = { "Auto accept quests", "Quests from NPCs and party members, accepted." },
	questComplete = { "Auto complete quests", "Finished quests handed in; reward choices stay yours." },
	questShare = { "Auto share quests", "Quests you accept, shared with your party." },
	xpBar = { "XP bar", "Your XP, rested XP and time to the next level." },
	tipIDs = { "Tooltip IDs", "Item, spell, NPC and quest IDs on tooltips." },
	muteErrors = { "Mute Lua errors", "Lua errors and warnings kept off your screen." },
	sitButton = { "Sit button at campfires", "One click to sit by a campfire for its buffs." },
	dailyReset = { "Daily reset countdown", "Chat lines in the hour before the daily reset." },
	guildSearch = { "Roster search and filters", "Guild members by name, class, online or offline." },
	guildLog = { "Guild changelog", "Who joined or left your guild, also while you were offline." },
	minimapButton = { "Minimap button", "A button on the minimap that opens the settings." },
	announceReset = { "Reset announcements", "Instance resets told to your group." },
	djTracker = { "Dungeon Tracker style", "DungeonJournal's tracker in a modern, see-through look." },
	buffs = { "Buff counter", "The buffs you have of those you could, in dungeons." },
	bossLoot = { "Boss loot reminder", "Bosses you haven't looted, named until you have." },
	lootRolls = { "Loot roll panel", "Who rolled what on group loot, and who won." },
	lootPrice = { "Prices on roll popups", "What an item is worth, on the Need/Greed popup." },
	rememberBinds = { "Remember bind confirmations", "An item asks once before binding to you." },
	lootCouncilRun = {
		"Run a loot council",
		"As master looter: raiders answer BiS, Upgrade, OS or Pass; the council sees all.",
	},
	listOverlay = { "Recipe list with profits", "A compact recipe list with each craft's profit." },
	showCosts = { "Reagent costs", "What a recipe's reagents cost, on the recipe." },
	pricesTab = { "Prices tab", "Auction prices of your favorite items, with history." },
	cooldownsTab = { "Cooldowns tab", "Every character's profession cooldowns." },
	cooldownAlerts = { "Cooldown alerts", "A chat line when a profession cooldown is ready." },
	mailSkipPlayers = { "Open All skips players' mail", "Open All takes only mail the game sent." },
	trinkets = { "Trinket bar", "Your two trinkets: use, swap, queue and rotate them." },
}

-- Performance
L.PERF_SUMMARY = "%d addons loaded, %s in all"
L.PERF_SUMMARY_ONE = "1 addon loaded, %s in all"
L.PERF_ADDON = "Addon"
L.PERF_MEMORY = "Memory"
L.BUTTON_REFRESH = "Refresh"
L.MEMORY_MB = "%.1f MB"
L.MEMORY_KB = "%.0f KB"
L.NOT_LOADED = "Not loaded"

-- Flight Path
L.OPTION_FLIGHT_LABELS = "Show flight path labels"
L.OPTION_FLIGHT_LABELS_TOOLTIP = "Short names on the flight map, such as WPL, STV and SW. Where you are shows green."
L.OPTION_FLIGHT_LABEL_SIZE = "Flight label size"
L.OPTION_FLIGHT_LABEL_SIZE_TOOLTIP = "Text size of the flight path labels."
L.OPTION_EDIT_LABELS = "Your own labels"
L.BUTTON_EDIT_LABELS = "Customize"
L.OPTION_EDIT_LABELS_TOOLTIP =
	"Opens the Labels tab: the list of flight points, where you can give any of them your own label."
L.FLIGHT_LABELS = "Labels"
L.FLIGHT_LABELS_TITLE = "Flight Path Labels"
L.CONTINENT_EASTERN_KINGDOMS = "Eastern Kingdoms"
L.CONTINENT_KALIMDOR = "Kalimdor"
L.CONTINENT_OTHER = "Other"
L.BUTTON_RESET_LABELS = "Reset all labels"
L.OPTION_ANNOUNCE_FLIGHTS = "Announce flight departures"
L.OPTION_ANNOUNCE_FLIGHTS_TOOLTIP = "In a group, says in party chat where you're flying and when you'll land."
L.FLIGHT_DEPARTURE = "Flying to %s."
L.FLIGHT_DEPARTURE_ETA = "Flying to %s (~%s, ETA %s)."

-- Misc
L.OPTION_MUTE_ERRORS = "Mute Lua errors"
L.OPTION_MUTE_ERRORS_TOOLTIP =
	"Keeps Lua errors and AddOn blocked messages off your screen. BugGrabber still collects them."

-- Misc > Sit button
L.SIT = "Sit"
L.SIT_MOVER = "Sit button"
L.SIT_HEADER = "Campfires"
L.OPTION_SIT_BUTTON = "Sit button at campfires"
L.OPTION_SIT_BUTTON_TOOLTIP = "A Sit button at campfires, with a countdown to the camp's benefits while you sit."
L.SIT_RESET_TOOLTIP = "Puts the Sit button back under the middle of the screen."
L.SIT_POSITION_RESET = "Sit button position reset."
-- XP Bar (XP/XPBar.lua)
L.XP_MOVER = "XP bar"
L.OPTION_XP_BAR = "Show the XP bar"
L.OPTION_XP_BAR_TOOLTIP =
	"XP, done quests and rested XP on one bar, with play time and XP per hour. Hides the game's XP bar."
L.OPTION_XP_BAR_WIDTH = "Width"
L.OPTION_XP_BAR_WIDTH_TOOLTIP = "How wide the XP bar is."
L.XP_BAR_RESET_TOOLTIP = "Puts the XP bar back low under the middle of the screen."
L.XP_BAR_POSITION_RESET = "XP bar position reset."
L.XP_THIS_LEVEL = "This level:"
L.XP_SESSION = "Session:"
L.XP_LEVEL = "Level %d"
L.XP_VALUES = "%s / %s (%s)" -- your XP / the level's (what it still needs)
L.XP_PERCENT = "%.1f%%"
L.XP_PROJECTED = "%s (%s)" -- how far you are (where handing in the done quests would take you)
L.XP_LEVEL_UP_IN = "Level-up in:"
L.XP_RATE = "(%s XP/h)"
L.XP_QUESTS_DONE = "Quests done:"
L.XP_RESTED = "Rested:"
L.XP_QUESTS_READY = "Quests ready to turn in"
L.XP_QUEST_XP = "%s XP"
L.XP_QUESTS_TOTAL = "Total"
L.XP_QUESTS_SHARE = "%s (%s)" -- the quests' XP (as a share of the level)
L.XP_QUEST_UNKNOWN = "Quest %d"
L.XP_UNKNOWN = "--"
L.XP_MINUTES = "%dm"
L.XP_HOURS = "%dh %dm"
L.XP_DAYS = "%dd %dh"
L.XP_THOUSANDS = "%.1fK"
L.XP_MILLIONS = "%.1fM"

L.DAILY_RESET_HEADER = "Daily Reset"
L.OPTION_DAILY_RESET = "Daily reset countdown"
L.OPTION_DAILY_RESET_TOOLTIP = "Chat lines 1 hour, 30, 10, 5 and 1 minute before the daily reset."
L.OPTION_DAILY_RESET_WHEN = "Next reset"
L.BUTTON_DAILY_RESET_WHEN = "Show"
L.DAILY_RESET_WHEN_TOOLTIP = "Says in chat how long it is until the next daily reset, and at what time."
L.DAILY_RESET_HOUR = "Daily reset in 1 hour."
L.DAILY_RESET_MINUTES = "Daily reset in %d minutes."
L.DAILY_RESET_MINUTE = "Daily reset in 1 minute."
L.DAILY_RESET_NOW = "Daily reset now."
L.DAILY_RESET_NEXT = "Next daily reset in %s, at %s."
L.DAILY_RESET_HOURS_MINUTES = "%d h %d min"
L.DAILY_RESET_ONLY_MINUTES = "%d min"
L.DAILY_RESET_SECONDS = "%d s"
L.DAILY_RESET_UNKNOWN = "The game doesn't say when the daily reset is."

-- General > Minimap button
L.MINIMAP_BUTTON_HEADER = "Minimap"
L.OPTION_MINIMAP_BUTTON = "Minimap button"
L.OPTION_MINIMAP_BUTTON_TOOLTIP = "A button on the minimap: click to open these settings, drag to move."
L.MINIMAP_BUTTON_TITLE = L.TITLE
L.VERSION_HEADER = "Updates"
L.OPTION_VERSION_WARNING = "Newer version warning"
L.OPTION_VERSION_WARNING_TOOLTIP = "A chat line when someone in your guild or group has a newer Grey Tools."
L.VERSION_NEWER = "Grey Tools %s is out; you have %s. Update it on CurseForge."
L.VERSION_TITLE = "Grey Tools versions"
L.VERSION_ASKING = "Asking your group..."
L.VERSION_ANSWERED = "%d of %d answered"
L.VERSION_SOLO = "Not in a group"
L.VERSION_NOT_NOW = "Can't ask now (a boss fight?)"
L.VERSION_WAITING = "..."
L.VERSION_OLDER_HEAD = "Older"
L.VERSION_NEWEST_HEAD = "Up to date"
L.VERSION_TEST_HEAD = "Test builds"
L.VERSION_SILENT_HEAD = "No answer"
L.VERSION_ASK_AGAIN = "Ask again"
L.MINIMAP_BUTTON_CLICK = "Click to open the settings."
L.MINIMAP_BUTTON_DRAG = "Drag to move."

-- Guild: the roster's search and filters (Guild/Roster.lua), the changelog (Guild/Log.lua and
-- Guild/LogWindow.lua)
L.HEADER_GUILD_ROSTER = "Roster"
L.OPTION_GUILD_SEARCH = "Search and filters"
L.OPTION_GUILD_SEARCH_TOOLTIP = "On the guild roster: find members by name, class, online or offline."
L.GUILD_SEARCH_HINT = "Search members"
L.GUILD_SEARCH_NONE = "No members found."
L.GUILD_SEARCH_OFFLINE = "Only offline members match."
L.GUILD_SEARCH_COMBAT = "Not in combat."
L.GUILD_SEARCH_NO_ROW = "Clear the search and filters to click this member in the roster."
L.GUILD_SEARCH_LEVEL = "Level %s %s %s" -- 60 Gnome Mage
L.GUILD_SEARCH_NOTE = "Note: %s"
L.GUILD_FILTERS = "Filters"
L.GUILD_FILTER_ALL = "Everyone"
L.GUILD_FILTER_ONLINE = "Online"
L.GUILD_FILTER_OFFLINE = "Offline"
L.GUILD_FILTER_CLASSES = "%d classes"
L.GUILD_FILTER_CLEAR = "Clear"
L.HEADER_GUILD_LOG = "Changelog"
L.OPTION_GUILD_LOG = "Keep a changelog"
L.OPTION_GUILD_LOG_TOOLTIP = "A tab on the guild window: who joined and who left, also while you were offline."
L.OPTION_GUILD_LOG_LOGIN = "Show at login"
L.OPTION_GUILD_LOG_LOGIN_TOOLTIP = "Opens it at login when someone joined or left while you were away."
L.OPTION_GUILD_LOG_VIEW = "Full changelog"
L.BUTTON_GUILD_LOG_VIEW = "View"
L.OPTION_GUILD_LOG_VIEW_TOOLTIP = "Everyone who joined or left since you switched it on. Also: /grey guild."
L.GUILD_LOG_TAB = "Changelog"
L.GUILD_LOG_TAB_NEW = "%d new"
L.GUILD_LOG_SINCE = "Since %s" -- December 7
L.GUILD_LOG_TITLE = "Guild Changelog"
L.GUILD_LOG_NEW = "While you were away"
L.GUILD_LOG_AWAY = "While you were away, since %s" -- December 7, 11:10 PM
L.GUILD_LOG_TODAY = "Today"
L.GUILD_LOG_YESTERDAY = "Yesterday"
L.GUILD_LOG_ABOUT = "~%s" -- 3:00 PM
L.GUILD_LOG_JOINED = "joined"
L.GUILD_LOG_INVITED = "invited by %s"
L.GUILD_LOG_LEFT = "left"
L.GUILD_LOG_REMOVED = "removed by %s"
L.GUILD_LOG_LEVEL = "Level %d %s" -- 60 Mage
L.GUILD_LOG_NOTE = "Note: %s"
L.GUILD_LOG_BETWEEN = "Between %s and %s"
L.GUILD_LOG_NO_GUILD = "You're not in a guild."
L.GUILD_LOG_OFF = "The changelog is off: switch it on in /grey > Guild."
L.GUILD_LOG_WAITING = "Waiting for the guild roster..."
L.GUILD_LOG_EMPTY = "No one has joined or left since %s." -- December 7

-- Tooltips
L.OPTION_TIP_IDS = "Show IDs on tooltips"
L.OPTION_TIP_IDS_TOOLTIP =
	"Item, spell and other IDs at the bottom of tooltips. Left to the TooltipID addon when it's loaded."
L.TIP_KINDS = "Which IDs"
L.TIP_KIND_OPTIONS = {
	tipItem = { "Items", "Item ID on items, toys included." },
	tipSpell = { "Spells", "Spell ID on spells: the spellbook, action bars, pet actions." },
	tipAura = { "Buffs and debuffs", "Their spell ID: what the Alerts buff messages want." },
	tipNPC = {
		"NPCs",
		"NPC ID on creatures. Not in dungeons and raids, where the game hides it from addons.",
	},
	tipQuest = { "Quests", "Quest ID on quests." },
	tipCurrency = { "Currencies", "Currency ID on currencies." },
	tipAchievement = { "Achievements", "Achievement ID on achievements." },
	tipMount = { "Mounts", "Mount ID on mounts." },
	tipObject = { "Objects", "Object ID on things in the world you point at." },
	tipOther = { "Everything else", "Any other tooltip the game gives an ID, under its own name (Macro ID...)." },
}
L.TIP_ITEM = "Item ID"
L.TIP_SPELL = "Spell ID"
L.TIP_NPC = "NPC ID"
L.TIP_QUEST = "Quest ID"
L.TIP_CURRENCY = "Currency ID"
L.TIP_ACHIEVEMENT = "Achievement ID"
L.TIP_MOUNT = "Mount ID"
L.TIP_OBJECT = "Object ID"
L.TIP_OTHER = "%s ID"
L.TIP_OTHER_ADDON =
	"The TooltipID addon is loaded, so Grey Tools leaves tooltip IDs to it. Disable TooltipID to use Grey Tools' own (/grey > Tooltips)."

-- Quests
L.OPTION_QUEST_ACCEPT = "Auto accept quests"
L.OPTION_QUEST_ACCEPT_TOOLTIP = "Accepts quests from NPCs and party members. Hold Shift to choose yourself."
L.OPTION_QUEST_COMPLETE = "Auto complete quests"
L.OPTION_QUEST_COMPLETE_TOOLTIP =
	"Hands in finished quests, except ones with a reward choice or a cost. Hold Shift to skip."
L.OPTION_QUEST_SHARE = "Auto share quests"
L.OPTION_QUEST_SHARE_TOOLTIP = "Shares quests you accept with your party (not in raids)."

L.QUEST_SHARE_BLOCKED = "The game blocked quest sharing. Auto share is paused until you /reload."

-- Mail
L.OPTION_MAIL_SKIP_PLAYERS = "Open All skips mail from players"
L.OPTION_MAIL_SKIP_PLAYERS_TOOLTIP =
	"Open All takes only the game's mail (auction house, NPCs). Player mail stays for you."
L.MAIL_HINT_TITLE = "Open All"
L.MAIL_HINT = "Mail from players is left for you to open yourself (/grey > Mail)."
L.MAIL_LEFT = "Open All left %d mail from players unopened, for you to open yourself."

-- Waypoints
L.OPTION_WAYPOINTS = "Waypoints (/way)"
L.OPTION_WAYPOINTS_TOOLTIP =
	"/way 42.5 61.3 puts a marker on the map and an arrow on screen. Off while TomTom is loaded."
L.OPTION_WAY_SHIFT_CLICK = "Shift+click on the world map"
L.OPTION_WAY_SHIFT_CLICK_TOOLTIP = "Sets a waypoint where you Shift+click, named after the icon you click on."
L.WAY_QUESTIE_SHIFT =
	"Waypoint set. Questie also asks whether to hide the quest when you Shift+click its quest givers: Ctrl+click them for just the waypoint."
L.OPTION_WAY_CORPSE = "Lead to your corpse"
L.OPTION_WAY_CORPSE_TOOLTIP =
	"After you die, the arrow leads to your corpse. Your old waypoint comes back once you're alive."
L.WAY_CORPSE = "Your corpse"
L.WAY_MOVER = "Waypoint arrow"
L.WAY_RESET_TOOLTIP = "Puts the waypoint arrow back under the middle of the screen."
L.WAY_POSITION_RESET = "Waypoint arrow position reset."
L.WAY_USAGE = {
	"/way: a waypoint, with an arrow that leads you there.",
	"/way 42.5 61.3 [title]  (in your zone)",
	"/way Elwynn Forest 42.5 61.3 [title]  or  /way #1429 42.5 61.3 [title]",
	"/way clear  (or right-click the arrow)",
}
L.WAY_SET = "Waypoint: %s."
L.WAY_SET_DISTANCE = "Waypoint: %s, %s away."
L.WAY_CURRENT = "Waypoint: %s."
L.WAY_HERE = "You are at: %s"
L.WAY_CLEARED = "Waypoint removed."
L.WAY_NONE = "No waypoint to remove."
L.WAY_ARRIVED = "Arrived: %s."
L.WAY_NO_ZONE = 'No zone called "%s".'
L.WAY_WHICH_ZONE = '"%s" could be: %s. Type more of the name.'
L.WAY_NO_MAP = "No map #%d."
L.WAY_NO_PLAYER_MAP = "Your zone is unknown here: name the zone (/way Elwynn Forest 42.5 61.3)."
L.WAY_OFF = "Waypoints are off (/grey > Waypoints)."
L.WAY_OTHER_ADDON = "The TomTom addon is loaded, so /way is TomTom's; Grey Tools' waypoints stay off."
L.WAY_YARDS = "%s yd"
L.WAY_ELSEWHERE = "In %s"
L.WAY_ARROW_HINT = "Left-click: the world map. Right-click: remove the waypoint."

-- Dungeons
L.OPTION_ANNOUNCE_RESET = "Announce instance resets"
L.OPTION_ANNOUNCE_RESET_TOOLTIP = "When you reset instances in a group, tells party or raid chat what was reset."
L.RESET_INSIDE = "%s has been reset. Anyone still inside has to leave and come back in."
L.DJ_TRACKER_HEADER = "Dungeon Journal"
L.OPTION_DJ_TRACKER = "Modern Dungeon Tracker"
L.OPTION_DJ_TRACKER_TOOLTIP = "A flat, modern look for DungeonJournal's Dungeon Tracker. Needs DungeonJournal."
L.OPTION_DJ_TRACKER_BG = "Tracker background"
L.OPTION_DJ_TRACKER_BG_TOOLTIP = "How dark the tracker's background is."

-- Buffs
L.OPTION_BUFFS = "Show the buff counter"
L.OPTION_BUFFS_TOOLTIP = "Counts your buffs in dungeons and raids, such as 6/8. Click it for what's missing."
L.OPTION_BUFFS_EVERYWHERE = "Show it everywhere"
L.OPTION_BUFFS_EVERYWHERE_TOOLTIP = "Outside instances too, with the list in use. Right-click the counter to switch it."
L.OPTION_BUFF_PRESETS = "Lists"
L.BUTTON_BUFF_PRESETS = "Customize"
L.OPTION_BUFF_PRESETS_TOOLTIP = "Edit your buff lists. Each profile has its own."
L.BUFFS_RESET_TOOLTIP = "Puts the buff counter back left of the middle of the screen."
L.BUFFS_POSITION_RESET = "Buff counter position reset."
L.BUFFS_MOVER = "Buffs"
L.BUFFS_MOVER_INSTANCES = "Buffs (in dungeons and raids)"
L.BUFFS_TITLE = "Buffs"
L.BUFFS_NO_PRESET = "Class defaults"
L.BUFFS_PRESET_NAME = "New list"
L.BUFFS_MORE = "+%d"
L.BUFFS_YOU = "You"
L.BUFFS_SELF = "Self buffs"
L.BUFFS_ITEMS = "Items"
L.BUFFS_POTIONS = "Potions"
L.BUFFS_BAGS = "Bags"
L.BUFFS_BANKS = "Banks"
L.BUFFS_SHOP = "Shop"
L.BUFFS_SHOP_TIP = "Search the auction house for this list's items, in Auctionator."
L.BUFFS_SHOP_LOADING = "Some item names aren't loaded yet (%d): click Shop again in a moment."
L.BUFFS_SHOP_EMPTY = "This list has no items the auction house can sell."
L.BUFFS_SHOP_FAILED = "Auctionator couldn't start the search."
L.BUFFS_SHOW_BAGS = "Show in bags"
L.BUFFS_SHOW_BANKS = "Show in banks"
L.BUFFS_LOADING = "Loading..."
L.BUFFS_MAIN_HAND = "Main hand"
L.BUFFS_OFF_HAND = "Off hand"
L.BUFFS_ANY_ENHANCEMENT = "Weapon enhancement"
L.BUFFS_CLICK_USE = "Click to use it."
L.BUFFS_CLICK_APPLY = "Click to put it on your weapon."
L.BUFFS_CLICK_CAST = "Click to cast it on you."
L.BUFFS_CLICK_LOCKED = "Locked: click the padlock at the top to use items."
L.BUFFS_LOCKED = "Locked: clicking an item won't use it. Click to unlock."
L.BUFFS_UNLOCKED = "Unlocked: clicking an item uses it. Click to lock."
L.BUFFS_FROM = "From: %s"
L.BUFFS_HOURS = "%d h %d min"
L.BUFFS_MENU_TITLE = "List in use"
L.BUFFS_MENU_NONE = "None (class buffs only)"
L.BUFFS_MENU_EDIT = "Edit lists..."
-- Buffs > Lists (your own lists; the built-in ones, Templates.lua, are the presets)
L.BUFF_PRESETS = "Lists"
L.BUFF_PRESETS_TITLE = "Buff Lists"
L.BUFF_NEW = "New"
L.BUFF_NEW_EMPTY = "Empty list"
L.BUFF_NEW_PRESETS = "%s presets"
L.BUFF_NEW_OTHER = "Other classes"
L.BUFF_COPY = "Copy"
L.BUFF_DELETE = "Delete"
L.BUFF_DELETE_SURE = "Sure?"
L.BUFF_EXPORT = "Export"
L.BUFF_IMPORT = "Import"
L.BUFF_NAME = "Name"
L.BUFF_USE_ON = "This profile uses it in:"
L.BUFF_DUNGEONS = "Dungeons"
L.BUFF_RAIDS = "Raids"
L.BUFF_MARK_DUNGEONS = " (dungeons)"
L.BUFF_MARK_RAIDS = " (raids)"
L.BUFF_MARK_BOTH = " (dungeons, raids)"
L.BUFF_NO_PRESETS = "This profile has no lists yet. Click New, or Import one."
L.BUFF_PARTY = "Party buffs"
L.BUFF_DEFAULTS = "Defaults"
L.BUFF_DEFAULTS_TOOLTIP = "Back to your class's defaults for party buffs and blessings."
L.BUFF_PARTY_LABEL = "%s (%s)"
L.BUFF_BLESSINGS = "Paladin blessings"
L.BUFF_BLESSING_NAMES = { kings = "Kings", wisdom = "Wisdom", might = "Might" }
L.BUFF_ENTRIES = "Items and other buffs"
L.BUFF_KIND = "Kind"
L.BUFF_IDS = "IDs"
L.BUFF_COUNTS_AS = "Counts as"
L.BUFF_ANY_OF = "Any of"
L.BUFF_KIND_ITEM = "Item"
L.BUFF_KIND_SPELL = "Buff"
L.BUFF_KIND_WEAPON = "Weapon"
L.BUFF_ADD = "Add item"
L.BUFF_ADD_POTION = "Add potion"
L.BUFF_ANY_WELL_FED = "%s (any Well Fed)"
L.BUFF_STAND_IN = "%s (only without %s)"
L.BUFF_ANY_ENHANCEMENT = "Any oil or stone"
L.BUFF_NO_IDS = "Enter IDs"
L.BUFF_ENTRIES_FULL = "A list holds up to 40 entries."
L.BUFF_POTIONS_FULL = "A list holds up to 20 potions."
L.BUFF_FULL = "You have 50 lists: remove one first."
-- Export and import
L.BUFF_EXPORT_TITLE = "Export list"
L.BUFF_IMPORT_TITLE = "Import list"
L.BUFF_EXPORT_HELP = "Copy this text (Ctrl+C) and share it. Anyone with Grey Tools can import it."
L.BUFF_IMPORT_HELP = "Paste a list's export text here (Ctrl+V)."
L.BUFF_CLOSE = "Close"
L.BUFF_CANCEL = "Cancel"
L.BUFF_IMPORT_PREVIEW = '%s: %d entries, %d potions, %d party buff changes. Added as "%s".'
L.BUFF_IMPORTED = 'Imported buff list "%s".'
L.BUFF_IMPORT_REASONS = {
	EMPTY = "",
	TOO_LONG = "That text is too long to be a list.",
	NOT_OURS = "That isn't a Grey Tools buff list.",
	BROKEN = "That list text is damaged. Copy it again.",
	NEWER = "That list was made by a newer Grey Tools. Update Grey Tools first.",
	FULL = "You have 50 lists: remove one first.",
	UNSUPPORTED = "This game client can't read list text.",
}

-- Loot
L.BOSS_LOOT = "Boss Loot"
L.OPTION_BOSS_LOOT = "Boss loot reminder"
L.OPTION_BOSS_LOOT_TOOLTIP =
	"In dungeons and raids, bosses with loot left for you are named on screen until you take it."
L.OPTION_BOSS_LOOT_SOUND = "Sound"
L.OPTION_BOSS_LOOT_SOUND_TOOLTIP = "Plays when you move on without the loot, and when you leave the instance."
L.BOSS_LOOT_RESET_TOOLTIP = "Puts the reminder back high above the middle of the screen."
L.BOSS_LOOT_POSITION_RESET = "Boss loot reminder position reset."
L.BOSS_LOOT_TEST_TOOLTIP = "Shows two sample bosses, with the sound."
L.BOSS_LOOT_LINE = "|cffffd200Loot:|r %s"
L.BOSS_LOOT_ITEMS = "%s (%d left)" -- the boss, and how many items you left on it
L.BOSS_LOOT_BEHIND_LINE = "|cffff6060Left behind:|r %s"
L.BOSS_LOOT_BEHIND = "You left loot behind in %s: %s."
L.BOSS_LOOT_MORE = "+%d more"
L.BOSS_LOOT_HIDE = "Click to hide"
L.BOSS_LOOT_A_BOSS = "a boss" -- a fight the game gives no name
L.SAMPLE_BOSSES = { "Baron Rivendare", "Kathris the Haunted" }

L.LOOT_ROLLS = "Loot Rolls"
L.OPTION_LOOT_ROLLS = "Show loot rolls"
L.OPTION_LOOT_ROLLS_TOOLTIP =
	"A row per group loot roll with everyone's choices and the winner. Click a row for the rolls."
L.OPTION_LOOT_DETAILS = "Show all rolls"
L.OPTION_LOOT_DETAILS_TOOLTIP = "Every row shows who rolled what, without a click."
L.OPTION_LOOT_GROW = "Grow direction"
L.OPTION_LOOT_GROW_TOOLTIP = "Whether new rows go below the others (Down) or above them (Up)."
L.LOOT_GROW_DOWN = "Grows down"
L.OPTION_LOOT_TEXT_SIZE = "Text size"
L.OPTION_LOOT_TEXT_SIZE_TOOLTIP = "Size of the loot roll panel's text. Its rows and icons follow."
L.OPTION_LOOT_WIDTH = "Width"
L.OPTION_LOOT_WIDTH_TOOLTIP = "How wide the panel is. Wider shows more of long item names."
L.LOOT_GROW_UP = "Grows up"
L.OPTION_LOOT_HIDE = "Hide after (seconds)"
L.OPTION_LOOT_HIDE_TOOLTIP = "How long an item stays in the panel after its roll ends."
L.LOOT_RESET_TOOLTIP = "Puts the loot roll panel back right of the middle of the screen."
L.LOOT_TEST_TOOLTIP = "Shows two sample rolls in the panel, the second one open."
L.LOOT_POSITION_RESET = "Loot roll panel position reset."
L.LOOT_WAITING = "Waiting: %s"
L.LOOT_POPUP = "Roll Popup"
L.OPTION_LOOT_PRICE = "Show price"
L.OPTION_LOOT_PRICE_TOOLTIP = "The item's auction price on loot roll popups, or its vendor price when that's higher."
L.LOOT_PRICE_VENDOR = "(vendor)"
L.LOOT_BINDS = "Bind on Pickup"
L.OPTION_REMEMBER_BINDS = "Remember bind confirmations"
L.OPTION_REMEMBER_BINDS_TOOLTIP = "Once you confirm that an item binds to you, that item doesn't ask again."
L.OPTION_FORGET_BINDS = "Remembered items"
L.BUTTON_FORGET_BINDS = "Forget all"
L.OPTION_FORGET_BINDS_TOOLTIP = "Every item asks again before it binds to you."
L.BINDS_FORGOTTEN = "Forgot %d remembered items: they ask again before binding."
L.BIND_REMEMBERED = "%s won't ask again before binding to you (/grey > Loot > Forget all undoes this)."
L.BIND_FAILED =
	"The game didn't let Grey Tools confirm the loot for you (%s). Click Okay yourself; until your next /reload every item asks."
L.STATUS_BUFFS = "buff counter: %s"
L.BUFFS_STATUS_OFF = "off"
L.BUFFS_STATUS_OUTSIDE = "hidden outside dungeons and raids (Show it everywhere is off)"
L.BUFFS_STATUS_HIDDEN = "hidden while the game hides buffs (combat, a boss)"
L.BUFFS_STATUS_UNKNOWN = "hidden: buffs can't be read"
L.BUFFS_STATUS_SHOWN = "shown, %d/%d, list: %s"
L.BUFFS_STATUS_SECRET = "; %d of your buffs hidden from addons"
L.STATUS_BINDS = "bind confirmations: remember %s, %d items remembered; last prompt: %s"
L.BIND_STATUS_NONE = "none yet"
L.BIND_STATUS_ASKED = "%s, asked you"
L.BIND_STATUS_CONFIRMED = "%s, confirmed for you"
L.BIND_STATUS_FAILED = "%s, confirming failed: %s"
L.LOOT_HINT = "Click: who rolled what. Shift-drag: move the panel."
L.LOOT_HISTORY = "Loot rolls"
L.LOOT_HISTORY_COUNT = "%d items"
L.LOOT_DICE_HIDE = "Hide until the next dungeon or raid"
L.LOOT_HISTORY_ONE = "1 item"
L.LOOT_HISTORY_EMPTY = "No loot rolls in this instance yet."
L.LOOT_HISTORY_GOLD = "Gold earned"
L.LOOT_HISTORY_GOLD_EMPTY = "Nothing rolled since the reset."
L.LOOT_HISTORY_RESET = "Reset Gold earned"
L.LOOT_HISTORY_RESET_HINT = "Counts again from now: what was won until now stops counting. The rolls below stay."
L.LOOT_HISTORY_LOOT = "Loot"
L.LOOT_HISTORY_WON_NOTHING = "Won nothing yet."
L.LOOT_HISTORY_VALUE_HINT =
	"What each item is worth: the better of its auction price (Auctionator) and what a vendor pays; a vendor's only for items that can't be traded."
L.OPTION_LOOT_HISTORY_BUTTON = "History button"
L.OPTION_LOOT_HISTORY_BUTTON_TOOLTIP = "A dice button over the panel for this instance's loot history."
L.SAMPLE_LOOT_ITEM = "Cruel Barb"
L.SAMPLE_LOOT_ITEM_2 = "Cape of the Brotherhood"

-- Loot council
L.RESTART_NEEDED =
	"Grey Tools was updated while the game ran: restart the game (a /reload isn't enough) to load all of it."
L.LOOT_COUNCIL = "Loot Council"
L.OPTION_LC_POPUPS = "Loot council popups"
L.OPTION_LC_POPUPS_TOOLTIP =
	"BiS, Upgrade, OS or Pass on items when your raid's master looter runs a Grey Tools loot council."
L.OPTION_LC_RUN = "Run the loot council"
L.OPTION_LC_RUN_TOOLTIP = "As master looter, items you loot at or above the threshold go to the council."
L.OPTION_LC_ANNOUNCE = "Announce winners"
L.OPTION_LC_ANNOUNCE_TOOLTIP = "When you award an item, a raid warning says who won it."
L.OPTION_LC_MASTER_WARN = "Master loot warning"
L.OPTION_LC_MASTER_WARN_TOOLTIP =
	"Raid leader or assistant: a warning when master loot is off where the loot council runs."
L.OPTION_LC_COUNCIL = "Council members"
L.BUTTON_LC_COUNCIL = "Pick"
L.OPTION_LC_COUNCIL_TOOLTIP = "Who sees the answers and awards items. The raid leader or master looter picks them."
L.OPTION_LC_OPEN = "Windows"
L.BUTTON_LC_OPEN = "Open"
L.OPTION_LC_OPEN_TOOLTIP = "The Loot Council window, or your own items (/grey lc, /grey loot)."
L.BUTTON_LC_TEST = "Test session"
L.LC_TEST_TOOLTIP = "A sample session with made-up raiders, only on your screen."
L.WIZARD_LC_RUN_TOOLTIP = "Master loot raids: raiders answer BiS, Upgrade, OS or Pass; the council sees it all."
L.LC_TITLE = "Loot council"
L.LC_BOARD_TITLE = "Loot Council"
L.LC_BIS = "BiS"
L.LC_BIS_TIP = "Best in slot for your main spec."
L.LC_UPGRADE = "Upgrade"
L.LC_UPGRADE_TIP = "Better than what you wear there, for your main spec."
L.LC_NEED = "Need" -- the answer of versions 0.1.20 and older
L.LC_OS = "OS"
L.LC_OS_TIP = "Off-spec: you'd use it, but not for your main spec."
L.LC_PASS = "Pass"
L.LC_NOTE = "Note"
L.LC_AWARDED = "Awarded to %s"
L.LC_YOU = "you"
L.LC_TEST = "Test"
L.LC_NO_ITEMS = "No items yet."
L.LC_SUBMIT = "Submit"
L.LC_DONE = "Done"
L.LC_MASTER_OFF = "Master loot is off"
L.LC_MASTER_ASK = "Turn it on, with %s as master looter?"
L.LC_MASTER_TELL = "Only the raid leader, %s, can turn it on."
L.LC_MASTER_TELL_ANY = "Only the raid leader can turn it on."
L.LC_TURN_ON = "Turn on"
L.LC_NOT_NOW = "Not now"
L.LC_OK = "OK"
L.LC_MASTER_FAILED = "Couldn't turn on master loot: use the Loot Method menu on your portrait."
L.LC_PAGE = "%d / %d"
L.LC_BACK_TIP = "Earlier drops, with your answers."
L.LC_NEXT_TIP = "Later drops."
L.LC_NO_SESSION = "No loot council session."
L.LC_WON = "The loot council gave you %s."
L.LC_ANNOUNCE = "%s won %s"
L.LC_CORRECTION = "Correction: %s"
L.LC_TEST_SAYS = "Raid warning: %s"
L.LC_ASKING = "Asking %s..."
L.LC_NO_REPLY = "No answer from %s's Grey Tools yet, so the item isn't awarded. It may need an update."
L.LC_COUNCIL = "Council"
L.LC_COUNCIL_TIP = "Pick who sees the answers and awards items."
L.LC_COUNCIL_TITLE = "Loot council"
L.LC_COUNCIL_NOT_LEADER = "Only the raid leader or the master looter picks the loot council."
L.LC_ADD_BAGS = "Add from bags"
L.LC_ADD_BAGS_TIP = "Adds tradeable items from your bags that the list lacks."
L.LC_ADDED = "Added %d items from your bags."
L.LC_ADDED_ONE = "Added 1 item from your bags."
L.LC_ADDED_NONE = "No tradeable items in your bags to add."
L.LC_END = "End session"
L.LC_END_SURE = "Sure?"
L.LC_END_TIP = "Ends the session for the whole raid."
L.LC_SYNC = "Sync"
L.LC_SYNC_TIP = "Asks the master looter for every answer."
L.LC_SYNCING = "Asked the master looter for the answers."
L.LC_BIS_COUNT = "%d BiS"
L.LC_UPGRADE_COUNT = "%d Upgrade"
L.LC_NEED_COUNT = "%d Need"
L.LC_ALL_PLACES = "All instances"
L.LC_OTHER_PLACE = "Other"
L.LC_COUNT_OF = "%s (%d)"
L.LC_FILTER_TIP = "Show the items from one instance. Other: added from bags."
L.LC_OS_COUNT = "%d OS"
L.LC_REMOVED = "Removed"
L.LC_TRADED = "(traded)"
L.LC_COL_NAME = "Name"
L.LC_COL_ANSWER = "Answer"
L.LC_COL_ROLL = "Roll"
L.LC_COL_GEAR = "Equipped"
L.LC_COL_NOTE = "Note"
L.LC_NO_ANSWER = "No answer"
L.LC_AWARD = "Award"
L.LC_CLEAR_AWARD = "Clear award"
L.LC_CLICK_AWARD = "Click to award."
L.LC_CLICK_CLEAR = "Click to clear the award."
L.LC_LOG = "Log"
L.LC_LOG_TIP = "Who won what, in every session."
L.LC_LOG_TITLE = "Loot Council Log"
L.LC_LOG_SEARCH = "Search raiders, items, bosses, instances"
L.LC_LOG_EMPTY = "No items awarded yet."
L.LC_LOG_NOTHING = "Nothing found."
L.LC_LOG_ONE = "1 item"
L.LC_LOG_COUNT = "%d items"
L.LC_LOG_FOUND = "%d of %d"
L.LC_LOG_ROLLED = "%s, rolled %d"
L.LC_LOG_BY = "Awarded by %s"
L.LC_REMOVE = "Remove"
L.LC_PUT_BACK = "Put back"
L.LC_HOURS = "%dh %dm"
L.LC_MINUTES = "%dm"
L.LC_NOT_COUNCIL = "Only the loot council sees everyone's answers. Here are yours."
L.LC_TEST_STARTED = "Test session, only on your screen. /grey loot shows a raider's window."
L.LC_TEST_BUSY = "A loot council session is on: no test until it ends."
-- The BiS Tracker
L.BIS_TITLE = "BiS Tracker"
L.OPTION_BIS_OPEN = "Your best in slot list"
L.BUTTON_BIS_OPEN = "Open list"
L.OPTION_BIS_OPEN_TOOLTIP = "Every slot's best item and where it comes from (/grey bis)."
L.BIS_PICK = "Pick a list to start from"
L.BIS_LIST_NAME = "%s: %s"
L.BIS_CHOOSER_TIP = "Another list: one of the guides', or one of yours."
L.BIS_PROGRESS = "%d of %d"
L.BIS_HERE = "%d items from %s"
L.BIS_HERE_ONE = "%d item from %s"
L.BIS_EMPTY = "-"
L.BIS_SURE = "Sure?"
L.BIS_NEW = "New list"
L.BIS_NEW_TIP = "A list of your own to change, starting as a copy of this one."
L.BIS_RENAME = "Rename"
L.BIS_RENAME_TIP = "Give this list of yours another name."
L.BIS_DELETE = "Delete"
L.BIS_DELETE_TIP = "Deletes this list of yours."
L.BIS_NAME_BOX = "Name of your list"
L.BIS_YOUR_LISTS = "Your lists"
L.BIS_COPY_NAME = "%s %s"
L.BIS_EDITED = "%s, edited"
L.BIS_READ_ONLY = "A guide's list can't be changed: New list makes one of yours."
L.BIS_TOO_MANY = "You have 50 lists already: delete one first."
L.BIS_ITEM_ID = "Item ID or linked item"
L.BIS_BIS = "BiS"
L.BIS_BIS_TIP = "The slot's best item. Click it again to leave the slot empty."
L.BIS_ALT = "Alt"
L.BIS_ALT_TIP = "An alternative, shown under the slot's item."
L.BIS_NO_ITEM = "No item has that ID."
L.BIS_WRONG_SLOT = "That item goes elsewhere: %s."
L.BIS_NOT_WORN = "That item can't be worn."
L.BIS_TAGGED = "|cffffffff%s|r  ·  %s"
L.BIS_TOKEN = "Token: %s"
L.BIS_WORN = "You wear it."
L.BIS_IN_BAGS = "In your bags or bank."
L.BIS_UNKNOWN = "Source not known"
L.BIS_SEVERAL_BOSSES = "Several bosses"
L.BIS_TRASH = "Trash"
L.BIS_QUEST = "Quest: %s"
L.BIS_A_QUEST = "Quest"
L.BIS_QUESTLINE = "Legendary questline"
L.BIS_TIER_HALF = "Tier 0.5 quests"
L.BIS_PVP = "PvP vendor"
L.BIS_WORLD_DROP = "World drop"
L.BIS_RELIC = "Relic"
L.BIS_SLOTS = {
	[1] = "Head",
	[2] = "Neck",
	[3] = "Shoulders",
	[15] = "Back",
	[5] = "Chest",
	[9] = "Wrist",
	[10] = "Hands",
	[6] = "Waist",
	[7] = "Legs",
	[8] = "Feet",
	[11] = "Ring 1",
	[12] = "Ring 2",
	[13] = "Trinket 1",
	[14] = "Trinket 2",
	[16] = "Main Hand",
	[17] = "Off Hand",
	[18] = "Ranged",
}
L.LC_TEST_NOTES = {
	"BiS for me",
	"Big upgrade, second set piece",
	"Offspec, but would use it",
	"Small upgrade",
	"Need it for the 3-piece bonus",
}

-- Default messages
L.DEFAULT_COMBAT_START = "+Combat"
L.DEFAULT_COMBAT_END = "-Combat"
L.GAINED_FORMAT = "+%s"
L.EXPIRED_FORMAT = "-%s"
L.READY_FORMAT = "%s ready"
L.UNKNOWN_SPELL = "Spell %d"
L.UNKNOWN_ITEM = "Item %d"

-- Rule events
L.EVENT_combatStart = "Combat starts"
L.EVENT_combatEnd = "Combat ends"
L.EVENT_buffGained = "Buff gained"
L.EVENT_buffExpired = "Buff expired"
L.EVENT_cooldownReady = "Spell ready"
L.EVENT_itemReady = "Item ready"
L.EVENT_range = "Range"
L.DEFAULT_RANGE = "Out of range"
L.RANGE_FORMAT = "%s: %s" -- the message's text, how far too far
L.RANGE_YARDS = "%d yd"
L.RANGE_UNDER = "under %d yd"
L.RANGE_BETWEEN = "%d-%d yd"
L.RANGE_OVER = "%d+ yd"

-- General options
L.OPTION_FONT = "Font"
L.OPTION_FONT_TOOLTIP = "The font for all of Grey Tools' text. SharedMedia fonts are listed too."
L.FONT_DEFAULT = "Game default"
L.FONT_ELLESMERE = "EllesmereUI font"
L.FONT_ELLESMERE_NAMED = "EllesmereUI font (%s)"
L.FONT_MISSING = "%s (not loaded)"
L.OPTION_HOLD = "Show for (seconds)"
L.OPTION_HOLD_TOOLTIP = "How long a message stays fully visible before it starts to fade."
L.OPTION_FADE = "Fade out (seconds)"
L.OPTION_FADE_TOOLTIP = "How long a message takes to fade away."
L.OPTION_FONT_SIZE = "Text size"
L.OPTION_FONT_SIZE_TOOLTIP = "Size of the message text. Spell icons follow it."
L.OPTION_OUTLINE = "Text outline"
L.OPTION_OUTLINE_TOOLTIP = "An outline keeps the text readable over the game world."
L.OUTLINE_NONE = "None"
L.OUTLINE_OUTLINE = "Thin"
L.OUTLINE_THICKOUTLINE = "Thick"
L.OPTION_ICONS = "Show icons"
L.OPTION_ICONS_TOOLTIP = "Shows the buff's, spell's or item's icon next to its message."
L.OPTION_GROW = "Layout"
L.OPTION_GROW_TOOLTIP = "Combat and buff-expired messages on one side of the center line, buff-gained on the other."
L.GROW_UP = "Combat above, gained buffs below"
L.GROW_DOWN = "Gained buffs above, combat below"
L.OPTION_MOVE = "Position"
L.BUTTON_MOVE = "Move"
L.OPTION_MOVE_TOOLTIP = "Shows the feed so you can drag it. Right-click it when you're done."
L.OPTION_RESET = "Reset position"
L.BUTTON_RESET = "Reset"
L.OPTION_RESET_TOOLTIP = "Puts the feed back under the middle of the screen."
L.OPTION_TEST = "Preview"
L.BUTTON_TEST = "Test"
L.OPTION_TEST_TOOLTIP = "Shows a sample of every enabled message where it would appear."

-- Kill Feed page
L.KILL_FEED = "Kill Feed"
L.KILL_FEED_ENABLE = "Show kill feed"
L.KILL_FEED_ENABLE_TOOLTIP = "Your killing blows on other players, your pet's included, in a feed of their own."
L.MOVE_FRAMES_TOOLTIP = "Shows Grey Tools' frames so you can drag them. Right-click one when you're done."
L.KILL_FEED_RESET_TOOLTIP = "Puts the kill feed back above the middle of the screen."
L.KILL_FEED_TEST_TOOLTIP = "Shows two sample kills in the kill feed."
L.KILL_FEED_POSITION_RESET = "Kill feed position reset."
L.SAMPLE_KILLS = { { "Grakkar", "WARRIOR" }, { "Velyndra", "PRIEST" } }

-- Messages page
L.MESSAGES = "Messages"
L.ADD_MESSAGE = "Add message"
L.EVENT = "When"
L.IDS = "Spell/item IDs"
L.SPELL_IDS = "Spell IDs"
L.ITEM_IDS = "Item IDs"
L.MESSAGE = "Message"
L.MESSAGE_DEFAULT = "Default: %s"
L.MOVE_UP = "Move up"
L.MOVE_DOWN = "Move down"
L.MOVE_HELP = "Buffs gained in one fight show in this order."
L.COLOR = "Color"
L.SOUND = "Sound"
L.SOUND_NONE = "None"
L.SOUND_HELP = "Plays when the message shows, in combat too."
L.SOUND_HELP_BUFF = "Plays when the buff lands or leaves, in combat too."
-- The game's own sounds (Alerts/Sounds.lua).
L.SOUND_MAP_PING = "Map Ping"
L.SOUND_QUEST_COMPLETE = "Quest Complete"
L.SOUND_QUEST_UPDATE = "Quest Update"
L.SOUND_BELL_ALLIANCE = "Bell (Alliance)"
L.SOUND_BELL_HORDE = "Bell (Horde)"
L.SOUND_BOAT_BELL = "Boat Bell"
L.SOUND_CHIME = "Chime"
L.SOUND_HUM = "Hum"
L.SOUND_WAR_DRUMS = "War Drums"
L.COLOR_HELP = "Click to pick a color. Right-click to go back to the default color."
L.UNKNOWN_IDS = "Unknown spell ID: %s"
L.UNKNOWN_ITEM_IDS = "Unknown item ID: %s"
L.NO_SPELLS = "Enter spell IDs, separated by commas."
L.NO_ITEMS = "Enter item IDs, separated by commas."
L.EDIT_IN_COMBAT = "Changes to buff-gained messages apply when combat ends."

-- Mover
L.MOVER_LABEL = "Alerts"
L.MOVER_HINT = "Drag to move. Arrow keys nudge. Right-click to lock."
L.MOVER_HINT_EDIT_MODE = "Drag to move. Arrow keys nudge."
L.SAMPLE_GAINED = "+Power Infusion"
L.SAMPLE_EXPIRED = "-Arcane Intellect"

-- Chat
L.UNLOCKED = "Drag the blue frames to move them. Right-click one or type /grey lock when done."
L.LOCKED = "Frames locked."
L.POSITION_RESET = "Feed position reset."
L.HELP = {
	"/grey - open or close the settings",
	"/grey setup - pick the features you want",
	"/grey profile [name] - your profile, or switch to another",
	"/grey move - unlock the frames to move them (/grey lock locks them)",
	"/grey test - show samples in the feeds and the loot roll panel (those that are on)",
	"/grey guild - who joined and left your guild (its changelog)",
	"/grey lc - the Loot Council window, /grey loot - your own items: BiS, Upgrade, OS or Pass",
	"/grey lc log - who won what in every loot council session",
	"/grey lc test - a sample loot council session, only you see it",
	"/grey bis - your best in slot list, and where its items come from",
	"/grey version - which Grey Tools everyone in your group has",
	"/grey buffs - list your current buffs with their spell IDs",
	"/grey add gained|expired|ready <spell IDs> [message] - add a buff or spell-ready message",
	"/grey add item <item IDs> [message] - add an item-ready message",
	"/grey list - list your messages, /grey remove <number> - delete one",
	"/grey reset - move the feed back to its default spot",
	"/grey status - what the game lets the addon do right now",
	"/grey trinkets pause|resume [top|bottom] - pause or resume the trinket rotation (for macros)",
	"/grey trinkets load <queue> top|bottom - load a saved trinket queue, /grey trinkets test - a ready alert",
	"The old command, /timmy, still works.",
}
L.BUFFS_HEADER = "Your buffs (spell ID - name):"
L.BUFFS_NONE = "You have no buffs."
L.BUFFS_SECRET = "Buff details are hidden during combat. Try again after combat."
L.LIST_HEADER = "Messages:"
L.LIST_ROW = "%d. %s%s: %s%s"
L.LIST_DISABLED = " (off)"
L.ADDED = "Added message %d: %s"
L.REMOVED = "Removed message %d."
L.BAD_INDEX = "No message number %s. Type /grey list to see them."
L.ADD_USAGE = "Usage: /grey add gained|expired|ready <spell IDs> [message], or /grey add item <item IDs> [message]"
L.STATUS =
	"version %s; aura display %s; fade %s; aura data hidden now %s; buff-gained rows %d; changes waiting for combat to end %s; font %s"
L.FADE_AGE = "by buff age"
L.FADE_ANIMATION = "animation"
L.FADE_REFUSED = "refused by the game"
L.YES = "yes"
L.NO = "no"
L.OPTIONS_IN_COMBAT = "The settings open after combat."
L.MOVE_NOTHING = "Nothing to move: the frames that move belong to features that are off. Switch one on in /grey first."

-- Trinkets (Trinkets/*.lua): Forever Trinket Menu's core
L.TRINKET_TOP = "Top trinket"
L.TRINKET_BOTTOM = "Bottom trinket"
L.TRINKET_SLOT_TOP = "top trinket"
L.TRINKET_SLOT_BOTTOM = "bottom trinket"
L.TRINKET_BOTH = "both trinkets"
L.TRINKET_ITEM_N = "Item %d"
L.TRINKET_MOVER = "Trinket bar"
L.TRINKET_BIND_TOP = "Use the top trinket"
L.TRINKET_BIND_BOTTOM = "Use the bottom trinket"
L.TRINKET_STANDALONE =
	"Forever Trinket Menu is enabled, so Grey Tools' trinket bar stays off: the two would fight over your trinkets. To use Grey Tools' bar, disable Forever Trinket Menu in the AddOns list and reload."
L.TRINKET_STANDALONE_SHORT = "Off while Forever Trinket Menu is enabled. Disable it in the AddOns list to use this."
L.TRINKET_USAGE =
	"Usage: /grey trinkets [pause|resume [top|bottom]], /grey trinkets load <queue> top|bottom, /grey trinkets test"
-- Swaps
L.TRINKET_WAIT_COMBAT = "%s goes on after combat. Right-click the slot to cancel."
L.TRINKET_WAIT_ALIVE = "%s goes on once you're alive again."
L.TRINKET_WAIT_CAST = "%s goes on after your cast."
L.TRINKET_WAIT_RETRY = "%s goes on in a moment."
L.TRINKET_SWAPPED = "Put on %s."
L.TRINKET_CANCELLED = "Cancelled the swap to %s."
L.TRINKET_CURSOR = "Put down what's on your cursor first."
L.TRINKET_REFUSED = "The game refused to put on %s. Trying again in a moment."
L.TRINKET_BIND_ASK = "%s binds to you when equipped: confirm it in the game's dialog."
L.TRINKET_BIND_SKIP = "%s would bind to you, so it isn't put on by itself. Put it on once yourself."
-- Rotation
L.TRINKET_ROTATION_SWAP = "Rotation: %s goes in the %s slot."
L.TRINKET_ROTATION_BIND = "Rotation: %s would bind to you, so it stays in your bags. Put it on once yourself."
L.TRINKET_ROTATION_OFF_HINT =
	"The rotation isn't running there: Alt+right-click the slot on the bar, or switch it on in /grey > Trinkets > Rotation."
L.TRINKET_QUEUE_ADDED = "%s is number %d in the %s rotation."
L.TRINKET_QUEUE_REMOVED = "%s left the %s rotation."
L.TRINKET_SLOT_ON = "The %s rotation is on."
L.TRINKET_SLOT_OFF = "The %s rotation is off."
L.TRINKET_SLOT_EMPTY = "The %s rotation has no trinkets yet: Alt+click trinkets in its list to add them."
L.TRINKET_PAUSED = "Rotation paused for the %s (until you resume it or reload)."
L.TRINKET_RESUMED = "Rotation resumed for the %s."
-- The bar
L.TRINKET_EMPTY = "%s: empty"
L.TRINKET_TIP_WAITING = "Waiting to put on: %s"
L.TRINKET_TIP_SLOT =
	"Right-click: list (or cancel a waiting swap). Alt+right-click: rotation on or off. Shift+drag: move."
L.TRINKET_TIP_HELD = "The rotation leaves this trinket on until you use it. Click the lock to let it go."
L.TRINKET_TIP_ROTATION_ON = "The rotation runs for this slot."
L.TRINKET_TIP_ROTATION_OFF = "The rotation is off for this slot."
L.TRINKET_LOCK = "Held until used"
L.TRINKET_LOCK_TIP =
	"The rotation leaves this trinket on until you use it. Click to give the slot back to the rotation."
-- The list
L.TRINKET_NONE = "No trinkets in your bags."
L.TRINKET_ALL_HIDDEN = "All hidden: hold Shift to see them."
L.TRINKET_WORN_IN = "Worn: %s"
L.TRINKET_HINT_EQUIP = "Click: put it on (%s)."
L.TRINKET_HINT_CLASSIC = "Left-click: top trinket. Right-click: bottom trinket."
L.TRINKET_HINT_QUEUE = "Alt+click: add it to the %s rotation."
L.TRINKET_HINT_QUEUED = "Number %d in the %s rotation. Alt+click: take it out."
L.TRINKET_HINT_HIDE = "Shift+click: hide it from the lists."
L.TRINKET_HINT_UNHIDE = "Hidden. Shift+click: show it again."
L.TRINKET_HIDDEN = "%s is hidden from your trinket lists (hold Shift over them to see it)."
L.TRINKET_SHOWN = "%s shows in your trinket lists again."
-- Alerts
L.TRINKET_READY = "%s is ready."
L.TRINKET_SOON = "%s is ready in %d s."
L.TRINKET_TEST_NAME = "Your trinket"
-- The settings page
L.TRINKET_ROTATION = "Rotation"
L.HEADER_TRINKET_BAR = "Trinket Bar"
L.HEADER_TRINKET_LIST = "Trinket List"
L.HEADER_TRINKET_ALERTS = "Ready Alerts"
L.HEADER_TRINKET_ROTATION = "Rotation"
L.OPTION_TRINKETS = "Show the trinket bar"
L.OPTION_TRINKETS_TOOLTIP = "Your two trinkets: click one to use it, point at it to swap. Shift+drag moves the bar."
L.OPTION_TRINKET_SHOW = "Show"
L.OPTION_TRINKET_SHOW_TOOLTIP = "When the bar shows: always, only in combat, or only out of combat."
L.TRINKET_SHOW_ALWAYS = "Always"
L.TRINKET_SHOW_COMBAT = "In combat"
L.TRINKET_SHOW_NOCOMBAT = "Out of combat"
L.OPTION_TRINKET_LAYOUT = "Layout"
L.OPTION_TRINKET_LAYOUT_TOOLTIP = "The two buttons side by side or one above the other."
L.TRINKET_HORIZONTAL = "Horizontal"
L.TRINKET_VERTICAL = "Vertical"
L.OPTION_TRINKET_SCALE = "Size"
L.OPTION_TRINKET_SCALE_TOOLTIP = "The bar's size. Changes made in combat apply when the fight ends."
L.OPTION_TRINKET_ALPHA = "Opacity"
L.OPTION_TRINKET_ALPHA_TOOLTIP = "The bar's opacity out of combat. It is fully shown while you point at it."
L.OPTION_TRINKET_COMBAT_ALPHA = "Opacity in combat"
L.OPTION_TRINKET_COMBAT_ALPHA_TOOLTIP = "The bar's opacity in combat. It is fully shown while you point at it."
L.OPTION_TRINKET_GAP = "Spacing"
L.OPTION_TRINKET_GAP_TOOLTIP = "The space between the two trinkets, in screen pixels. 0: they touch."
L.OPTION_TRINKET_BACKGROUND = "Background"
L.OPTION_TRINKET_BACKGROUND_TOOLTIP = "A dark panel behind the two buttons."
L.OPTION_TRINKET_NUMBERS = "Cooldown numbers"
L.OPTION_TRINKET_NUMBERS_TOOLTIP = "The time left on each trinket, written on it."
L.OPTION_TRINKET_KEYS = "Show keys"
L.OPTION_TRINKET_KEYS_TOOLTIP = "Each trinket's key on its button (Key Bindings > Grey Tools)."
L.OPTION_TRINKET_LOCKED = "Lock the bar"
L.OPTION_TRINKET_LOCKED_TOOLTIP = "Shift+drag no longer moves the bar. Move frames still does."
L.TRINKET_RESET_TOOLTIP = "Puts the trinket bar back below the middle of the screen."
L.TRINKET_POSITION_RESET = "Trinket bar position reset."
L.OPTION_TRINKET_BINDINGS = "Keys"
L.BUTTON_TRINKET_BINDINGS = "Key Bindings"
L.OPTION_TRINKET_BINDINGS_TOOLTIP = "Opens the game's key bindings: the Grey Tools section has a key for each trinket."
L.TRINKET_BINDINGS_WHERE = "Bind your trinket keys in Esc > Options > Keybindings > Grey Tools."
L.OPTION_TRINKET_OPEN = "Open the list"
L.OPTION_TRINKET_OPEN_TOOLTIP = "When a slot's list opens: on hover, on hover with Shift, or on right-click."
L.TRINKET_OPEN_HOVER = "On hover"
L.TRINKET_OPEN_SHIFT = "On hover with Shift"
L.TRINKET_OPEN_CLICK = "On right-click"
L.OPTION_TRINKET_SIDE = "Opens to the"
L.OPTION_TRINKET_SIDE_TOOLTIP = "Which side of the bar the list opens on. Auto: away from the screen's edge."
L.TRINKET_SIDE_AUTO = "Auto"
L.TRINKET_SIDE_UP = "Top"
L.TRINKET_SIDE_DOWN = "Bottom"
L.TRINKET_SIDE_LEFT = "Left"
L.TRINKET_SIDE_RIGHT = "Right"
L.OPTION_TRINKET_COLUMNS = "Columns"
L.OPTION_TRINKET_COLUMNS_TOOLTIP = "How many trinkets the list shows side by side."
L.OPTION_TRINKET_LIST_SCALE = "List size"
L.OPTION_TRINKET_LIST_SCALE_TOOLTIP = "The list's size, as a share of the bar's."
L.OPTION_TRINKET_TIPS = "Item tooltips"
L.OPTION_TRINKET_TIPS_TOOLTIP = "Where trinket tooltips show. Off by default, as they cover the list."
L.TRINKET_TIPS_AUTO = "Next to it"
L.TRINKET_TIPS_GAME = "Game's place"
L.TRINKET_TIPS_MOUSE = "At the mouse"
L.TRINKET_TIPS_OFF = "None"
L.OPTION_TRINKET_HIDE_WORN = "Hide worn trinkets"
L.OPTION_TRINKET_HIDE_WORN_TOOLTIP = "The list shows only the trinkets in your bags."
L.OPTION_TRINKET_KEEP_ORDER = "Keep places"
L.OPTION_TRINKET_KEEP_ORDER_TOOLTIP = "Trinkets keep their places in the list, so icons don't move under the mouse."
L.OPTION_TRINKET_CLASSIC = "Classic clicks"
L.OPTION_TRINKET_CLASSIC_TOOLTIP = "Left-click puts a trinket in the top slot, right-click in the bottom one."
L.OPTION_TRINKET_SHIFT_HIDES = "Shift+click hides"
L.OPTION_TRINKET_SHIFT_HIDES_TOOLTIP =
	"Shift+click hides a trinket instead of linking it. Hold Shift to see hidden ones."
L.OPTION_TRINKET_PULSE = "Icon in the middle"
L.OPTION_TRINKET_PULSE_TOOLTIP = "A ready trinket's icon shows in the middle of the screen for a moment."
L.OPTION_TRINKET_FLASH = "Flash the button"
L.OPTION_TRINKET_FLASH_TOOLTIP = "The ready trinket's button flashes on the bar."
L.OPTION_TRINKET_SOUND = "Sound"
L.OPTION_TRINKET_SOUND_TOOLTIP =
	"A sound as a trinket is ready, from the same list as your messages' sounds. Picking one plays it."
L.OPTION_TRINKET_CHAT = "Chat line"
L.OPTION_TRINKET_CHAT_TOOLTIP = "A line in chat as a trinket is ready (and with Ready soon, before)."
L.OPTION_TRINKET_SOON = "Ready soon"
L.OPTION_TRINKET_SOON_TOOLTIP = "A fainter icon (no sound) this many seconds before a trinket is ready. Off at 0."
L.TRINKET_SOON_OFF = "Off"
L.TRINKET_TEST_TOOLTIP = "Shows the ready alert for your top trinket, with what is switched on."
L.OPTION_TRINKET_WAIT_EFFECT = "Wait for the effect"
L.OPTION_TRINKET_WAIT_EFFECT_TOOLTIP = "A used trinket stays on while its effect lasts, up to 3 minutes."
L.OPTION_TRINKET_DELAY = "Delay after use"
L.OPTION_TRINKET_DELAY_TOOLTIP = "A used trinket stays on at least this long."
L.OPTION_TRINKET_STOP_ON_SWAP = "Stop on a swap by hand"
L.OPTION_TRINKET_STOP_ON_SWAP_TOOLTIP = "Putting on a trinket yourself stops that slot's rotation."
L.OPTION_TRINKET_HOLD_HAND = "Hold only what I put on"
L.OPTION_TRINKET_HOLD_HAND_TOOLTIP = "Only trinkets you put on yourself stay on until you use them."
L.OPTION_TRINKET_ROTATION = "Rotation lists"
L.BUTTON_TRINKET_ROTATION = "Edit Rotation"
L.OPTION_TRINKET_ROTATION_TOOLTIP = "Each slot's list of trinkets, best first, and your saved queues."
-- The Rotation tab
L.TRINKET_ROTATION_MINE = "Rotation for this character"
L.TRINKET_ROTATION_MINE_TIP = "Each character has its own lists. Swaps in combat wait for the fight to end."
L.TRINKET_SLOT_ROTATES = "Rotate this slot"
L.TRINKET_LIST_EMPTY = "No trinkets yet."
L.TRINKET_ADD = "Add a Trinket"
L.TRINKET_ADD_NONE = "No other trinkets"
L.TRINKET_PRIORITY = "Priority"
L.TRINKET_PRIORITY_TIP = "As soon as it's ready, it takes the place of a lower trinket even if that one is ready too."
L.TRINKET_KEEP = "Keep until used"
L.TRINKET_KEEP_TIP = "While you wear it, the rotation leaves the slot alone until you use it."
L.TRINKET_ITEM_DELAY = "Its own delay"
L.TRINKET_ITEM_DELAY_TIP = "Seconds it stays on after use (0-600), when longer than the general delay."
L.TRINKET_DELAY_UNIT = "s"
L.TRINKET_REMOVE = "Take it out of the list"
L.TRINKET_QUEUES = "Saved Queues"
L.TRINKET_QUEUE_PLACEHOLDER = "Queue name"
L.TRINKET_SAVE_TOP = "Save Top List"
L.TRINKET_SAVE_BOTTOM = "Save Bottom List"
L.TRINKET_QUEUES_NONE = "No saved queues. They're shared by all your characters (at most 10)."
L.TRINKET_QUEUE_ROW = "%s (%d)"
L.TRINKET_LOAD_TOP = "Load into Top"
L.TRINKET_LOAD_BOTTOM = "Load into Bottom"
L.TRINKET_QUEUE_DELETE = "Delete"
L.TRINKET_QUEUE_DELETE_TITLE = "Delete this queue?"
L.TRINKET_QUEUE_DELETE_TEXT = "The saved queue %s goes for all your characters. Lists already loaded stay."
L.TRINKET_QUEUE_SAVED = "Saved the queue %s (%d trinkets)."
L.TRINKET_QUEUE_FULL = "You have %d saved queues already: delete one first."
L.TRINKET_QUEUE_NAME = "Type a name for the queue first."
L.TRINKET_QUEUE_LOADED = "Loaded the queue %s into the %s rotation."
L.TRINKET_QUEUE_MISSING = "No saved queue named %s."
