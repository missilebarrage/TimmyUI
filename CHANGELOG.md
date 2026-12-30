# Changelog

## [0.1.23] - 2026-12-30

- **Boss loot reminder** (off; Loot page): in dungeons and raids, each boss with loot left for you is named on
  screen until you take it. A sound plays when you move on without it, and leaving the instance says what you left
  behind. It knows the bosses whose loot is in a chest, and hides a name when you click it.
- Loot council: removed the automatic trading. Opening a trade with a winner no longer puts their items in the
  trade window; you put them in yourself. An item you hand to its winner is still marked "(traded)".
- This version adds a file: restart the game after updating.

## [0.1.22] - 2026-12-27

- `/grey version`: a window with the Grey Tools version of everyone in your raid or party, those with an older
  version at the top, to see who should update. Ask again asks once more. Versions before this one don't answer
  the question; they show with the version they told the group as they joined it, when that was heard.
- BiS Tracker: the lists are Wowhead's guides as of December 26. New ones: raid lists for all three rogue specs,
  a second offensive one (Shockprot) for Protection paladins and an offensive one for Feral tanks. The raid lists
  that changed most: Holy and Retribution paladins, all hunters, Fire and Frost mages, Fury and Protection
  warriors.
- BiS Tracker: where items come from is exact now. Every raid drop on the lists names its boss (or trash), also
  when the loot is in a chest: Signet of Darkhallow is Sonya Darkhallow's, not just The Barrow Deeps'. Chests go by
  their names (Gordok Tribute, Dire Maul North), and Alterac Valley's and Warsong Gulch's rewards say the standing
  they need.
- Fixed in those sources: Maraudon's bosses had each other's names, and Bark of the Scale is Nythus the
  Dreambound's, not Onyxia's.
- This version adds a file: restart the game after updating.

## [0.1.21] - 2026-12-22

- A chat line when there is a newer Grey Tools than yours: "Grey Tools 0.1.22 is out; you have 0.1.21. Update it
  on CurseForge." It learns this from your guild and your group: each copy tells them its version (when you log
  in, and as you join a group), and a newer one answers. **Newer version warning** (on) on the General page.
  Only those with this version or later tell theirs, so the first warnings come with the next release.
- Loot council: **Need** is now **BiS** or **Upgrade**. Raiders pick BiS (best in slot for their main spec),
  Upgrade, OS or Pass; the council's window lists BiS first, then Upgrade, OS and Pass, and counts each on the
  item's line (the winner shows there instead once it's awarded). The log says which. Both get a tie-break roll.
  Raiders on 0.1.20 or older still answer Need: it shows as Need, after the Upgrades, and to them a BiS or an
  Upgrade is a Need.
- Grey Tools' icon is the GREY logo: on the minimap button and in the AddOns list.
- This version adds files: restart the game after updating.

## [0.1.20] - 2026-12-21

- **TimmyUI is now called Grey Tools.** `/grey` opens the settings and takes every command (`/grey lc`,
  `/grey loot`, `/grey bis`, `/grey setup`...); `/timmy` still works. Nothing is lost by updating: settings,
  profiles, lists, the loot council's log and key bindings stay, and the loot council works between raiders on
  either name. In the AddOns folder it is still called TimmyUI.
- `/tui` is gone: use `/grey` with the same words, in your macros too (`/grey trinkets pause`).

## [0.1.19] - 2026-12-18

- Loot council: in a raid instance where the loot council runs, the raid leader and the assistants get a
  warning while master loot is off: as they come in, as the loot method changes, and after a fight (at most
  every 5 minutes) until it's on. The leader's **Turn on** gives master loot to whoever runs the loot council.
  **Master loot warning** (on) on the Loot page switches it off. Assistants learn who runs it from that
  raider's TimmyUI, which needs this version too.

## [0.1.18] - 2026-12-18

- BiS Tracker: the lists of Wowhead's WoW: Forever guides as of December 18. New raid lists for Fury warriors,
  Discipline and Holy priests, Restoration shamans, Demonology warlocks (fire and shadow) and Enhancement shamans
  (one for each side), and 13 other raid lists with new items. Lists you picked, and your changes to them, stay.
