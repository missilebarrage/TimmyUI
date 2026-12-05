local _, ns = ...

-- English text. Other languages can override these keys later.
local L = {}
ns.L = L

L.TITLE = "TimmyUI"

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
L.SECTION_GUILD = "Guild"
L.SECTION_TRINKETS = "Trinkets"

-- The settings window (Settings/Window.lua): the sidebar's groups, the pages' section titles
-- and a line about each page.
L.WINDOW_SETUP = "Setup Wizard"
L.WINDOW_MOVE = "Move Frames"
L.WINDOW_VERSION = "Version %s"
L.TAB_SETTINGS = "Settings"
L.BUTTON_RELOAD = "Reload UI"
L.BUTTON_CLOSE = "Close"
L.OPTIONS_STUB = "TimmyUI's settings have a window of their own. Open it here, or type /timmy anytime."
L.BUTTON_OPEN_SETTINGS = "Open TimmyUI"
L.OPTIONS_CLOSED_FOR_COMBAT = "The settings closed for combat. /timmy opens them again afterwards."
L.GROUP_ALERTS = "Alerts & Combat"
L.GROUP_TRAVEL = "Travel"
L.GROUP_QUESTING = "Questing"
L.GROUP_DUNGEONS = "Dungeons & Raids"
L.GROUP_ECONOMY = "Economy"
L.GROUP_SOCIAL = "Social"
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
L.HEADER_GUILD_INVITES = "Invites"
L.PAGE_GENERAL = "Settings for all of TimmyUI."
L.PAGE_ALERTS =
	"Your messages in the middle of the screen: combat starting and ending, buffs gained and lost, spells and items ready, casts out of range."
L.PAGE_PVP = "A feed of your killing blows on other players."
L.PAGE_FLIGHT_PATH = "Labels on the flight master's map, and where you fly said in party chat."
L.PAGE_WAYPOINTS = "/way: a marker on the world map and an arrow that leads you there."
L.PAGE_QUESTS = "Quests accepted, handed in and shared for you."
L.PAGE_XP_BAR = "A bar of your experience: time played, XP per hour and the time to your next level."
L.PAGE_DUNGEONS = "Instance resets told to your group, and a modern look for DungeonJournal's Dungeon Tracker."
L.PAGE_BUFFS = "A counter of the buffs you could have in dungeons and raids, with your lists of consumables."
L.PAGE_LOOT =
	"A panel of your group's loot rolls, prices on roll popups, bind confirmations remembered, and a loot filter that leaves the items you never want behind."
L.PAGE_PROFESSIONS =
	"The Professions window: a compact recipe list with profits, reagent costs, auction prices and cooldowns."
L.PAGE_MAIL = "The inbox's Open All button, and your auction sales on the minimap."
L.PAGE_GUILD = "Your guild: inviting players from chat."
L.PAGE_TRINKETS =
	"A bar with your two trinkets: click to use one, point at it to swap, swaps queued for after combat, a rotation and ready alerts."
L.PAGE_TOOLTIPS = "The game's IDs at the bottom of tooltips."
L.PAGE_MISC = "Lua errors, a Sit button at campfires and a countdown to the daily reset."
L.PAGE_PERFORMANCE = "How much memory each addon uses."
L.CANCEL = "Cancel"

-- Profiles (Core/Profiles.lua, Settings/ProfilesPage.lua)
L.SECTION_PROFILES = "Profiles"
L.WINDOW_PROFILES = "Profiles"
L.WINDOW_PROFILE = "Profile: %s"
L.PAGE_PROFILES = "Your settings saved by name: each character uses one, and several can share one."
L.PROFILES_HELP =
	"A profile holds every setting in this window, the frame positions, the alert messages and the Professions settings. Each character uses one; a character that hasn't picked one uses the profile for new characters. Flight path labels, buff lists, remembered binds, waypoints and saved prices belong to the whole account, the same on every character."
L.PROFILES_THIS_CHARACTER = "This character"
L.PROFILES_USES = "%s uses"
L.PROFILES_USES_TOOLTIP = "Switching applies at once: every setting, frame and message follows."
L.PROFILES_IN_USE = "Profile in use"
L.PROFILES_NAME = "Name"
L.PROFILES_NEW = "New profile"
L.PROFILES_NEW_TOOLTIP =
	"A copy of the profile in use, named after this character, which uses it from now on. Type another name in the box above."
L.PROFILES_COPY_FROM = "Copy from..."
L.PROFILES_COPY_FROM_TOOLTIP = "Another profile's settings, frame positions and messages replace this one's."
L.PROFILES_RESET = "Reset"
L.PROFILES_RESET_TOOLTIP = "Back to the defaults: every feature off, the frames in their first places."
L.PROFILES_DELETE = "Delete"
L.PROFILES_DELETE_TOOLTIP = "Characters that use it go to the profile for new characters."
L.PROFILES_DELETE_DEFAULT = "New characters use this profile: pick another one for them first."
L.PROFILES_USED_BY = "Used by %s."
L.PROFILES_USED_BY_NONE = "No character uses it yet."
L.PROFILES_AND = "%s and %s"
L.PROFILES_NEW_CHARACTERS = "New characters"
L.PROFILES_NEW_CHARACTERS_USE = "New characters use"
L.PROFILES_NEW_CHARACTERS_TOOLTIP =
	"The profile of a character that hasn't picked one: one you make, or one logging in with TimmyUI for the first time."
L.PROFILES_CHARACTERS = "Other characters"
L.PROFILES_NO_CHARACTERS = "Your other characters show here once they have logged in."
L.PROFILES_FORGET = "Forget this character"
L.PROFILES_FORGET_TOOLTIP =
	"Off this list, and its pick gone: it uses the profile for new characters when it logs in again."
L.PROFILES_NAME_TAKEN = 'There is already a profile named "%s".'
L.PROFILES_NAME_EMPTY = "A profile needs a name."
L.PROFILES_COPY_TITLE = 'Copy from "%s"?'
L.PROFILES_COPY_TEXT =
	'The settings, frame positions and messages of "%s" replace those of "%s". This can\'t be undone.'
L.PROFILES_COPY = "Copy"
L.PROFILES_RESET_TITLE = 'Reset "%s"?'
L.PROFILES_RESET_TEXT =
	"Every feature goes off, the frames go back to their first places and the messages to the two combat ones (off). This can't be undone; /timmy setup helps you pick features again."
