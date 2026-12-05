local _, timmyUI = ...
local ns = timmyUI.Craft

-- English strings (the source of truth). Other locales may override any of these keys.
local L = ns.L

-- General.
L.DATA_FROM_NEWER_VERSION =
	"Your professions data comes from a newer version of TimmyUI; settings changes won't be saved until you update."
L.SAFE_MODE = "The Professions window changed in a way TimmyUI doesn't understand (%s); its recipe list stays off."
L.OPTIONS_IN_COMBAT = "The settings can't open during combat."
L.SELECT_AFTER_COMBAT = "Recipes can't be selected from the compact recipe list during combat."
L.OLD_ADDON_IMPORTED =
	"Craft Forever is now part of TimmyUI (Professions), and your Craft Forever settings were copied over. Remove or disable the Craft Forever addon: until then TimmyUI's Professions part stays off."
L.OLD_ADDON_LOADED =
	"Craft Forever is now part of TimmyUI (Professions). Remove or disable the Craft Forever addon: until then TimmyUI's Professions part stays off."

-- Recipe list.
L.SORT_BUTTON = "Sort: %s"
L.SORT_TITLE = "Sort recipes by"
L.SORT_CATEGORY = "Category"
L.SORT_PROFIT = "Profit"
L.CAPTION_PROFIT = "Profit"
L.NO_RECIPES = "No recipes match."
L.FAVORITE = "Favorite"
L.UNFAVORITE = "Remove from favorites"
L.COST = "Cost"
L.SELLS = "Sells"
L.SOURCE_AUCTION = "AH"
L.SOURCE_VENDOR = "vendor"
L.STALE_NOTE = "Some auction prices are older than %d days."
L.NEEDS_AUCTIONATOR = "Install Auctionator and scan the auction house to price these reagents."

-- Reagents and their costs (the recipe panel).
L.CLICK_REAGENT = "Click to go to its recipe."
L.TOTAL = "Total"
L.PROFIT = "Profit"
L.PRICE_AUCTION = "Auction house"
L.PRICE_AUCTION_AGE = "Auction house, %d days old"
L.PRICE_VENDOR = "Vendor"
L.PRICE_UNKNOWN = "No price known yet"
L.UNTICK_HINT = "Untick it if you have it already: it then costs nothing, in every recipe."
L.UNTICKED = "Unticked: counted as free, in every recipe."
L.SELLS_FOR = "%s sells for %s (%s)."
L.SELLS_UNKNOWN = "No price known yet for %s."
L.NOT_COUNTED = "Not counted (unticked): %s"
L.SEARCH = "Search"
L.SEARCH_TOOLTIP = "Search the auction house with Auctionator for the crafted item and the ticked reagents."
L.SEARCH_FAILED = "Auctionator couldn't search: %s"

-- Options.
L.OPTIONS_LIST = "Recipe list"
L.OPTIONS_RECIPE_PANEL = "Recipe panel"
L.OPTIONS_PRICES = "Prices"
L.OPTION_LIST_OVERLAY = "Use the compact recipe list"
L.OPTION_LIST_OVERLAY_TOOLTIP =
	"Replaces the Professions window's recipe list with a compact list with profits. Off: Blizzard's list."
L.OPTION_SORT_TOOLTIP =
	"Category keeps Blizzard's order; Profit ranks every recipe in one list, the most profitable first."
L.OPTION_SHOW_PROFIT = "Show profits"
L.OPTION_SHOW_PROFIT_TOOLTIP =
	"Each recipe's profit: what the item sells for (the better of vendor and auction house) minus what its reagents cost (the cheaper of vendor and auction house). Enchantments make no item, so theirs is minus the reagents' cost."
L.OPTION_ROW_HEIGHT = "Row height"
L.OPTION_ROW_HEIGHT_TOOLTIP = "Compact rows show more recipes at once."
L.OPTION_ROW_COMPACT = "Compact"
L.OPTION_ROW_NORMAL = "Normal"
L.OPTION_COLOR_DIFFICULTY = "Color recipe names by difficulty"
L.OPTION_COLOR_DIFFICULTY_TOOLTIP =
	"Orange, yellow and green names for recipes that can raise your skill, as in Classic; the others are white."
L.OPTION_SKILL_ICONS = "Show Blizzard's skill-up icons instead"
L.OPTION_SKILL_ICONS_TOOLTIP = "The small skill-up icons of Blizzard's list instead of colored names."
L.OPTION_SHOW_COSTS = "Show reagent costs"
L.OPTION_SHOW_COSTS_TOOLTIP =
	"Under the reagents: each one's price with a tick box, the total and the profit. Untick reagents you already have to leave them out. While this is on, Auctionator's own crafting costs are turned off; turning this off brings them back."
L.OPTION_STALE_DAYS = "Auction prices are old after"
L.OPTION_STALE_DAYS_TOOLTIP = "Profits that use older auction prices are shown dimmed."
L.DAYS_FORMAT = "%d days"
L.OPTION_IGNORE_STALE = "Ignore old auction prices"
L.OPTION_IGNORE_STALE_TOOLTIP = "Treat auction prices older than that as unknown."
L.OPTION_PRICES_TAB = "Prices tab"
L.OPTION_PRICES_TAB_TOOLTIP =
	"Adds a Prices tab under the tabs on the Professions window's right side. It searches any item that can be traded for the last price Auctionator's scans found, and how old it is. Click an item's star to keep it on the tab's first page. These favorites are the auction house's own (the star on an item there): starring or unstarring in either place does both, synced whenever the auction house is open."