- BiS Tracker: the guides' lists can't be changed any more. **New list** makes one of your own, a copy of the list
  shown, with a name you give it; yours can be changed slot by slot (with alternatives), renamed and deleted.
  Changes you had made to a guide's list are kept as a list of yours, named after it ("Arcane Raid BiS,
  edited"), and in use if that list was.
- BiS Tracker: where 45 more of the guides' items come from, most of them the new raids': their boss, chest or
  raid. The raid sets' gloves tokens drop from Ravus in The Barrow Deeps, not in Hyjal Summit; where the leggings
  tokens drop isn't known yet. 11 of the guides' items still have no known source anywhere.

## [0.1.17] - 2026-12-17

- Loot council: council members can award items too, not only the master looter. Click a raider in the Loot
  Council window, then **Award** (or **Clear award**). The pick goes through the master looter's TimmyUI, so
  the master looter needs this version as well.
- Loot council: a raid warning says who won each item, such as "Wren Holt won [Arcanist Boots]", from whoever
  awarded it (or from the master looter, when only they may send raid warnings). During a boss fight it waits
  until the fight is over. **Announce winners** (Loot settings, on) switches it off.
- Loot council: a permanent **Log** of who won what in every session from now on, in a window of its own (the
  Log button in the Loot Council window, or `/timmy lc log`), with a search for raiders, items, bosses and
  instances. It's kept after a session ends, for all your characters.
- Loot council: the council sees which items were already traded to their winners.
- Loot council: what you miss during a /reload or a disconnect (items, winners) now arrives when you're back,
  and someone who joins mid-raid gets every item (one taken out of the session used to hide those after it).
  Someone joining, or a long Sync, no longer holds up new items and awards.
- This version adds files: restart the game after updating.

## [0.1.16] - 2026-12-16

- Buffs: the list window has a **padlock**. While it's locked, a click on an item doesn't use it, so no elixir,
  food or oil is wasted by accident; buffs you cast yourself still work. It's locked outside dungeons and raids
  and unlocked in them, and a click on the padlock switches it.

## [0.1.15] - 2026-12-15

- **BiS Tracker** (`/timmy bis`): a window with your whole best in slot list, each item with where it comes
  from (boss and instance, quest, vendor, reputation, profession, world drop) and a tick once you have it.
  It starts from one of the lists of Wowhead's WoW: Forever guides for your class: 72 lists over all specs
  (raid, pre-raid or both, many with a budget one or variants).
- BiS Tracker: in a dungeon or a raid, what you can still get there lights up, and a line says how many. A
  raid set's piece counts as its token, so it lights up where the token drops.
- BiS Tracker: click a slot to change it. Type any item ID (or Shift-click an item) and it shows where that
  comes from too, or pick from the guide's ranking for the slot. **Alt** adds alternatives, shown under the
  slot's item. Each list keeps your changes; **Reset** brings the guide's back.
- Trinkets: a **Spacing** slider for the bar, the space between the two trinkets: 0 to 40 pixels, or type a
  number. They are real screen pixels: 1 is 1 whatever the bar's size and the UI scale, so the space no
  longer grows with the bar's size. A bar you already have starts with about the space it had.
- This version adds files: restart the game after updating.

## [0.1.14] - 2026-12-15

- Settings window: the sidebar's sections fold. They start folded; a click on a section's name shows or
  hides its pages, and opening a page from elsewhere unfolds its section.
- Settings window: a slightly darker background.
- Settings window: each section of a page has a **Defaults** button by its title. It asks, then puts that
  section's settings back to their defaults and its frame to its usual spot.

## [0.1.13] - 2026-12-15

- Buffs: at the auction house, with Auctionator, the list window has a **Shop** button. It searches for
  everything the list in use wants you to carry (items with every alternative, oils and stones, potions)
  in Auctionator's Shopping tab, like the professions window's Search button. This version adds a file:
  restart the game after updating.

## [0.1.12] - 2026-12-11

- Loot council: the raider's window shows a drop at a time (one corpse's items), with **Back** and **Next**
  arrows through the run's drops and your answers to them, to change until an item is awarded. It opens at
  the first drop you haven't seen; while another one waits, Next lights up and Submit goes on to it.