L.PROFILES_DELETE_TITLE = 'Delete "%s"?'
L.PROFILES_DELETE_TEXT = 'Characters that use it go to "%s". This can\'t be undone.'
L.PROFILE_NEW = "Profile"
L.PROFILE_LIST = "Profile: %s. Profiles: %s. /tui profile <name> switches."
L.PROFILE_SWITCHED = 'Now using profile "%s".'
L.PROFILE_MISSING = 'No profile named "%s".'
L.PROFILE_COMBAT = "Profiles switch after combat."

-- The setup wizard (Settings/Wizard.lua)
L.WIZARD_STEP = "STEP %d OF %d"
L.WIZARD_WELCOME_TITLE = "Welcome to TimmyUI"
L.WIZARD_WELCOME_SUBTITLE = "Quality of life for WoW Forever. Works on its own, and fits right in with EllesmereUI."
L.WIZARD_WELCOME_BODY = {
	"TimmyUI adds small features to pick from: alerts and a kill feed, flight path labels and /way waypoints, quest automation and an XP bar, a loot roll panel and a buff counter, profession profits and more.",
	"Everything starts switched off. The next two pages list the features: tick the ones you want, and point at one to read what it does. Nothing changes until you click Finish.",
	"You can change all of it later: /timmy opens the settings, and /timmy setup brings this back.",
}
L.WIZARD_PICK_TITLE = "Pick your features"
L.WIZARD_PICK_SUBTITLE_1 = "Alerts, travel, questing and the interface."
L.WIZARD_PICK_SUBTITLE_2 = "Dungeons, raids, loot and professions."
L.WIZARD_DONE_TITLE = "Ready"
L.WIZARD_DONE_SUBTITLE = "Click Finish to switch on what you picked."
L.WIZARD_DONE_SOME = "On after Finish: %s."
L.WIZARD_DONE_NONE = "Nothing picked: TimmyUI stays out of your way until you switch something on in /timmy."
L.WIZARD_DONE_HINT =
	"Each feature has more settings in /timmy. Move Frames there places the feeds, the XP bar, the loot roll panel and the other frames."
L.WIZARD_COUNT = "%d / %d"
L.WIZARD_CHECK_ALL = "Check All"
L.WIZARD_UNCHECK_ALL = "Uncheck All"
L.WIZARD_BACK = "Back"
L.WIZARD_NEXT = "Next"
L.WIZARD_FINISH = "Finish"
L.WIZARD_SKIP = "Skip setup"
L.WIZARD_CANCEL = "Cancel"
L.WIZARD_FOOTNOTE = "You can change all of this later in /timmy."
L.WIZARD_FINISHED = "%d features on. /timmy opens the settings."
L.WIZARD_FINISHED_NONE = "Setup done: everything is off. /timmy opens the settings."
L.WIZARD_SKIPPED = "Setup skipped: everything stays off. /timmy setup brings it back; /timmy opens the settings."
L.WIZARD_COMBAT_TOOLTIP =
	"+Combat and -Combat in the middle of the screen as a fight starts and ends: two of your messages (Alerts > Messages)."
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
	announceReset = { "Reset announcements", "Instance resets told to your group." },
	djTracker = { "Dungeon Tracker style", "DungeonJournal's tracker in a modern, see-through look." },
	buffs = { "Buff counter", "The buffs you have of those you could, in dungeons." },
	lootRolls = { "Loot roll panel", "Who rolled what on group loot, and who won." },
	lootPrice = { "Prices on roll popups", "What an item is worth, on the Need/Greed popup." },
	rememberBinds = { "Remember bind confirmations", "An item asks once before binding to you." },
	lootFilter = { "Loot filter", "Loot all leaves the items you list behind." },
	listOverlay = { "Recipe list with profits", "A compact recipe list with each craft's profit." },
	showCosts = { "Reagent costs", "What a recipe's reagents cost, on the recipe." },
	pricesTab = { "Prices tab", "Auction prices of your favorite items, with history." },
	cooldownsTab = { "Cooldowns tab", "Every character's profession cooldowns." },
	cooldownAlerts = { "Cooldown alerts", "A chat line when a profession cooldown is ready." },
	mailSkipPlayers = { "Open All skips players' mail", "Open All takes only mail the game sent." },
	ahSales = { "Auction sales on the minimap", "An icon when your auctions sell, listing them with prices." },
	guildInvite = { "Invite to Guild from chat", "Right-click a name in chat to invite them." },
	trinkets = { "Trinket bar", "Your two trinkets: use, swap, queue and rotate them." },
}

-- Performance
L.PERF_HELP =
	"How much memory each installed addon uses right now, highest first. It updates every 15 seconds while this page is open, and when you click Refresh (counting takes the game a moment). Addons that aren't loaded use none."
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
L.OPTION_FLIGHT_LABELS_TOOLTIP =
	"Puts a short label on every flight point on the flight master's map, saying what players call it: mostly the zone (WPL, EPL, STV, WF), cities and well-known towns by their own name (SW, IF, BB, SS). The flight point you are at is green."
L.OPTION_FLIGHT_LABEL_SIZE = "Flight label size"
L.OPTION_FLIGHT_LABEL_SIZE_TOOLTIP = "Text size of the flight path labels."
L.OPTION_EDIT_LABELS = "Your own labels"
L.BUTTON_EDIT_LABELS = "Customize"
L.OPTION_EDIT_LABELS_TOOLTIP =
	"Opens the Labels tab: the list of flight points, where you can give any of them your own label."
L.FLIGHT_LABELS = "Labels"
L.FLIGHT_LABELS_TITLE = "Flight Path Labels"
L.FLIGHT_LABELS_HELP =
	"Type your own label for any flight point, up to 6 letters. Leave a box empty to use the default, shown in gray. An open flight map changes at once."
L.CONTINENT_EASTERN_KINGDOMS = "Eastern Kingdoms"
L.CONTINENT_KALIMDOR = "Kalimdor"
L.CONTINENT_OTHER = "Other"
L.BUTTON_RESET_LABELS = "Reset all labels"
L.OPTION_ANNOUNCE_FLIGHTS = "Announce flight departures"
L.OPTION_ANNOUNCE_FLIGHTS_TOOLTIP =
	'When you take a flight while in a group, says in party chat where you are flying, about how long it takes and when you land by your clock, such as "Flying to Booty Bay, Stranglethorn (~4:05, ETA 22:33)."'
L.FLIGHT_DEPARTURE = "Flying to %s."
L.FLIGHT_DEPARTURE_ETA = "Flying to %s (~%s, ETA %s)."