-- The Prices tab.
L.TAB_PRICES = "Prices"
L.PRICES_SEARCH = "Search items"
L.PRICES_FAVORITES = "Favorites"
L.PRICES_AH_FULL =
	"The auction house's favorites are full: items you star on the Prices tab stay favorites on the tab only. Unstar some in the auction house to make room."
L.PRICES_RESULTS = "%d items"
L.PRICES_MORE = "%d of %d items: type more to narrow it down"
L.PRICES_NO_FAVORITES = "Search for an item, then click its star to keep it here."
L.PRICES_NO_MATCHES = "No item with an auction price matches."
L.PRICES_NEED_AUCTIONATOR = "Install Auctionator and scan the auction house to see prices here."
L.PRICES_NO_PRICE = "No price"
L.PRICES_TODAY = "today"
L.PRICES_YESTERDAY = "1 day ago"
L.PRICES_DAYS = "%d days ago"
L.PRICES_FAVORITE = "Add to favorites"
L.PRICES_UNFAVORITE = "Remove from favorites"
L.PRICES_HISTORY = "Last 30 days"
L.PRICES_HISTORY_LOW = "Lowest"
L.PRICES_HISTORY_AVERAGE = "Average"
L.PRICES_HISTORY_HIGH = "Highest"
L.PRICES_HISTORY_DAY = "A price on 1 day"
L.PRICES_HISTORY_DAYS = "A price on %d days"
L.PRICES_BACK = "Back"
L.PRICES_UNFAVORITE_TITLE = "Remove from favorites?"
L.PRICES_UNFAVORITE_TEXT =
	"Removing %s from your favorites also deletes the price history saved for it on this computer."
L.PRICES_UNFAVORITE_REMOVE = "Remove"
L.PRICES_CANCEL = "Cancel"
L.PRICES_DETAIL_PRICE = "%s \194\183 %s" -- the last price · how old it is
L.PRICES_DETAIL_NOT_FAVORITE = "Star it to keep its price for the next 30 days."
L.PRICES_DETAIL_NO_HISTORY = "Its prices come as Auctionator scans."
L.PRICES_DETAIL_EMPTY = "No prices kept yet"
L.PRICES_DETAIL_STATS = "Lowest %s     Average %s     Highest %s     %s" -- ..., "A price on N days"
L.PRICES_DETAIL_OLDEST = "30 days ago"
L.PRICES_DETAIL_TODAY = "Today"
L.PRICES_DATE = "%s, %s %d" -- Mon, Dec 1
L.PRICES_WEEKDAYS = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
L.PRICES_MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
L.ITEM_FORMAT = "Item %d"
L.OPTIONS_COOLDOWNS = "Cooldowns"
L.OPTION_COOLDOWN_ALERTS = "Say when cooldowns are ready"
L.OPTION_COOLDOWN_ALERTS_TOOLTIP =
	"A chat line when Mooncloth, a transmute, the Salt Shaker or Essence of Innovation is ready again on any of your characters: once each time, and at login for those that came ready while you were away. A character's cooldowns are known once it has logged in (or opened its profession window) since its last craft."
L.OPTION_COOLDOWNS_TAB = "Cooldowns tab"
L.OPTION_COOLDOWNS_TAB_TOOLTIP =
	"Adds a Cooldowns tab (a pocket watch) under the Prices tab on the Professions window's right side. It lists every character's Mooncloth, transmute, Salt Shaker and Essence of Innovation cooldown, with the time left and when it's ready."
L.OPTION_COOLDOWN_LIST = "Your characters' cooldowns"
L.BUTTON_COOLDOWN_LIST = "Show"
L.OPTION_COOLDOWN_LIST_TOOLTIP =
	"Lists every character's profession cooldowns in chat, with the time left (also /cf cd). /cf cd forget <name> drops a character you deleted (its first name and surname, or a first name for everyone who has it)."

-- Cooldowns.
L.CD_MOONCLOTH = "Mooncloth"
L.CD_TRANSMUTE = "Transmute"
L.CD_SALT_SHAKER = "Salt Shaker"
L.CD_INNOVATION = "Essence of Innovation"
L.CD_READY = "ready"
L.CD_READY_ON = "Ready on %s: %s."
L.CD_LIST = "Profession cooldowns:"
L.CD_NONE =
	"No profession cooldowns known yet. Log in on each character that has one (Mooncloth, transmutes, the Salt Shaker, Essence of Innovation), or open its profession window."
L.CD_DAYS_HOURS = "%d d %d h"
L.CD_DAYS = "%d d"
L.CD_HOURS_MINUTES = "%d h %d min"
L.CD_HOURS = "%d h"
L.CD_MINUTES = "%d min"
L.CD_FORGOT = "Forgot %s's cooldowns."
-- The Cooldowns tab.
L.TAB_COOLDOWNS = "Cooldowns"
L.CD_PAGE_TITLE = "Profession cooldowns"
L.CD_READY_NOW = "Ready"
L.CD_PAGE_NEXT = "Next: %s on %s in %s"
L.CD_PAGE_ALL_READY = "Everything is ready"
L.CD_UNKNOWN_CHARACTER = "No character named %s has cooldowns saved."