- Loot council: the first time in a play session that you are in a raid instance as the raid leader (or the
  master looter), a small window asks whether to run the loot council, with the setting's switch. A
  `/reload` or another raid doesn't ask again; logging in again does.
- Loot council: raiders have nothing to turn on (checked for new installs and installs from before the loot
  council); only the master looter turns on Run the loot council.
- After an update installed while the game was running, a `/reload` can't load the files it adds (the game
  loads new files only at a restart): chat now says to restart the game, and the loot council's commands
  and buttons say so too instead of doing nothing. This version adds one: restart the game after updating.
- Removed **Auction sales on the minimap** (Mail): it wasn't reliable. Its setting and each character's
  saved sales are deleted.

## [0.1.11] - 2026-12-11

- Loot council: **OS** (off-spec) next to Need and Pass. The council's window lists OS answers after the
  Needs, each with its own tie-break roll, and the item's line counts them. Everyone needs this version:
  TimmyUI 0.1.10 and older has no OS button and shows an OS answer as no answer.
- Loot council: the council's window is now called **Loot Council**, and filters its items by where they
  dropped: each instance (out in the world, the zone) with how many items; Other for those added from
  bags. The master looter's TimmyUI records where each item dropped; from 0.1.10 and older, every item is
  under Other.
- `/timmy lc` opens or closes the Loot Council window (as `/tui council` does); `/timmy lc test` starts a
  sample session.

## [0.1.10] - 2026-12-11

- Loot council: the raider's window opens with only the new drops, nothing picked and no notes. Need, Pass
  and notes go to the raid with the new **Submit** button, which closes the window; its X closes it without
  sending them. A note being typed no longer jumps to a new drop's row. `/tui loot` still lists every item,
  to answer one you skipped or change an answer.

## [0.1.9] - 2026-12-10

- New **Loot Council** (Dungeons & Raids > Loot), for master loot raids where everyone runs TimmyUI:
  - **Run the loot council** (off): as master looter, the items you loot at or above the threshold go
    to the raid for Need or Pass, with a note. One session holds the whole run.
  - **Loot council popups** (on): a raider's window with each item, what you wear there and its item
    level difference, Need, Pass and a note; `/tui loot`.
  - The council's window (`/tui council`): every item with each raider's answer, a hidden tie-break roll,
    their gear against the drop and their note. The master looter awards with a right-click; everyone
    sees the winner. The raid leader or master looter picks the council.
  - Opening a trade with a winner puts their items in the trade window. The holder sees each item's
    trade time left.
  - `/tui council test`: a sample session, only on your screen.

## [0.1.8] - 2026-12-09

- Buffs > Lists: **Add item** (was Add entry) sits right under the list's items, and **Add potion**
  right under its potions.
- Buffs: the counter's right-click switches the list in use without changing what the profile uses
  in dungeons and raids (it changed those ticks). Entering a dungeon or a raid switches to the profile's
  list for there; the right-click menu marks each list with where the profile uses it.

## [0.1.7] - 2026-12-09

- Buffs: the counter no longer disappears for players who have one of the buffs the game always
  keeps from addons; those buffs are left out of the count instead. With nothing to count (no list
  picked, nobody to give a buff) it now shows 0/0, so you can right-click it to pick a list. In Move
  mode its box says "Buffs (in dungeons and raids)" unless Show it everywhere is on, and `/tui
  status` says why the counter is hidden, if it is.

## [0.1.6] - 2026-12-08

- Buffs: each list has **Potions**, items you want in your bags rather than on you (mana potions,
  Dark and Demonic Runes, Spellblasting potions...). The checklist window shows them in a section
  at its end, ticked while you have any, with the same bags and banks counts. They never count as
  buffs, and clicking one doesn't drink it. Edit them under the entries on the Lists tab (**Add
  potion**). Every built-in preset has its spec's; your lists still named after a preset get that
  preset's, once. Export text carries them.
- The checklist window grows to fit a raid's whole list before it scrolls (it stopped at about 17
  rows), up to 70% of the screen's height.