-- Misc
L.OPTION_MUTE_ERRORS = "Mute Lua errors"
L.OPTION_MUTE_ERRORS_TOOLTIP =
	'Keeps Lua errors, Lua warnings and "AddOn blocked" messages off your screen, without logging them. It starts when TimmyUI loads, so errors of addons that load earlier still show. If BugGrabber is enabled it still collects them. After switching it off, "AddOn blocked" messages come back at your next /reload.'

-- Misc > Sit button
L.SIT = "Sit"
L.SIT_MOVER = "Sit button"
L.SIT_HEADER = "Campfires"
L.OPTION_SIT_BUTTON = "Sit button at campfires"
L.OPTION_SIT_BUTTON_TOOLTIP =
	"While you have the Campfire Nearby buff, stand still and aren't in combat, a Sit button shows: clicking it is the same as typing /sit. While you sit, it counts down the minute until the camp's benefits. Once you have sat at a campfire, pointing at the button lists the buffs that campfire gives. It hides while you move and during combat. Move it with Move frames (or in Edit Mode)."
L.SIT_RESET_TOOLTIP = "Puts the Sit button back under the middle of the screen."
L.SIT_POSITION_RESET = "Sit button position reset."
-- XP Bar (XP/XPBar.lua)
L.XP_MOVER = "XP bar"
L.OPTION_XP_BAR = "Show the XP bar"
L.OPTION_XP_BAR_TOOLTIP =
	"A bar of your experience, below the level cap. Above it: the time you have played at this level and this session's length. On it: your level, your XP of the level's (and what it still needs), and how far you are, with where handing in your done quests would take you. Below it: when you'll level at this session's XP per hour, and the done quests' and your rested XP as shares of the level. The bar fills purple with your XP, orange with the done quests' and blue with the rested XP; point at the orange part for the done quests and their XP. While it's on, the game's own XP bar is out of sight (its reputation bar isn't); switch this off and it's back. Move it with Move frames (or in Edit Mode)."
L.OPTION_XP_BAR_WIDTH = "Width"
L.OPTION_XP_BAR_WIDTH_TOOLTIP =
	"How wide the XP bar is. The texts above and below it keep to its corners, and the ones on it to its ends and middle."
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
L.OPTION_DAILY_RESET_TOOLTIP =
	"Chat lines before the daily reset: 1 hour before it, then 30, 10, 5 and 1 minute before, and when it happens. The time comes from the game's own reset timer."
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

-- Tooltips
L.OPTION_TIP_IDS = "Show IDs on tooltips"
L.OPTION_TIP_IDS_TOOLTIP =
	"Adds the game's ID at the bottom of tooltips, such as Item ID: 2589 on an item or Spell ID: 10060 on a buff (the ID the Alerts messages want). Pick the kinds below. While the TooltipID addon is loaded, TimmyUI leaves this to it."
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
	"The TooltipID addon is loaded, so TimmyUI leaves tooltip IDs to it. Disable TooltipID to use TimmyUI's (/timmy > Tooltips)."

-- Quests
L.OPTION_QUEST_ACCEPT = "Auto accept quests"
L.OPTION_QUEST_ACCEPT_TOOLTIP =
	"Accepts quests offered by NPCs and shared by party members. Hold Shift while talking to an NPC to choose yourself."
L.OPTION_QUEST_COMPLETE = "Auto complete quests"
L.OPTION_QUEST_COMPLETE_TOOLTIP =
	"Hands in finished quests. A choice of rewards, or a quest that costs money, is left to you. Hold Shift while talking to an NPC to do it yourself."
L.OPTION_QUEST_SHARE = "Auto share quests"
L.OPTION_QUEST_SHARE_TOOLTIP =
	"Shares each quest you accept with your party (not in raids), one at a time. A quest a party member shared with you isn't shared back."

L.QUEST_SHARE_BLOCKED = "The game blocked quest sharing. Auto share is paused until you /reload."

-- Guild
L.GUILD_INVITE = "Invite to Guild"
L.GUILD_INVITE_RANK = "Your guild rank can't invite players."
L.OPTION_GUILD_INVITE = "Invite to Guild in the chat menu"
L.OPTION_GUILD_INVITE_TOOLTIP =
	"Right-click a player's name in chat: the menu ends with Invite to Guild, which sends them your guild's invite; the game says in chat that it went, or why not. It shows while you are in a guild (greyed out when your rank can't invite), not on your own name or on names from your guild's chat, and not while the game hides chat names from addons."

-- Mail
L.OPTION_MAIL_SKIP_PLAYERS = "Open All skips mail from players"
L.OPTION_MAIL_SKIP_PLAYERS_TOOLTIP =
	"The inbox's Open All button takes gold and items only from mail the game sent (the auction house, NPCs, the postmaster). Mail from players stays unopened, for you to open yourself; chat says how many are left."
L.MAIL_HINT_TITLE = "Open All"
L.MAIL_HINT = "Mail from players is left for you to open yourself (/timmy > Mail)."
L.MAIL_LEFT = "Open All left %d mail from players unopened, for you to open yourself."

-- Waypoints
L.OPTION_WAYPOINTS = "Waypoints (/way)"
L.OPTION_WAYPOINTS_TOOLTIP =
	"/way 42.5 61.3 Hogger (or /way Elwynn Forest 42.5 61.3, /way #1429 42.5 61.3) puts a marker on the world map and an arrow on the screen that points the way, with the distance, until you get there (within 10 yards). Right-click the arrow or type /way clear to remove it; left-click it for the map. The arrow also leads to the game's own map pin (Ctrl+click on the world map) and to waypoints from Questie and other addons that use TomTom's. Off while TomTom is loaded."
L.OPTION_WAY_SHIFT_CLICK = "Shift+click on the world map"
L.OPTION_WAY_SHIFT_CLICK_TOOLTIP =
	"Shift+click on the world map sets the waypoint there: on an icon (a quest giver, a flight master, a dungeon entrance) at the icon, named as the icon or its tooltip names it; elsewhere at that spot, on the zone's map. A click only (Shift+drag still pans), not while typing in chat, and not on the game's own map pin. Icons keep their own click too: Questie's quest givers also ask whether to hide the quest (Ctrl+click them for just the waypoint)."
L.WAY_QUESTIE_SHIFT =
	"Waypoint set. Questie also asks whether to hide the quest when you Shift+click its quest givers: Ctrl+click them for just the waypoint."
L.OPTION_WAY_CORPSE = "Lead to your corpse"
L.OPTION_WAY_CORPSE_TOOLTIP =
	"Once you release your spirit, your corpse is the waypoint and the arrow leads you back to it. Alive again (at your corpse, at a spirit healer or brought back by someone), it removes itself and your waypoint from before comes back."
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
L.WAY_OFF = "Waypoints are off (/timmy > Waypoints)."
L.WAY_OTHER_ADDON = "The TomTom addon is loaded, so /way is TomTom's; TimmyUI's waypoints stay off."
L.WAY_YARDS = "%s yd"
L.WAY_ELSEWHERE = "In %s"
L.WAY_ARROW_HINT = "Left-click: the world map. Right-click: remove the waypoint."

-- Dungeons
L.OPTION_ANNOUNCE_RESET = "Announce instance resets"
L.OPTION_ANNOUNCE_RESET_TOOLTIP =
	"When you reset your instances while in a group, posts the game's answer (such as \"The Deadmines has been reset.\", or why an instance couldn't be reset) in party chat, or raid chat in a raid. With someone still inside, the game says the reset failed, but it goes through: the group is told the instance was reset and that anyone still inside has to leave and come back in."
L.RESET_INSIDE = "%s has been reset. Anyone still inside has to leave and come back in."
L.DJ_TRACKER_HEADER = "Dungeon Journal"
L.OPTION_DJ_TRACKER = "Modern Dungeon Tracker"
L.OPTION_DJ_TRACKER_TOOLTIP =
	"Gives the DungeonJournal addon's Dungeon Tracker a modern look: no gold frame, a see-through background with an accent line on top, TimmyUI's font, the dungeon's name in the accent color, plain close and reset buttons and a small green tick on killed bosses. What it shows and how it works stay DungeonJournal's. Needs the DungeonJournal addon."
L.OPTION_DJ_TRACKER_BG = "Tracker background"
L.OPTION_DJ_TRACKER_BG_TOOLTIP =
	"How dark the Dungeon Tracker's background is, from 0% (see-through: just its texts and portraits) to 100%."

-- Buffs
L.OPTION_BUFFS = "Show the buff counter"
L.OPTION_BUFFS_TOOLTIP =
	"In dungeons and raids, a small counter shows how many of the buffs you could have are on you, such as 6/8: class buffs someone in your group can give you (a priest's Fortitude, a druid's Mark of the Wild, a blessing from each paladin) and the items of your list (elixirs, flasks, food, weapon oils). Click it for what's missing; click a missing item there to use it. It hides in combat."
L.OPTION_BUFFS_EVERYWHERE = "Show it everywhere"
L.OPTION_BUFFS_EVERYWHERE_TOOLTIP =
	"Shows the counter outside dungeons and raids too, such as while you get ready in town. It then uses your dungeon list, or your raid list in a raid group."
L.OPTION_BUFF_PRESETS = "Lists"
L.BUTTON_BUFF_PRESETS = "Customize"
L.OPTION_BUFF_PRESETS_TOOLTIP =
	"Opens the Lists tab: your buff lists, what you want on you for a kind of run, such as Arcane Dungeon or Arcane Fire Raid, and which one each character uses in dungeons and in raids. Start one from a built-in preset for your class and spec."
L.BUFFS_RESET_TOOLTIP = "Puts the buff counter back left of the middle of the screen."
L.BUFFS_POSITION_RESET = "Buff counter position reset."
L.BUFFS_MOVER = "Buffs"
L.BUFFS_TITLE = "Buffs"
L.BUFFS_NO_PRESET = "Class defaults"
L.BUFFS_FOOTER = "Right-click the counter to pick a list."
L.BUFFS_PRESET_NAME = "New list"
L.BUFFS_MORE = "+%d"
L.BUFFS_YOU = "You"
L.BUFFS_IN_BAGS = "%d in bags"
L.BUFFS_NONE_IN_BAGS = "None in bags"
L.BUFFS_LOADING = "Loading..."
L.BUFFS_MAIN_HAND = "Main hand"
L.BUFFS_OFF_HAND = "Off hand"
L.BUFFS_ANY_ENHANCEMENT = "Weapon enhancement"
L.BUFFS_CLICK_USE = "Click to use it."
L.BUFFS_CLICK_APPLY = "Click to put it on your weapon."
L.BUFFS_CLICK_CAST = "Click to cast it on you."
L.BUFFS_FROM = "From: %s"
L.BUFFS_HOURS = "%d h %d min"
L.BUFFS_MENU_DUNGEON = "List in dungeons"
L.BUFFS_MENU_RAID = "List in raids"
L.BUFFS_MENU_NONE = "None (class buffs only)"
L.BUFFS_MENU_EDIT = "Edit lists..."
-- Buffs > Lists (your own lists; the built-in ones, Templates.lua, are the presets)
L.BUFF_PRESETS = "Lists"
L.BUFF_PRESETS_TITLE = "Buff Lists"
L.BUFF_PRESETS_HELP =
	"A list is what you want on you for a kind of run. Pick which one this character uses in dungeons and in raids, here or by right-clicking the buff counter. New starts an empty list, or one from a built-in preset for your class and spec. Items count when their buff is on you, Weapon when that weapon has the oil, stone or imbue on it, Buff when that spell's buff is on you. To find a buff's spell ID, type /tui buffs while it is on you."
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
L.BUFF_USE_ON = "Use on %s in:"
L.BUFF_DUNGEONS = "Dungeons"
L.BUFF_RAIDS = "Raids"
L.BUFF_MARK_DUNGEONS = " (dungeons)"
L.BUFF_MARK_RAIDS = " (raids)"
L.BUFF_MARK_BOTH = " (dungeons, raids)"
L.BUFF_NO_PRESETS = "No lists yet. Click New, or Import one."
L.BUFF_PARTY = "Party buffs"
L.BUFF_PARTY_HELP = "Ticked buffs count once someone in your group can give them, or you can."
L.BUFF_DEFAULTS = "Defaults"
L.BUFF_DEFAULTS_TOOLTIP = "Back to your class's defaults for party buffs and blessings."
L.BUFF_PARTY_LABEL = "%s (%s)"
L.BUFF_BLESSINGS = "Paladin blessings"
L.BUFF_BLESSING_NAMES = { kings = "Kings", wisdom = "Wisdom", might = "Might" }
L.BUFF_ENTRIES = "Items and other buffs"
L.BUFF_KIND = "Kind"
L.BUFF_IDS = "IDs"
L.BUFF_COUNTS_AS = "Counts as"
L.BUFF_KIND_ITEM = "Item"
L.BUFF_KIND_SPELL = "Buff"
L.BUFF_KIND_WEAPON = "Weapon"
L.BUFF_ADD = "Add entry"
L.BUFF_ANY_WELL_FED = "%s (any Well Fed)"
L.BUFF_STAND_IN = "%s (only without %s)"
L.BUFF_ANY_ENHANCEMENT = "Any oil or stone"
L.BUFF_NO_IDS = "Enter IDs"
L.BUFF_ENTRIES_FULL = "A list holds up to 40 entries."
L.BUFF_FULL = "You have 50 lists: remove one first."
-- Export and import
L.BUFF_EXPORT_TITLE = "Export list"
L.BUFF_IMPORT_TITLE = "Import list"
L.BUFF_EXPORT_HELP = "Copy this text (Ctrl+C) and share it. Anyone with TimmyUI can import it."
L.BUFF_IMPORT_HELP = "Paste a list's export text here (Ctrl+V)."
L.BUFF_CLOSE = "Close"
L.BUFF_CANCEL = "Cancel"
L.BUFF_IMPORT_PREVIEW = '%s: %d entries, %d party buff changes. Added as "%s".'
L.BUFF_IMPORTED = 'Imported buff list "%s".'
L.BUFF_IMPORT_REASONS = {
	EMPTY = "",
	TOO_LONG = "That text is too long to be a list.",
	NOT_OURS = "That isn't a TimmyUI buff list.",
	BROKEN = "That list text is damaged. Copy it again.",
	NEWER = "That list was made by a newer TimmyUI. Update TimmyUI first.",
	FULL = "You have 50 lists: remove one first.",
	UNSUPPORTED = "This game client can't read list text.",
}