- New **Guild** page:
  - **Search and filters** (off): on the guild roster, a search box for part of a name and, in place of
    Show Offline Members, a Filters button: everyone, online or offline, and any classes. Clicking a
    member opens them as in the roster (rank, notes, the right-click menu).
  - **Keep a changelog** (off): who joined your guild and who left it, also while you were offline, with
    who removed or invited them as far as the game's log knows. It shows at login when something
    happened while you were away; the full changelog is a tab of the guild window, below Info, and
    `/tui guild`.
- General > **Minimap button** (on): Timmy on the minimap; a click opens the settings, a drag moves
  it along the edge. With EllesmereUI's minimap it is in the group of addon buttons.
- Mail: with EllesmereUI's minimap, the auction sales icon no longer disappears into its group of
  addon buttons.

## [0.1.5] - 2026-12-08

- Buffs: the counter opens a window of its own in the middle of the screen (it was a popover
  beside the counter); drag it where you like. Its rows are in three sections: self buffs, party
  buffs, items. Each item shows how many you have in your bags; the button beside the X switches
  that to your banks (your bank and the Warbank together), remembered in your profile. A weapon
  oil or stone has its hand after its name.

## [0.1.4] - 2026-12-08

- Professions > Cooldowns: **Countdown in chat** (off), as the daily reset's: "Mooncloth on Tim
  Ashvale ready in 10 minutes." 1 hour, 30, 10, 5 and 1 minute before each cooldown is ready, then
  the ready line. **Reminder at login** (off): at the first login of a session, a window with every
  character's cooldowns that are ready or will be within 8 hours.

## [0.1.3] - 2026-12-07

- Settings: the help paragraphs at the top of the Messages, Lists, Rotation, Labels, Performance
  and Profiles tabs are gone, every page's description is one line, the setup wizard's welcome
  page is a single line, and every setting's tooltip is a line or two. Pointing at an empty IDs
  box says to separate IDs with commas. The README keeps the details.
- Professions > Cooldowns tab: each cooldown's gold per day (its craft's profit over the days
  between two; a transmute cooldown counts the best transmute that character knows) and, under
  the list, the total across all your characters. Point at a cooldown for its craft, cost, sell
  price and profit.

## [0.1.2] - 2026-12-06

- Buffs: the lists are each profile's own, with its picks for dungeons and raids. Characters
  sharing a profile share its lists, switching profiles switches them, New profile and Copy from
  bring them along, and Reset leaves none (its confirmation says so). The Lists tab reads "This
  profile uses it in:". Lists from before go to the profiles of the characters that had picked
  one, with their picks (to every profile if none had); nothing is lost.
- XP bar: the quests ready to turn in (pointing at the orange part) show each quest's zone after
  its name, as the quest log groups them.

## [0.1.1] - 2026-12-05

- Professions > Prices: your favorites are the auction house's own favorites (the star on an item
  there), kept the same whenever the auction house is open. Starring or unstarring in either place
  does both; a star on the Prices tab while it's closed reaches it the next time you open it, and
  items starred there join the tab. An item unstarred in the auction house keeps its price history.
- Profession cooldowns: characters are named with their first name and surname on WoW Forever
  (the Cooldowns tab, `/cf cd` and the ready lines), alts saved before included.
  `/cf cd forget <name>` takes the full name; a first name alone still drops everyone who has it.

## [0.1.0] - 2026-12-05

First version of TimmyUI (it began as StatusText Forever). Licensed GPL-3.0.

- Settings: a window of its own (`/timmy`) in EllesmereUI's options look (its Clean style, its
  accent and Expressway font while EllesmereUI is loaded): the pages by group in a sidebar, two
  settings to a row with help on each, tabs for the Messages, Labels and Lists editors, Reload UI
  and Close. It won't open in combat and closes when a fight starts. Esc > Options > AddOns >
  TimmyUI has a button that opens it; `/tui` and `/cf` open it too.
- Profiles: the settings, frame positions, alert messages and Professions settings saved by name,
  one per character (several can share one), switched at once from the settings window or with
  `/tui profile <name>`. New profile (a copy of the one in use), Copy from, Reset, Delete, the
  profile for new characters, and every known character's profile in one list. Settings from
  before are the Default profile.