-- Loot
L.LOOT_ROLLS = "Loot Rolls"
L.OPTION_LOOT_ROLLS = "Show loot rolls"
L.OPTION_LOOT_ROLLS_TOOLTIP =
	"A small see-through panel with a row per group loot roll: the item and how many picked each choice, such as 1x Need, 3x Greed, 1x Pass, and once the roll is over who won it. Click a row for who rolled what. Hover a row for the item's tooltip; Shift-drag to move the panel."
L.OPTION_LOOT_DETAILS = "Show all rolls"
L.OPTION_LOOT_DETAILS_TOOLTIP =
	"Opens every row with who rolled what: each player's choice and roll, the winner ticked. Otherwise click a row to open or close it."
L.OPTION_LOOT_GROW = "Grow direction"
L.OPTION_LOOT_GROW_TOOLTIP =
	"Down: the panel hangs from its position and each new row goes below the others. Up: it rises from its position and each new row goes above."
L.LOOT_GROW_DOWN = "Grows down"
L.OPTION_LOOT_TEXT_SIZE = "Text size"
L.OPTION_LOOT_TEXT_SIZE_TOOLTIP = "Size of the loot roll panel's text. Its rows and icons follow."
L.OPTION_LOOT_WIDTH = "Width"
L.OPTION_LOOT_WIDTH_TOOLTIP =
	'How wide the loot roll panel is. Long item names end in "..." to leave room for the winner and the counts; a wider panel shows more of them.'
L.LOOT_GROW_UP = "Grows up"
L.OPTION_LOOT_HIDE = "Hide after (seconds)"
L.OPTION_LOOT_HIDE_TOOLTIP = "How long an item stays in the panel after its roll ends."
L.LOOT_RESET_TOOLTIP = "Puts the loot roll panel back right of the middle of the screen."
L.LOOT_TEST_TOOLTIP = "Shows two sample rolls in the panel, the second one open."
L.LOOT_POSITION_RESET = "Loot roll panel position reset."
L.LOOT_WAITING = "Waiting: %s"
L.LOOT_POPUP = "Roll Popup"
L.OPTION_LOOT_PRICE = "Show price"
L.OPTION_LOOT_PRICE_TOOLTIP =
	"Adds what the item is worth to the game's loot roll popup (the one with the Need, Greed and Pass buttons), under the item's name, for the whole stack when there are several: its auction house price (from Auctionator and its scans), or what a vendor pays, marked (vendor), when that is more, when the item is bind on pickup (it can't go to the auction house) or when there is no auction price."
L.LOOT_PRICE_VENDOR = "(vendor)"
L.LOOT_BINDS = "Bind on Pickup"
L.OPTION_REMEMBER_BINDS = "Remember bind confirmations"
L.OPTION_REMEMBER_BINDS_TOOLTIP =
	'Once you click Okay on "Looting this item will bind it to you" (when you loot it, or roll Need or Greed on it in a group), that item doesn\'t ask again: later loots and rolls of the same item are confirmed for you. Cancel, and it keeps asking. Disenchant rolls always ask.'
L.OPTION_FORGET_BINDS = "Remembered items"
L.BUTTON_FORGET_BINDS = "Forget all"
L.OPTION_FORGET_BINDS_TOOLTIP = "Every item asks again before it binds to you."
L.BINDS_FORGOTTEN = "Forgot %d remembered items: they ask again before binding."
L.BIND_REMEMBERED = "%s won't ask again before binding to you (/timmy > Loot > Forget all undoes this)."
L.BIND_FAILED =
	"The game didn't let TimmyUI confirm the loot for you (%s). Click Okay yourself; until your next /reload every item asks."
L.STATUS_BINDS = "bind confirmations: remember %s, %d items remembered; last prompt: %s"
L.BIND_STATUS_NONE = "none yet"
L.BIND_STATUS_ASKED = "%s, asked you"
L.BIND_STATUS_CONFIRMED = "%s, confirmed for you"
-- Loot > Loot filter (Loot/LootFilter.lua, Loot/FilterPage.lua)
L.HEADER_LOOT_FILTER = "Loot Filter"
L.OPTION_LOOT_FILTER = "Loot filter"
L.OPTION_LOOT_FILTER_TOOLTIP =
	"When you loot everything at once (Shift + right-click, or the game's Auto Loot), the items on your list stay behind and the loot window closes. Clicking an item in the loot window still takes it, and money is always taken. The game's auto loot can't skip items, so TimmyUI does that looting itself: while the filter is on, the game's own is off for the session and TimmyUI reads your Auto Loot Key (Options > Controls). Your saved game settings don't change. Shift + right-click on a container in your bags doesn't loot it all meanwhile: right-click opens it."
L.OPTION_LOOT_FILTER_ROLLS = "Pass on their rolls"
L.OPTION_LOOT_FILTER_ROLLS_TOOLTIP =
	"In a group, when a roll starts on an item on your list, TimmyUI passes on it for you, and chat says so."
L.OPTION_LOOT_FILTER_LIST = "Excluded items"
L.BUTTON_LOOT_FILTER_LIST = "Edit list"
L.OPTION_LOOT_FILTER_LIST_TOOLTIP =
	"The items loot all leaves behind: single items, and words that cover every item whose name has them."
L.LOOT_FILTER_TAB = "Excluded Items"
L.LOOT_FILTER_HELP =
	"These stay behind when you loot everything at once (Shift + right-click), and their group rolls are passed. For one item, drag it from your bags onto the slot, Shift-click it while the box is active, or type its item ID. Type words to leave every item whose name has them: Waylaid Crate covers every kind of crate. Changes save as you make them, for all your characters."
L.LOOT_FILTER_PLACEHOLDER = "Words, such as Waylaid Crate, or an item ID"
L.LOOT_FILTER_ADD = "Add"
L.LOOT_FILTER_DROP = "Drop an item here"
L.LOOT_FILTER_DROP_TIP = "Drag an item from your bags and let go over this slot: that item goes on the list."
L.LOOT_FILTER_LIST = "On the list"
L.LOOT_FILTER_EMPTY = "Nothing on the list yet."
L.LOOT_FILTER_WORDS_BADGE = "Aa"
L.LOOT_FILTER_KIND_ITEM = "This item"
L.LOOT_FILTER_KIND_WORDS = "Any item whose name has these words"
L.LOOT_FILTER_REMOVE = "Take it off the list"
L.LOOT_FILTER_ITEM_N = "Item %d"
L.LOOT_FILTER_ADDED_ITEM = "%s is on your loot filter: loot all leaves it behind."
L.LOOT_FILTER_ADDED_WORDS = 'Items whose name has "%s" are on your loot filter: loot all leaves them behind.'
L.LOOT_FILTER_KNOWN = "That's on your loot filter already."
L.LOOT_FILTER_NO_ITEM = "No item has the ID %s."
L.LOOT_FILTER_TYPE_FIRST = "Type words or an item ID first, or drop an item on the slot."
L.LOOT_FILTER_REMOVED_ITEM = "%s is off your loot filter."
L.LOOT_FILTER_REMOVED_WORDS = '"%s" is off your loot filter.'
L.LOOT_FILTER_NOT_ON = '"%s" isn\'t on your loot filter.'
L.LOOT_FILTER_PASSED = "Passed on %s (loot filter)."
L.LOOT_FILTER_QUICK_LOOT =
	"EllesmereUI's Quick Loot is on: it takes everything you loot without Shift, items on your loot filter too. Switch it off in /eui > Quality of Life > Quick Loot to use the filter there."
L.STATUS_LOOT_FILTER = "loot filter: %s; %d on the list; %d left behind this session"
L.LOOT_FILTER_STATUS_OFF = "off"
L.LOOT_FILTER_STATUS_EMPTY = "on, nothing on the list"
L.LOOT_FILTER_STATUS_KEY = "on, TimmyUI loots everything when %s is held"
L.LOOT_FILTER_STATUS_AUTO = "on, TimmyUI loots everything unless %s is held (Auto Loot)"
L.LOOT_FILTER_STATUS_ALWAYS = "on, TimmyUI loots everything (Auto Loot, no key)"
L.LOOT_FILTER_STATUS_NEVER = "on, but you never loot everything at once (no Auto Loot Key, Auto Loot off)"
L.LOOT_FILTER_STATUS_REFUSED =
	"on, but the game kept its own auto loot: TimmyUI closes the window as soon as only excluded items are left"
L.LOOT_FILTER_STATUS_WAITING = "on, waiting for combat to end"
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
L.OPTION_LOOT_HISTORY_BUTTON_TOOLTIP =
	"A dice button sits above the panel's rows, and marks where the panel is while it shows no rolls. Click it for this instance's loot rolls (the game's loot history): the gold each player earned from what they won, most to least, then each item, who won it and who rolled what."
L.SAMPLE_LOOT_ITEM = "Cruel Barb"
L.SAMPLE_LOOT_ITEM_2 = "Cape of the Brotherhood"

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
L.OPTION_FONT_TOOLTIP =
	"The typeface of all of TimmyUI's text: the alerts and kill feeds, the loot roll panel, flight path labels, the price on loot roll popups, the Professions recipe list and costs, and the boxes shown while moving frames. Each keeps its own text size. The settings window uses this one too (or Expressway, when an addon such as EllesmereUI shares it). Fonts other addons share through SharedMedia are listed as well, and with EllesmereUI loaded, EllesmereUI font follows the font chosen there."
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
L.OPTION_GROW_TOOLTIP =
	"Combat and buff-expired messages stack on one side of the feed's center line, buff-gained messages on the other."
L.GROW_UP = "Combat above, gained buffs below"
L.GROW_DOWN = "Gained buffs above, combat below"
L.OPTION_MOVE = "Position"
L.BUTTON_MOVE = "Move"
L.OPTION_MOVE_TOOLTIP =
	"Shows the feed's frame so you can drag it (it also shows in Blizzard's Edit Mode). Arrow keys nudge it while the pointer is over it. Right-click it when you are done."
L.OPTION_RESET = "Reset position"
L.BUTTON_RESET = "Reset"
L.OPTION_RESET_TOOLTIP = "Puts the feed back under the middle of the screen."
L.OPTION_TEST = "Preview"
L.BUTTON_TEST = "Test"
L.OPTION_TEST_TOOLTIP = "Shows a sample of every enabled message where it would appear."

-- Kill Feed page
L.KILL_FEED = "Kill Feed"
L.KILL_FEED_ENABLE = "Show kill feed"
L.KILL_FEED_ENABLE_TOOLTIP =
	"Lists your killing blows on other players in a frame of its own: your class icon and name, crossed swords, and the player who died. Your pet's killing blows count too."
L.MOVE_FRAMES_TOOLTIP =
	"Shows the frames of the feeds, the loot roll panel, the buff counter, the Sit button, the waypoint arrow and the XP bar so you can drag them (they also show in Blizzard's Edit Mode). Right-click one when you are done."
L.KILL_FEED_RESET_TOOLTIP = "Puts the kill feed back above the middle of the screen."
L.KILL_FEED_TEST_TOOLTIP = "Shows two sample kills in the kill feed."
L.KILL_FEED_POSITION_RESET = "Kill feed position reset."
L.SAMPLE_KILLS = { { "Grakkar", "WARRIOR" }, { "Velyndra", "PRIEST" } }

-- Messages page
L.MESSAGES = "Messages"
L.MESSAGES_HELP =
	"Each row shows its message when its event happens. Enter spell IDs for buff events and Spell ready, item IDs for Item ready (several with commas). Spell ready and Item ready show a message when the spell or item comes off cooldown, in combat too (the global cooldown doesn't count). Range shows when a spell fails for being out of range: one line with the spell's icon and how far too far you are, kept up to date as you move; it goes once you're in range. In the open world it's worked out from the game's range checks and your movement (about half a yard off); in dungeons and raids, where the game hides your position, it's a 5-yard step such as \"5-10 yd\"."