- Every feature starts off on a new install, and a setup wizard (after the first loading screen,
  out of combat) lists them on cards to pick from; Finish switches the picked ones on at once.
  `/timmy setup` brings it back. Installs from before keep their settings.
- General: one font (the game's, SharedMedia or EllesmereUI) for all of TimmyUI's text.
- Alerts: a movable feed of alerts: +Combat/-Combat, and your own messages when chosen
  buffs are gained (works in combat) or expire (a buff that expires during combat is
  announced when combat ends), and when a spell or item (potion, trinket) comes off cooldown
  (works in combat). A sound per message (EllesmereUI's or SharedMedia's), in combat too: buff
  messages' sounds are played by the game itself when the buff lands or leaves. Range
  messages: when a spell fails out of range, one line with the spell's icon and how far too
  far you are ("3 yd"), kept up to date as you move until the spell reaches, when it goes: worked out from the game's range checks and
  your movement (about half a yard off in the open world; 5-yard steps in dungeons and raids,
  where the game hides your position). Timing, size, outline,
  icons and layout settings.
- PvP: kill feed in its own movable frame.
- Flight Path: labels on the flight master's map: what players call each flight point
  (WPL, EPL, STV, SW...), the one you are at in green, kept apart in crowded spots; size
  setting; your own label for any flight point (Flight Path's Labels tab). Flight departures
  announced in party chat with the flight time and arrival.
- Waypoints: /way (TomTom's syntax and more) or Shift+click on the world map (an icon or a spot)
  puts a marker on the world map and an arrow on the screen that leads you there with the
  distance; it follows the game's own map pin and answers TomTom's waypoint call for Questie and
  TimmyTools while TomTom isn't loaded. As a ghost it leads you to your corpse, and goes once you
  are alive again.
- Misc: mute Lua errors, warnings and "AddOn blocked" messages. A Sit button
  (the same as /sit) while you have the Campfire Nearby buff and stand still, out of combat: it counts down the
  minute of sitting, and lists the campfire's buffs once you have sat there. A daily reset
  countdown in chat: an hour before the reset, then 30, 10, 5 and 1 minute before, and when it
  happens.
- Tooltips: the game's ID on tooltips (items, spells and buffs, NPCs, quests, currencies,
  achievements, mounts, objects and the rest), each kind with its own switch.
- Quests (Shift while talking to an NPC to do it yourself): auto accept
  quests from NPCs and party members, auto complete finished quests (reward choices and quests
  that cost money are left to you), auto share each quest you accept with your party, one at a
  time.
- XP Bar: below the level cap, a bar of your XP with the done quests' XP (orange) and rested
  XP (blue) after it; your level, XP, what the level still needs and how far you are (and
  where handing in the done quests would take you) on it; the time at this level and this
  session above it; when you'll level at this session's XP per hour, and the done quests' and
  rested XP as shares of the level, below it. Pointing at the orange part lists the done quests
  with their XP and the total. Movable, with a width setting (the texts keep to its corners). While it's on, the game's own XP bar
  is out of sight (the reputation bar isn't touched), and back when it's off.
- Dungeons: announce your instance resets in party (or raid) chat. DungeonJournal's Dungeon
  Tracker in a modern, EllesmereUI-style look: see-through (background opacity setting), TimmyUI's
  font, accent-colored title, plain close and reset buttons, a green tick on killed bosses.
- Buffs: a counter of the buffs on you out of those you could have (such as 6/8) in dungeons and
  raids: class buffs someone in the group can give you (by class, level, party), one blessing
  per paladin, and your list's items, weapon oils and buffs. Click it for what's missing and who
  gives it; click a row to use the item, oil the weapon or cast your own buff. Lists (one for
  dungeons, one for raids, per character) with their own party buff choices; export and import
  as text; built-in Dungeon and Raid presets for every class and spec from Wowhead's Forever
  consumable guides, checked against Method's and Warcraft Tavern's (a mage's with the mage
  scrolls). Oils and stones are told apart from Forever's imbues (poisons, Spellstones, a
  shaman's Windfury Weapon) on the same hand, and an entry counts only what fits the weapon in
  hand (a staff's imbue scroll, a weightstone on a blunt weapon). Scrolls of Intellect, Spirit
  and Stamina are left out while the stronger class buff of their stat is on you or someone in
  the group can give it (a Scroll of Spirit with a priest's Divine Spirit). Hidden in combat and
  boss encounters.
- Loot: a compact see-through loot roll panel, a row per item with its choice counts (1x Need, 3x
  Greed, 1x Pass), and its winner beside them once the roll is over; click a row for who rolled
  what, or switch on Show all rolls. Grows down or up; text size and width settings. Rows leave a
  set time after their roll ends (20 s by default); Shift + drag moves the panel. A dice button
  sits above the rows, with or without rolls: click it for this instance's loot in a popover in
  EllesmereUI's look, the gold each player earned from what they won (most first, with a reset
  button), then every roll; it opens towards the side of the screen with room. Right-click the
  dice to hide it until the next dungeon or raid. Remember bind
  confirmations: an item you confirmed once ("Looting this item will bind it to you", looting or
  rolling Need/Greed in a group) is looted or rolled on without asking after that. The game's loot
  roll popup shows what the item is worth under its name: its Auctionator price, or a vendor's
  (marked) when that is more, for bind-on-pickup items, or without an auction price.
- Move the feeds in Blizzard's Edit Mode or with /tui move; arrow keys nudge. A line down the
  middle of the screen shows meanwhile, and a frame dropped near it snaps onto it, centred.
- Mail: the inbox's Open All takes only mail the game sent (auction house, NPCs); mail from
  players stays for you to open. Auction sales on the minimap: an Auction House icon while your
  auctions have sold since your last mailbox visit, listing the week's sales with their prices
  (exact once the sale's mail arrives) and their total; in EllesmereUI's row of minimap icons
  after the calendar, or before the game's mail icon.
- Trinkets: the core of Forever Trinket Menu in TimmyUI's look (off while that addon is enabled).
  A bar with your two trinkets: click or a key (Key Bindings > TimmyUI) to use one, cooldowns,
  keys, ready flash; layout, size, opacity in and out of combat, always or only in or out of
  combat, Shift+drag. A list of your trinkets on hover (or with Shift, or on right-click): click
  to put one on, classic clicks, Alt+click for the rotation, Shift+click to link or hide, keep
  places; item tooltips off unless picked (they covered the list). Swaps wait for the end of a fight, a cast or death (shown on the slot; right-click
  cancels), refused ones are retried, bind-on-equip ones go through the game's question. A
  rotation per slot and character (Priority, Keep until used, its own delay, waiting for the
  effect, the other slot, pause and resume, Alt+right-click) with saved queues shared by all
  characters. Ready alerts: an icon in the middle, a sound, a flash, a chat line, a "soon"
  warning.
- Settings window: the sidebar's list scrolls once it is longer than the window, and the page
  opened shows its row.
- Professions (formerly the Craft Forever addon): a compact recipe list with every craft's profit,
  clickable reagents and a reagent cost panel with Auctionator search, for every profession.
  A Prices tab at the bottom of the window's right-side tabs: search any tradeable item for
  Auctionator's last price and its age, and star favorites to see them without searching; each
  favorite's price is kept for 30 days (for each auction house), its lowest, average and
  highest shown in its tooltip; click an item for its page with a line graph of those days,
  their lowest, average and highest, and the list of days (kept per auction house: on WoW Forever
  the ruleset and faction, as the realm name the game gives there changes or is empty). Unstarring an item asks first when
  it has a price history, which goes with it. Craft Forever's settings are copied over once. All your characters' cooldowns (Mooncloth,
  transmutes, the Salt Shaker, Essence of Innovation): a chat line when one is ready, `/cf cd`
  for the list, and a Cooldowns tab under the Prices tab that lists them with the time left and
  when each is ready.
- Performance: every installed addon's memory, highest first, with the total; counted while
  the page is open (every 15 s) or on Refresh.