L.MESSAGES_HELP_COMBAT =
	"Buff gained works in combat for buffs with a duration: the message shows from the moment the buff lands for the time set under Show for (shorter if the buff ends sooner), right under the feed's center line. A buff that expires during combat is announced when combat ends."
L.ADD_MESSAGE = "Add message"
L.EVENT = "When"
L.IDS = "Spell/item IDs"
L.SPELL_IDS = "Spell IDs"
L.ITEM_IDS = "Item IDs"
L.MESSAGE = "Message"
L.MESSAGE_DEFAULT = "Default: %s"
L.MOVE_UP = "Move up"
L.MOVE_DOWN = "Move down"
L.MOVE_HELP =
	"Buffs gained in the same fight show in this order. Put buffs that stay on you longer lower, so a faded message never leaves an empty line above a new one."
L.COLOR = "Color"
L.SOUND = "Sound"
L.SOUND_NONE = "None"
L.SOUND_HELP =
	"Plays when this message shows (in combat too). The sounds are the game's own, and with EllesmereUI or SharedMedia sound packs installed, theirs too."
L.SOUND_HELP_BUFF =
	"Plays the moment one of the buffs lands on you (Buff gained) or leaves you (Buff expired), in combat too: the game plays it itself. The sounds are the game's own, and with EllesmereUI or SharedMedia sound packs installed, theirs too."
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
L.NO_SPELLS = "Enter at least one spell ID."
L.NO_ITEMS = "Enter at least one item ID."
L.EDIT_IN_COMBAT = "Changes to buff-gained messages apply when combat ends."

-- Mover
L.MOVER_LABEL = "Alerts"
L.MOVER_HINT = "Drag to move. Arrow keys nudge. Right-click to lock."
L.MOVER_HINT_EDIT_MODE = "Drag to move. Arrow keys nudge."
L.SAMPLE_GAINED = "+Power Infusion"
L.SAMPLE_EXPIRED = "-Arcane Intellect"

-- Chat
L.UNLOCKED = "Drag the blue frames to move them. Right-click one or type /tui lock when done."
L.LOCKED = "Frames locked."
L.POSITION_RESET = "Feed position reset."
L.HELP = {
	"/timmy - open or close the settings",
	"/timmy setup - pick the features you want",
	"/tui profile [name] - your profile, or switch to another",
	"/tui move - unlock the frames to move them (/tui lock locks them)",
	"/tui test - show samples in the feeds and the loot roll panel (those that are on)",
	"/tui buffs - list your current buffs with their spell IDs",
	"/tui add gained|expired|ready <spell IDs> [message] - add a buff or spell-ready message",
	"/tui add item <item IDs> [message] - add an item-ready message",
	"/tui list - list your messages, /tui remove <number> - delete one",
	"/tui reset - move the feed back to its default spot",
	"/tui status - what the game lets the addon do right now",
	"/tui trinkets pause|resume [top|bottom] - pause or resume the trinket rotation (for macros)",
	"/tui trinkets load <queue> top|bottom - load a saved trinket queue, /tui trinkets test - a ready alert",
	"/tui loot - the loot filter's list, /tui loot add|remove <item link, ID or words> - change it",
}
L.BUFFS_HEADER = "Your buffs (spell ID - name):"
L.BUFFS_NONE = "You have no buffs."
L.BUFFS_SECRET = "Buff details are hidden during combat. Try again after combat."
L.LIST_HEADER = "Messages:"
L.LIST_ROW = "%d. %s%s: %s%s"
L.LIST_DISABLED = " (off)"
L.ADDED = "Added message %d: %s"
L.REMOVED = "Removed message %d."
L.BAD_INDEX = "No message number %s. Type /tui list to see them."
L.ADD_USAGE = "Usage: /tui add gained|expired|ready <spell IDs> [message], or /tui add item <item IDs> [message]"
L.STATUS =
	"version %s; aura display %s; fade %s; aura data hidden now %s; buff-gained rows %d; changes waiting for combat to end %s; font %s"
L.FADE_AGE = "by buff age"
L.FADE_ANIMATION = "animation"
L.FADE_REFUSED = "refused by the game"
L.YES = "yes"
L.NO = "no"
L.OPTIONS_IN_COMBAT = "The settings open after combat."
L.MOVE_NOTHING = "Nothing to move: the frames that move belong to features that are off. Switch one on in /timmy first."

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
	"Forever Trinket Menu is enabled, so TimmyUI's trinket bar stays off: the two would fight over your trinkets. To use TimmyUI's, disable Forever Trinket Menu in the AddOns list and reload."
L.TRINKET_STANDALONE_SHORT =
	"Off while Forever Trinket Menu is enabled: the two would fight over your trinkets. Disable it in the AddOns list to use this."
L.TRINKET_USAGE =
	"Usage: /tui trinkets [pause|resume [top|bottom]], /tui trinkets load <queue> top|bottom, /tui trinkets test"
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
	"The rotation isn't running there: Alt+right-click the slot on the bar, or switch it on in /timmy > Trinkets > Rotation."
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
L.OPTION_TRINKETS_TOOLTIP =
	"A bar with your two trinkets. Click one (or press its key) to use it. Point at one for a list of your trinkets: click one to put it on (in combat it goes on when the fight ends). Right-click a slot to open its list or cancel its waiting swap; Alt+right-click it to start or stop its rotation. Shift+drag moves the bar. It's the core of the Forever Trinket Menu addon, in TimmyUI's look, and stays off while that addon is enabled."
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
L.OPTION_TRINKET_BACKGROUND = "Background"
L.OPTION_TRINKET_BACKGROUND_TOOLTIP = "A dark panel behind the two buttons."
L.OPTION_TRINKET_NUMBERS = "Cooldown numbers"
L.OPTION_TRINKET_NUMBERS_TOOLTIP = "The time left on each trinket, written on it."
L.OPTION_TRINKET_KEYS = "Show keys"
L.OPTION_TRINKET_KEYS_TOOLTIP =
	"The key that uses each trinket, top right: its own key (Esc > Options > Keybindings > TimmyUI), or else the key of an action bar button with the trinket or a /use 13 or /use 14 macro."
L.OPTION_TRINKET_LOCKED = "Lock the bar"
L.OPTION_TRINKET_LOCKED_TOOLTIP = "Shift+drag no longer moves the bar. Move frames still does."
L.TRINKET_RESET_TOOLTIP = "Puts the trinket bar back below the middle of the screen."
L.TRINKET_POSITION_RESET = "Trinket bar position reset."
L.OPTION_TRINKET_BINDINGS = "Keys"
L.BUTTON_TRINKET_BINDINGS = "Key Bindings"
L.OPTION_TRINKET_BINDINGS_TOOLTIP = "Opens the game's key bindings: the TimmyUI section has a key for each trinket."
L.TRINKET_BINDINGS_WHERE = "Bind your trinket keys in Esc > Options > Keybindings > TimmyUI."
L.OPTION_TRINKET_OPEN = "Open the list"
L.OPTION_TRINKET_OPEN_TOOLTIP =
	"When a slot's list opens: when you point at the slot, when you point at it with Shift held, or only when you right-click it."
L.TRINKET_OPEN_HOVER = "On hover"
L.TRINKET_OPEN_SHIFT = "On hover with Shift"
L.TRINKET_OPEN_CLICK = "On right-click"
L.OPTION_TRINKET_SIDE = "Opens to the"
L.OPTION_TRINKET_SIDE_TOOLTIP =
	"Which side of the bar the list opens on. Auto: away from the edge of the screen (up for a bar below the middle)."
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
L.OPTION_TRINKET_TIPS_TOOLTIP =
	"Where the bar's and the list's trinket tooltips show: next to the button, where the game shows its tooltips, at the mouse, or not at all (the default: they cover the list)."
L.TRINKET_TIPS_AUTO = "Next to it"
L.TRINKET_TIPS_GAME = "Game's place"
L.TRINKET_TIPS_MOUSE = "At the mouse"
L.TRINKET_TIPS_OFF = "None"
L.OPTION_TRINKET_HIDE_WORN = "Hide worn trinkets"
L.OPTION_TRINKET_HIDE_WORN_TOOLTIP = "The list shows only the trinkets in your bags."
L.OPTION_TRINKET_KEEP_ORDER = "Keep places"
L.OPTION_TRINKET_KEEP_ORDER_TOOLTIP =
	"Each trinket keeps its spot in the list (new ones go last), and a swap puts the trinket you took off where the one you put on was, so icons don't move under the mouse. Otherwise the list is the slot's trinket first, then by name."
L.OPTION_TRINKET_CLASSIC = "Classic clicks"
L.OPTION_TRINKET_CLASSIC_TOOLTIP =
	"As the original TrinketMenu: in either list, left-click puts a trinket in the top slot and right-click in the bottom one."
L.OPTION_TRINKET_SHIFT_HIDES = "Shift+click hides"
L.OPTION_TRINKET_SHIFT_HIDES_TOOLTIP =
	"Shift+click a trinket in the list to hide it from the lists (hold Shift over the bar or the list to see the hidden ones, and Shift+click one to show it again). Otherwise Shift+click puts its link in chat."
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
L.OPTION_TRINKET_WAIT_EFFECT_TOOLTIP =
	"A trinket you used stays on while its buff (or its totem) lasts, at most 3 minutes, so a swap doesn't end it early."
L.OPTION_TRINKET_DELAY = "Delay after use"
L.OPTION_TRINKET_DELAY_TOOLTIP =
	"A trinket you used stays on at least this long. A trinket can have a longer delay of its own (Rotation tab)."
L.OPTION_TRINKET_STOP_ON_SWAP = "Stop on a swap by hand"
L.OPTION_TRINKET_STOP_ON_SWAP_TOOLTIP =
	"Putting a trinket on yourself switches that slot's rotation off (Alt+right-click the slot to start it again)."
L.OPTION_TRINKET_HOLD_HAND = "Hold only what I put on"
L.OPTION_TRINKET_HOLD_HAND_TOOLTIP =
	"Only a trinket you put on yourself stays on until you use it, whatever the list says. One the rotation put on can be replaced by a higher ready one even before you use it."
L.OPTION_TRINKET_ROTATION = "Rotation lists"
L.BUTTON_TRINKET_ROTATION = "Edit Rotation"
L.OPTION_TRINKET_ROTATION_TOOLTIP = "Each slot's list of trinkets, best first, and your saved queues."
-- The Rotation tab
L.TRINKET_ROTATION_HELP =
	"Each slot's trinkets, best first: the rotation keeps the best ready one on (30 s or less left counts as ready) and leaves a ready one on until you use it. Alt+click a trinket in the bar's list to add it here."
L.TRINKET_ROTATION_MINE = "Rotation for this character"
L.TRINKET_ROTATION_MINE_TIP =
	"Each character has its own lists. Out of combat the rotation swaps at once; in combat it queues the swap for the end of the fight."
L.TRINKET_SLOT_ROTATES = "Rotate this slot"
L.TRINKET_LIST_EMPTY = "No trinkets yet."
L.TRINKET_ADD = "Add a Trinket"
L.TRINKET_ADD_NONE = "No other trinkets"
L.TRINKET_PRIORITY = "Priority"
L.TRINKET_PRIORITY_TIP = "As soon as it's ready, it takes the place of a lower trinket even if that one is ready too."
L.TRINKET_KEEP = "Keep until used"
L.TRINKET_KEEP_TIP = "While you wear it, the rotation leaves the slot alone until you use it."
L.TRINKET_ITEM_DELAY = "Its own delay"
L.TRINKET_ITEM_DELAY_TIP =
	"Seconds this trinket stays on after you use it (0 to 600), when longer than the general delay. Handy for long effects the addon can't see."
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

-- Mail > Auction sales on the minimap (Mail/AuctionSales.lua, Mail/SalesIcon.lua)
L.HEADER_AH_SALES = "Auction House"
L.OPTION_AH_SALES = "Auction sales on the minimap"
L.OPTION_AH_SALES_TOOLTIP =
	"An Auction House icon (a gold coin) on the minimap while some of your auctions have sold since you last visited a mailbox. Point at it for the week's sales, each item with its price, and their total. It goes with the minimap's other icons, before the mail icon (with EllesmereUI's minimap, under its calendar)."
L.AH_SALES_PREVIEW_TOOLTIP = "Shows the icon for a moment, to see where it goes and what it lists."
L.SALES_TITLE = "Auction House sales"
L.SALES_NONE = "No sales in the last 7 days."
L.SALES_NEW = "New since your last mailbox visit"
L.SALES_EARLIER = "Earlier this week"
L.SALES_MORE = "...and %d more"
L.SALES_TOTAL = "Total this week"
L.SALES_UNKNOWN = "?: the price shows once the auction house's mail of that sale arrives."
