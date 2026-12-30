# Grey Tools

Useful UI elements, quality of life and helper features for WoW Forever, in one addon. No
libraries, no dependencies, works with any UI. Settings: `/grey`, in a window of its own.

Grey Tools was called TimmyUI until version 0.1.19. Its folder and saved settings keep that name, so updating
loses nothing; `/timmy` still works, and a raid's loot council works across both names.

After updating Grey Tools while the game is running, restart the game: a `/reload` doesn't load files an
update adds (chat says so when that happened).

## Works on its own

Grey Tools needs nothing but the game. These addons are optional; when one is installed, Grey Tools
makes use of it:

- **EllesmereUI**: the settings window and Grey Tools' panels take its accent colour and Expressway
  font, its font and alert sounds join Grey Tools' lists, and the minimap button joins its group of
  addon buttons.
- **SharedMedia** packs (LibSharedMedia-3.0): their fonts and sounds join Grey Tools' lists.
- **Auctionator**: prices on loot roll popups and in the loot history, the buff list's Shop button,
  and the Professions part's profits and Prices tab.
- **DungeonJournal**: the Modern Dungeon Tracker style.
- **Forever Trinket Menu**: while it is enabled, Grey Tools' own trinket bar stays off.

## Settings

`/grey` opens Grey Tools' settings window, in a clean, flat look modeled on EllesmereUI's options (square
corners, thin borders; with EllesmereUI loaded, its accent colour and Expressway font). The sidebar
lists the pages by section (Alerts & Combat, Travel, Questing, Dungeons & Raids, Social, Economy,
Interface) under three shortcuts, **Setup Wizard**, **Move Frames** and **Profiles**. Sections start
folded: click a section's name to show its pages, and again to hide them; opening a page from elsewhere
(a command, a button) unfolds its section. The list scrolls when it is longer than the window. A page's
settings sit two to a row; point at one for what it does. Each section of a page has a **Defaults**
button by its title: it asks, then puts that section's settings back to their defaults (most features:
off) and its frame, if it has one, to its usual spot; your lists, messages, labels and the like stay.
Pages with an editor have tabs: Alerts (**Messages**), Flight Path (**Labels**), Buffs (**Lists**).
Every change applies at once; **Reload UI** is there for the rare one that needs it. The window won't
open in combat and closes when a fight starts; Escape closes it and you can drag it by its empty parts.
Esc > Options > AddOns > Grey Tools has a button that opens it.

**Profiles** (the sidebar's Profiles row): your settings saved by name. A profile holds every
setting in the window, the frame positions, the alert messages, the buff lists and the
Professions settings; each character uses one, and several can share one. Pick this character's profile and it applies
at once; **New profile** copies the one in use under this character's name (rename it in the
box), **Copy from...** fills it from another, **Reset** puts it back to the defaults and
**Delete** removes it (each asks first). **New characters use** sets the profile of a character
that hasn't picked one, and the list of your other characters (once they have logged in) sets
theirs. `/grey profile` names yours; `/grey profile <name>` switches. Flight path labels, remembered binds,
waypoints and saved prices belong to the whole account. Settings from before
profiles are the **Default** profile, used by every character until you pick another.

Every feature starts **off** on a new install, but for the minimap button. Half a second after the first loading screen (out
of combat) the **setup wizard** lists them on cards by group: tick the ones you want (point at
one to read what it does; Check All and Uncheck All per card) and click **Finish**: they switch
on at once, no reload. Nothing changes before Finish; **Skip setup** leaves everything as it is.
`/grey setup` (or Setup Wizard in the window) brings it back, ticked as things are, to switch
features on or off. An install from before keeps its settings and gets no wizard.

## General

**Font**: one font for all of Grey Tools' text: the alerts and kill feeds, the loot roll panel,
flight path labels, the price on loot roll popups, the Professions recipe list and costs, and
the boxes shown while moving frames. Each keeps its own text size; the settings window uses this
font too, or Expressway when an addon such as EllesmereUI shares it. Pick the game's standard
font or another of the game's fonts, any font other addons share through SharedMedia, or (with
EllesmereUI loaded) **EllesmereUI font**, which follows the font chosen there. Picking one shows
samples straight away.

**Minimap button** (on): a button with the GREY logo on the edge of the minimap. Click to open the settings, again to
close them; drag to move the button along the edge (round or square), kept in your profile. With
EllesmereUI's minimap it is in the group of addon buttons like any other, as soon as it is switched
on; EllesmereUI's minimap options can put it on the row instead.

**Newer version warning** (on): a chat line when there is a newer release of Grey Tools: "Grey Tools 0.1.22 is
out; you have 0.1.21. Update it on CurseForge." Grey Tools can't look online, so it learns this from others who
have it: each copy tells your guild its version when you log in, and your group when you join one, over the
game's hidden addon channel; one that is newer answers someone older. The line names the newest version heard,
once for each newer version in a play session. Test and development builds never count as newer. Your version
is told to others even with the warning off.

`/grey version` opens a window with the Grey Tools version of everyone in your raid or party, to see who should
update: those with an older version first (the oldest at the top), then those up to date, test builds, and who
didn't answer. It asks the group as it opens; the rows fill in over a few seconds, and **Ask again** asks once
more. Versions before 0.1.22 don't know the question: they show with the version they told the group as they
joined it or logged in, when your Grey Tools heard it, else under No answer with those who don't have it.

## Alerts

A movable feed of alerts near your character:

- **+Combat** when combat starts and **-Combat** when it ends.
- Your own messages when a chosen buff is **gained** (for example when you get Power
  Infusion, or a weapon enchant such as Revelation procs) or **expires** (for example Arcane
  Intellect falling off), or when a spell or item comes **off cooldown** and can be used
  again (Spell ready, Item ready: a potion, a trinket; in combat too, and the global cooldown
  doesn't count). Set them up on **Alerts > Messages**: pick the event, enter spell IDs
  (item IDs for Item ready; several with commas), type the message, pick a color, and pick a
  **sound** with the speaker (the game's own sounds, plus EllesmereUI's alert sounds and any
  shared through SharedMedia when those are installed; none by default). Sounds play in combat too: a buff message's sound is played by the game
  itself the moment the buff lands on you (or leaves you), even while addons can't see auras;
  the other messages play theirs as they show. A sound changed during a fight starts working
  when the fight ends.
- **Range**: a message when a spell fails because its target is out of range: the spell's icon
  and how far too far you are, such as "3 yd" (with Show icons off, your message's text comes
  first: "Out of range: 3 yd"). It's one line, kept up to date as you move, in combat too. When
  the spell reaches, the line goes. It also fades when you change target, or 10 seconds after
  your last failed cast. Add it on **Alerts > Messages** with
  When = Range; no IDs needed. The game doesn't tell addons the distance to an enemy, only yes
  or no to "within N yards?" for items, your spells and the follow and duel distances. So while
  you have a target, Grey Tools reads those answers ten times a second and combines them with your
  own position as you move (the method of the Distance to Target addon): in the open world
  that's about half a yard off once you've moved a few steps (less sure before that). In
  dungeons and raids the game hides your position, so there it's a 5-yard step such as
  "5-10 yd". Party and raid members in the open world are measured exactly. (EllesmereUI's
  "Target Distance Text" shows a distance all the time; this shows only when a cast fails,
  against that spell's range.)
- Settings for how long messages show and fade, text size, outline, icons and layout (the
  font is on the General page).

In combat the game hides aura data from addons. Buff-gained messages are drawn by Blizzard's
own aura display, faded by the buff's age; a buff that expires during combat is announced as
soon as combat ends. New buff messages land right under the feed's center line.

## PvP

**Kill feed** (off until switched on): your killing blows on other players in a frame of its
own, as `[class icon] You ⚔ Victim` with class colors, each new kill below the last. Your pet's
killing blows count.

## Trinkets

**Trinket bar** (off until switched on; **Trinkets** page, in the Alerts & Combat group): the core
of the Forever Trinket Menu addon, in Grey Tools' flat look. It stays off while Forever
Trinket Menu is enabled (the two would fight over your trinkets): disable that addon to use it.

- **The bar**: your two trinkets, top then bottom. Click one, or press its key (Esc > Options >
  Keybindings > Grey Tools), to use it; the right button never uses it. Each shows its cooldown
  with Grey Tools' numbers, the key that uses it (its own, or that of an action bar button with
  the trinket or a `/use 13` / `/use 14` macro: the game's bars, EllesmereUI's, Bartender4's,
  Dominos' and ElvUI's) and a flash when it is ready. Horizontal or vertical, size, opacity out
  of combat and in combat (full while you point at it), the space between the two (0 to 40 pixels
  of your screen, exactly, whatever the bar's size and the UI scale), a background, always or only
  in or out of combat. Shift+drag moves it (unless locked); so do `/grey move` and Edit Mode.
- **The list**: point at a slot (or only with Shift held, or right-click it) for a list of your
  trinkets, the slot's first, then by name (or each keeping its place). Click one to put it on;
  with classic clicks, left-click puts it in the top slot and right-click in the bottom one.
  Alt+click adds it to the slot's rotation (its place shows on it) or takes it out. Shift+click
  links it in chat, or hides it from the lists (hold Shift over them to see hidden ones).
  Columns, the side it opens to (auto: away from the edge of the screen), size, worn trinkets
  shown or not, and item tooltips (off unless picked: they cover the list).
- **Swaps**: out of combat a trinket goes on at once. In combat (trinkets can't change then),
  dead, or during a cast, the swap waits: the slot shows the incoming trinket, right-click
  cancels it, and it goes on as soon as the game allows. A swap the game refuses is tried again
  for a while. A trinket that binds when equipped goes on only through the game's own question.
- **Rotation**: each slot can have a list of trinkets, best first (Trinkets > Rotation tab, or
  Alt+click in the list), and the rotation keeps the best ready one on: 30 s or less left counts
  as ready; a ready trinket stays until you use it, unless one higher up is marked **Priority**;
  one you put on yourself that isn't in the list, or one marked **Keep until used**, stays until
  used (Alt+right-click the slot, or click its lock, to let it go); a used trinket stays on while
  its buff or totem lasts (at most 3 minutes) and for its delay; the other slot takes the swap
  when that keeps a ready trinket usable. In combat the swap waits for the end of the fight.
  Each character has its own lists; **saved queues** (up to 10) are shared by all of them.
  Alt+right-click a slot starts or stops its rotation; `/grey trinkets pause|resume [top|bottom]`
  for macros.
- **Ready alerts**: a ready trinket's icon in the middle of the screen, a sound (from the same
  list as your messages'), its button flashing, and a chat line if you like; "Ready soon" warns
  a set number of seconds earlier, fainter and without a sound.

EllesmereUI shows trinket cooldowns in its Cooldown Manager and makes `/use 13` macros; it has no
trinket swapping, queue or rotation.

## Flight Path

**Flight path labels**: a short label on every flight point on the flight master's map
(the node map and the zoomable flight map) saying what players call it: mostly the zone (WPL,
EPL, STV, WF, DW), cities and well-known towns by their own name (SW, IF, DARN, BB, SS, TM, RAT,
THER, XR). Where a zone has two flight points, the main one gets the zone (FER) and the other its
town (THAL). The flight point you are at is green; in crowded spots a label moves below, right
or left of its node instead of covering another. **Flight label size** sets the text size.
The Flight Path page's **Labels** tab (or its **Customize** button) lists your faction's flight points by
continent and zone, each with its default label in gray: type your own (up to 6 letters) to use
it instead, clear the box to go back. Labels follow the flight point itself, so they work in
any game language.

**Announce flight departures** (off): when you take a flight while in a group, party chat hears
where you are flying, about how long it takes and when you land by your clock: `Flying to Booty
Bay, Stranglethorn (~4:04, ETA 22:33).` The time adds up the legs of the route the game picked,
each from the length of the game's own flight path; checked against flights flown, a leg is
almost always within a second. Nothing is said if the flight doesn't start.

## Waypoints

**/way** (off): TomTom's simple use, without TomTom. `/way 42.5 61.3 Hogger` (in your zone),
`/way Elwynn Forest 42.5 61.3 Hogger` or `/way #1429 42.5 61.3 Hogger` (Wowhead's form) sets a
waypoint:

- a marker in the game's map-pin look on the world map, on the zone's map and the continent's
  (it only marks the spot: the mouse goes through it to the map and the icons under it);
- an arrow on the screen that points the way, green when you face it, yellow when it is to the
  side, red when it is behind you, with the waypoint's name and distance under it ("In Darkshore"
  when no direction can be given: another continent, an instance).

**Shift+click on the world map** (on, switchable) sets the waypoint too. On an icon it goes to the
icon: named by Questie's icons themselves, by the game's and most addons' tooltips, and by Leatrix
Maps' own tooltips (its dungeon entrances, flight points, boats); EllesmereUI's travel pins give it
no name. Elsewhere it goes to the spot clicked, and on a continent's map to the map of the zone
under it. A click only: a Shift+drag still pans a zoomed map. Not while typing in chat (Shift+click
links things there), and not on the game's own map pin (its Shift+click shares it; the arrow
follows it anyway) or on another addon's map laid over the world map (Leatrix's dungeon maps).
The icons keep their own click: Questie's quest givers also ask whether to hide the quest
(Ctrl+click them for just the waypoint), Leatrix's dungeon icons open their map.

**Lead to your corpse** (on, switchable): once you release your spirit, your corpse is the waypoint
("Your corpse") and the arrow leads you back, also when it lies in the next zone. Alive again (at
your corpse, at a spirit healer or brought back by someone), it removes itself and your waypoint from
before comes back. The world map shows the game's own corpse icon.

Get within 10 yards and it says so and goes. Right-click the arrow (or `/way clear`, or TomTom's
`/way reset all`) to remove it, left-click it for the world map. `/way` alone says where you are, as a /way line to share. One
waypoint at a time; each character's is kept over /reload. Coordinates can be written "42.5 61.3",
"42.5, 61.3", "42,61", "42,5 61,3" (decimal commas) or "(42.5, 61.3)"; a zone by its name in any
case, the start of it or a part of it (it asks when that fits several), or what players call it
(SW, IF, UC, TB, STV, EPL, WPL, 1K, WF, DW). Flying over the waypoint on a flight path doesn't count
as arriving.

The arrow also leads to the game's own map pin (Ctrl+click on the world map, a [Map Pin] link), also
one placed before you logged in, and to waypoints that addons set through TomTom's waypoint call,
such as Questie's "Set TomTom Target" and TimmyTools' cave entrances: Grey Tools answers that call
while TomTom isn't loaded and waypoints are on (off, those addons do what they do without TomTom).
On the game's pin the map shows the game's own pin; removing the arrow (or arriving) leaves that pin
on the map, and Ctrl+clicking it removes it. With TomTom loaded, /way stays TomTom's and this part
of Grey Tools stays off. Move the arrow with `/grey move` or
in Edit Mode; Waypoints > Reset puts it back.

## Misc

**Mute Lua errors** (off): keeps Lua errors, Lua warnings and "AddOn blocked" messages off the
screen without logging them. It starts when Grey Tools loads, so errors of addons that load
earlier still show; if BugGrabber is enabled it still collects them.

**Sit button at campfires** (off): while you have the **Campfire Nearby** buff, stand still and
aren't in combat, a **Sit** button shows; clicking it is the same as typing `/sit`. While you
sit, the button is disabled and counts down the minute until the camp's benefits arrive.
Pointing at it says "Sit" and, once you have sat at that campfire, lists the buffs it gives (the
game doesn't tell addons which camp features are near a fire before that). It hides while you
move, during combat and when you walk away. Move it with `/grey move` or in Edit Mode; Misc >
Reset puts it back under the middle of the screen.

**Daily reset countdown** (off): chat lines before the daily reset: an hour before it, then 30,
10, 5 and 1 minute before, and when it happens (`Daily reset in 10 minutes.`, `Daily reset
now.`). The time comes from the game's own reset timer, so it's right on any realm and across
daylight saving time. A line due during a fight comes when the fight ends, with the time left
then. **Next reset > Show** says how long until the next one, and at what time.

## Guild

**Search and filters** (off), on the guild window's roster:

- A search box at the top right. Type part of a name (first name or surname) and the roster shows
  only the members with it. The X or Escape clears it, and so does leaving the roster.
- A **Filters** button in place of Show Offline Members: everyone, who's online or who's offline, and
  the classes to show (tick as many as you like; none is all of them), each with how many there are.
  The button says what is filtered; **Clear** takes it all off. Filters stay until you clear them or
  reload; the game itself remembers Everyone or Online.

The members that fit show in the roster's own columns and order. A click on one is a click on that
member in the roster: the detail window with their rank and notes, or with the right button the
menu. In combat they show but can't be clicked, and during boss fights, when the game hides guild
names from addons, the roster is the game's own. The game's list is never changed, so promoting,
notes and removing work as before.

**Keep a changelog** (off): who joined your guild and who left it, also while you were offline. Grey Tools
saves the guild's members and compares them with the roster at every login and `/reload`, and while
you play. The first time only saves them: the changelog starts there.

- **Show at login** (on, once the changelog is): when someone joined or left while you were away, a
  window lists them at login: the name in class colour, the level and rank they had, and how: "left",
  "removed by", "joined" or "invited by", with about when, as far as the game's own guild log still
  knows. Pointing at a row tells the rest, such as their note.
- The full changelog, by day, is on a tab of its own on the guild window, **Changelog**, below Info. It
  has the window's mark for news while there's something you haven't seen. **View** on the settings page
  and `/grey guild` show the same in the changelog's own window (an addon that opens the guild window
  would keep its roster from changing ranks and notes).

Each guild has its own changelog (the last 2000 changes), shared by your characters in it. A member who
changes their name isn't a new one. When more than a fifth of the guild seems gone at once, the roster
is read again before that is believed.

## Tooltips

**Show IDs on tooltips** (off): a line with the game's ID at the bottom of tooltips: `Item ID: 2589`
on an item, `Spell ID: 10060` on a spell or a buff (the ID the Alerts messages want), `NPC ID:
446` on a creature, and quest, currency, achievement, mount and object IDs, plus any other kind of
tooltip the game gives an ID ("Macro ID"). Each kind has its own switch. NPC IDs don't show in
dungeons and raids, where the game hides them from addons. While the TooltipID addon is loaded,
Grey Tools leaves tooltip IDs to it.

## Quests

Each is off until switched on. Hold Shift while talking to an NPC to answer it yourself.

- **Auto accept quests**: takes quests offered by NPCs and shared by party members.
- **Auto complete quests**: hands in finished quests. A choice of rewards, or a quest that costs
  money, is left to you.
- **Auto share quests**: shares each quest you accept with your party, one at a time (not in
  raids, not back to whoever shared it with you).

Each step waits a frame and goes ahead only if the dialog is still open, so another addon that
answered first (EllesmereUI's quest automation, RestedXP, TimmyTools) isn't doubled, and a quest
the game won't take (a full quest log) isn't picked again for a while.

## XP Bar

Below the level cap, a bar of your experience (off until switched on; **XP Bar** page):

```
This level: 57m                                                  Session: 4h 8m
[ Level 19            16,633 / 21,300 (4,667)             78.1% (90.4%) ]
Level-up in: 11m (23.6K XP/h)                Quests done: 12.3% · Rested: 0.0%
```

- **On the bar**: your level, your XP of the level's (and what it still needs), and how far you
  are, with where handing in your done quests would take you in brackets. It fills purple with
  your XP, orange with the XP of the quests in your log that are done, then blue with your
  rested XP. Point at the orange part for those quests with their zones (the quest log's
  headings) and XP, most first, and the total (also as a share of the level); it follows your
  quest log while it shows. Clicks still go
  through the bar to the world.
- **Above it**: the time you have played at this level (from `/played`, asked once a login with
  its chat lines kept out of the chat windows, then counted on; a level-up starts it at 0) and
  this session's length (since you logged in; a `/reload` goes on with it).
- **Below it**: when you'll level at this session's XP per hour (once the session is a minute
  long), and the done quests' and your rested XP as shares of the level.

It hides at the level cap and with XP gains switched off, and the mouse goes through it. **Width**
(300 to 1200 pixels, 400 by default) sets how wide it is: the texts above and below keep to its
corners, the ones on it to its ends and middle (at the narrowest, long ones can run into each
other). Move it with `/grey move` or in Edit Mode; XP Bar > Reset puts it back.

While it's on, the game's own XP bar is out of sight: see-through, and the mouse goes through it
(no XP text or rested tooltip from a bar you can't see). It keeps its place, so nothing around it
moves, and it shows in Edit Mode so you can still place it. The game's reputation bar isn't
touched. Switch Grey Tools' XP bar off and the game's is back. EllesmereUI's own XP bar (Action
Bars > XP Bar, with its style set to EllesmereUI) is left alone: set its Visibility to Never if
you use it.

## Dungeons

**Announce instance resets** (off): when you reset your instances while in a group, the game's
answer ("The Deadmines has been reset.", or why an instance couldn't be reset) goes to party
chat (raid chat in a raid), word for word. One exception: with someone still inside, the game
says it "Cannot reset" the instance, but the reset goes through (whoever was inside gets the new
instance once they leave and come back in), so the group reads "The Deadmines has been reset.
Anyone still inside has to leave and come back in." instead.

**Modern Dungeon Tracker** (on, needs the DungeonJournal addon): DungeonJournal's Dungeon
Tracker (the small window with a run's time, XP or reputation, loot and boss portraits) in a
modern look that matches EllesmereUI's quest tracker. The gold frame goes and the background is
see-through (**Tracker background** sets how dark it is, 0-100%); a thin line in the accent
color runs along the top. The texts use Grey Tools' font, the dungeon's name and Rares take the
accent color (EllesmereUI's own while it is loaded, followed live), the close and reset buttons
become plain white glyphs that brighten under the mouse, and a killed boss gets a small green
tick in its corner instead of the red X. The rows that open under a portrait (a boss's loot, a
group's bosses) and the right-click menu get flat dark backgrounds with a faint edge. What the
tracker shows, where it sits, its size grip and its clicks stay DungeonJournal's; untick the
option and its own look comes straight back.

## Buffs

**Show the buff counter** (off): in dungeons and raids, a small counter shows how many of the
buffs you could have are on you, such as 6/8, with the icon of the first one missing (a green
tick once they are all up; then the counter turns half see-through). With nothing to count it
still shows (0/0): right-click it to pick a list. **Show it everywhere** (off) shows it outside
instances too, such as while you get ready in town; in Move mode its box says where it shows.
`/grey status` says why it is hidden, if it is. What counts:

- **Class buffs** someone in your group can give you: a mage's Arcane Intellect, a priest's
  Fortitude and Divine Spirit, a druid's Mark of the Wild. Their group versions count too
  (Prayer of Fortitude, Arcane Brilliance...), as do the same buffs cast by NPCs. A giver must be
  online and high enough level, and for party-only buffs (Battle Shout, Trueshot Aura, Blood
  Pact, Moonkin Aura, Leader of the Pack) in your party. You count as a giver once you know the
  spell. A buff already on you always counts.
- **Paladin blessings**: one per paladin who can give one of the kinds you want (Kings and
  Wisdom for most classes, Kings and Might for warriors and rogues). Forever has no Salvation,
  Light or Sanctuary.
- **Your list's entries**: items (an elixir or flask counts once its buff is on you; food
  counts with any Well Fed), weapon enhancements and other buffs by spell ID (Mage Armor, a
  world buff). `/grey buffs` lists your buffs with their spell IDs. A weapon entry counts the
  enchant its items put on that weapon: in Forever an oil or stone and an imbue (a poison,
  Spellstone, Firestone or mage scroll) sit side by side, so a Wizard Oil and a Spellstone on
  one hand are two entries. An entry counts only the items that fit the weapon in that hand (a
  mage's imbue scroll takes only a staff, a weightstone only a blunt weapon); a click uses one
  that fits. When nothing of it fits, or that hand holds no weapon, the entry is left out.
  Scrolls of Intellect, Spirit and Stamina don't stack with Arcane Intellect, Divine Spirit and
  Fortitude (a weaker buff of a stat can't replace a stronger one), so such a scroll is left out
  while that class buff is on you or someone here can give it to you (when your list counts that
  buff). Elixirs and the other scrolls (Protection, Strength, Agility) always count. A Buff
  entry with a shaman's weapon spells (Windfury Weapon, Rockbiter Weapon...) counts the imbue on
  your weapon: in Forever it sits beside an oil too.

Click the counter for the checklist window: every buff you could have, in three sections: **self
buffs** (your list's spells, such as Mage Armor), **party buffs** (class buffs and blessings) and
**items** (your list's consumables and weapon enhancements); then your list's **potions** (below).
Items and potions show how many you have in your bags; the button beside the X switches that to your
banks (your bank and the Warbank, the account bank, together) and back, remembered in your profile.
Each row has a box: a buff on you is ticked, with its time left (amber in its last five minutes); a
missing one has an empty box, with who can give it (in class colours). An oil's hand follows its
name. It's dimmed light grey when you could fix it now (it's in your bags, yours to cast, or someone
here can give it), its name in red when you can't (none in your bags). Drag the window by any empty
part (it stays there until a /reload); its X, Escape or the counter closes it. Click a row to use
it: a missing elixir, flask or food is used, an oil or stone goes on its weapon (the game asks
before replacing another enchant), and a buff you can cast yourself is cast on you. A buff running
out can be renewed the same way.

The **padlock** in the window's title bar keeps you from using up an item by accident. While it's locked, a
click on an item does nothing but turn the padlock red for a moment; buffs you cast yourself still work.
The window is locked outside dungeons and raids and unlocked in them; click the padlock to switch.
Unlocking it outside (the padlock is amber then) lasts until you close the window, locking it in a
dungeon or a raid until you leave.

**Potions** are what you want in your bags rather than on you: mana potions, Dark and Demonic Runes,
Spellblasting potions, a mage's mana gems. In the window each is ticked while you have any, and red
while you have none. They never count as buffs (the counter's 6/8 leaves them out), and clicking one
doesn't drink it.

At the auction house, with Auctionator installed, the window has a **Shop** button: it searches for
everything the list in use wants you to carry (its items with every alternative, oils and stones, and
potions) in Auctionator's Shopping tab, as the Search button Auctionator adds to the professions window
does. Items that can't be sold (soulbound, quest items) are left out.

Right-click the counter to switch the list it uses (each marked where the profile uses it), or to open
the lists. A switch never changes what the profile uses where: the list stays in use until you enter
a dungeon or a raid, which switches to the profile's list for there. The counter and
the list hide in combat and during boss encounters, when the game hides buffs from addons; the list
closes as a fight starts (its buttons are the game's secure ones) and opens again only on a click.

**Lists** (the Buffs page's **Lists** tab, or **Customize**): what you want on you for a kind of run, such as
Arcane Dungeon or Arcane Fire Raid. Each profile has its own lists (characters sharing a profile
share them, and switching profiles switches them) and picks one for dungeons and one for raids
("This profile uses it in: Dungeons, Raids"); **New profile** copies them with the rest. A list holds its own choice
of class buffs and blessings (ticked ones count; your class's defaults until you change them,
and **Defaults** puts them back), its entries, one row each: the kind (Item, Weapon or Buff),
the IDs (several, with commas: any of them counts), and for a weapon the hand; and its potions, one
row each: the items' IDs (several: any of them will do, such as a Dark or a Demonic Rune). **Export**
gives a list's text to copy and share; **Import** takes such text, shows what it holds and adds it
under a free name. **Delete** asks once.

**Presets** (**New** on the Lists tab): built-in lists, two for every class and spec, from
Wowhead's WoW: Forever "Enchants & Consumables" guides, checked against Method's and Warcraft
Tavern's Forever class guides (November 2026). **Raid** holds what the spec's guides recommend
(an entry takes any of a guide's best and its alternatives); **Dungeon** its cheaper core: the
food, the weapon enhancement, one main elixir and the class's own buffs (Mage Armor, Ice Barrier
for Frost, Inner Fire, Demon Armor, Aspect of the Hawk, Water or Lightning Shield, Windfury
Weapon, Righteous Fury and a paladin's aura, Moonkin, Cat or Bear Form...). The Natural flasks
(Accuracy, Aggression, Precision, Swiftness) are in the raid lists beside the classic ones: they
add their bonus only in Mount Hyjal, Hyjal Summit and the Barrow Deeps. A mage's presets also
have the mage scrolls: a Cat Familiar (+12 Intellect) and the spec's staff imbue (Precision or
Accuracy for Arcane, Greater Flame for Fire, Greater Frost for Frost), which counts only with a
staff in hand; and Scrolls of Protection IV and Spirit IV (the Spirit one only when no priest
gives you Divine Spirit). Several specs' guides cover only leveling so far (the priests, Holy
Paladin, Feral DPS, Fury): their presets use the level-60 picks and fill the rest from the same
role's fullest guide. Each preset has its spec's potions too: those Method's guides name (December
2026), with the combat potion (Spellblasting, Frenzy, Mender's, Mighty Rage, Stoneshield) mostly in
Raid, mana potions and runes for every caster and healer, and the likes of mana gems, healthstones
and Thistle Tea. Explosives aren't in. Your class's presets come first; the other classes' are in a
submenu. A list made from one is yours to change.

EllesmereUI's AuraBuff Reminders shows the buffs you can give the others; the counter shows the
ones you are missing yourself, so the two work side by side.

## Loot

**Boss loot reminder** (off): in dungeons and raids, a boss with something left on it for you is named on screen
("Loot: Baron Rivendare") from its death until you have taken it, rares and summoned bosses too. The game says
what a corpse has for you, so a boss with nothing for you isn't named, and one you left something on (full bags)
stays, with how many items. Loot in a chest (the Cache of the Warden, the Gordok Tribute...) is named until you
open it or someone else gets something out of it. Move on without the loot and a **Sound** plays: 30 seconds
after the kill, and after later fights, at most once a minute. Leave the instance and it tells you what you left
behind, on screen and in chat; back inside within an hour, it is named again. Click a name to hide it.

**Show loot rolls** (off): a small see-through panel with a row per group loot roll: the item and
how many picked each choice, such as `1x [Need] 3x [Greed] 1x [Pass]` with the game's roll icons.
Once the roll is over, who won it shows next to the counts: a green check and their name in their
class color, such as `✓ Tim`. **Click** a row to open who rolled what under it (each player's
choice and roll, the winner ticked, and who is still choosing); click again to close it. **Show
all rolls** opens every row. **Grow direction**: new rows go below the others (grows down) or
above them (grows up). **Text size** (14 by default) sets how big its text is, and **Width** (340
pixels by default, 200-600) how wide it is. Each row leaves 20 seconds after its roll ends (**Hide
after**, 5-120 seconds). Hover a row for the item's tooltip; **Shift-drag** moves the panel. The
rolls come from the game's own loot history.

**History button** (on): a dice above the panel's rows, half see-through until you point at it,
with or without rolls showing: at the top of a panel that grows down (the rows start under it),
on top of the newest row of one that grows up. While no rolls show, it marks where the panel is.
Click it for a popover in Grey Tools' flat look with this instance's loot rolls.
On top, **Gold earned**: everyone who rolled, the most first, with how many items they won and
what those are worth (the auction price from Auctionator, or what a vendor pays for items that
can't be traded); point at a name for each item and its worth. The circling arrow right of its
title resets it: from then on only new rolls count (it holds after a /reload, for each
character), while the rolls below stay. Under it, **Loot**: the rolls
from the game's loot history (as its Loot History window has them), each boss or pack under its
name, the newest first, its items as the panel's rows (who won each, how many picked each
choice; click one for who rolled what). It opens towards the side of the screen with the most
room, scrolls with the mouse wheel when the list is long, keeps up with new rolls while open,
and closes with its X, the button again or Escape. Shift-drag the button to move the panel.
Right-click it for **Hide until the next dungeon or raid**: it comes back when you enter one
(hidden inside a dungeon, back in the same one within 15 minutes, after a wipe, is still that
run: it stays hidden).

**Show price** (off): the game's own loot roll popup, with the Need, Greed and Pass buttons, also
shows what the item is worth under its name, for the whole stack when there are several: its
auction house price from Auctionator, or what a vendor pays, marked *(vendor)*, when that is
more, when the item is bind on pickup (it can't go to the auction house) or when there is no
auction price (no Auctionator, or it never saw the item). Nothing shows when neither is known.
Random-suffix gear ("of the Monkey") gets the price of its own suffix.

**Remember bind confirmations** (off): once you click Okay on "Looting this item will bind it to
you" (when you loot it yourself, or roll Need or Greed on it in a group), that item doesn't ask
again: later loots and rolls of the same item are confirmed for you (on all your characters),
and chat says when an item is remembered. Disenchant rolls always ask. Cancel, and it keeps asking.
**Forget all** makes every item ask again; `/grey status` shows what happened to the last prompt.

### Loot Council

For raids under master loot where the master looter (usually the raid leader) collects the items and
hands them out later by trade. Everyone in the raid needs Grey Tools. Raiders have nothing to turn on: their
popups are on from the start, installs from before the loot council included. Only the master looter turns
on **Run the loot council**.

**Run the loot council** (off): as master looter, the items you loot at or above the master loot threshold
(epic, unless you set another) go to the raid's copies of Grey Tools, named after the boss killed last.
Opening the same corpse again adds nothing. One session holds the whole run, until you end it (or 12 hours
pass); it stays yours to award and end if you switch to group loot for trash or after the last boss. The first
time in a play session that you are in a raid instance as its raid leader (or its master looter), a small
window asks, with the same switch: a reminder to turn it on.

**Master loot warning** (on): in a raid instance where the loot council runs, the raid leader and the
assistants get a warning while master loot is off: as they come in, as the loot method changes, as they're
made leader or assistant, and at the end of a fight once 5 minutes have passed since it last closed (never
during a fight). The leader's has **Turn on**: master loot, with whoever runs the loot council as master
looter (if the game refuses, the Loot Method menu on your portrait does it). An assistant's says who can turn
it on: only the leader can. When everyone is an assistant, only the leader is warned. The loot council runs
where your Grey Tools runs it, or a raid member's says it does (they need this version), or the master looter
of the session you follow is in the raid (an older version says nothing) and hasn't said they stopped.

**Loot council popups** (on): your side as a raider. It only does anything when your raid's master looter
runs a Grey Tools loot council. A window opens with a drop (one corpse's items) you haven't seen yet (after
the fight during one): each item with its slot, item level and boss, what you wear there (item level, and
the drop's against it), **BiS** (best in slot for your main spec), **Upgrade** (better than what you wear
there, for your main spec), **OS** (off-spec) and **Pass**, and a note (100 letters), nothing picked.
The **Back** and **Next** arrows go through the session's drops ("2 / 5 · Lucifron"): your answers to the
earlier ones, to change until an item is awarded (then its winner shows instead). **Submit** sends your
picks and notes, every page's, then shows the next drop you haven't seen (Next lights up while there is
one), or closes the window; its X closes it without sending them. `/grey loot` opens it too.

The council's window, **Loot Council** (`/grey lc`, or **Open**), for the council and the master looter: the
items on the left (boss, how many answered BiS, Upgrade and OS, or once it is awarded its winner, and, for
whoever holds the item, what is left of its trade time), under a filter by where they dropped (each instance, or
out in the world the zone, with how many items; Other for those added from bags), and the picked item's raiders
on the right: BiS first, highest roll first, then Upgrade, then OS, each the same way, then Pass, then those who
haven't answered. Each shows their answer, roll, what they wear there (both rings or trinkets for one) with the
item level difference, and their note (in full on hover). The roll (1-100) is made by the master looter's Grey
Tools for a raider's first BiS, Upgrade or OS on an item, kept if they change their answer, for ties; only the
council sees it. Versions 0.1.20 and older answer **Need** where this has BiS and Upgrade: their Need shows as
Need, after Upgrade, and to them a BiS or an Upgrade is a Need. Version 0.1.10 and older has no OS: it shows an
OS answer as no answer.

- The master looter or a council member clicks a raider to **Award** (or **Clear award**) the item.
  Everyone's window shows the winner, the winner gets a chat line, and a raid warning says who it is: "Wren
  Holt won [Arcanist Boots]" ("Correction: ..." when the item goes to someone else after all). The raid
  warning is sent by whoever awarded the item, or by the master looter when only they may send one; when
  neither is the raid's leader or an assistant, it's a line in raid chat. In a boss fight it waits until the
  fight is over. **Announce winners** (on) switches it off for the items you award.
- A council member's pick goes through the master looter's Grey Tools, so the master looter needs a version
  that knows it: if it doesn't answer, the council member is told, and nothing is awarded.
- **Log** (also `/grey lc log`): who won what in every session you were in, the latest first, each under its
  day and instances: the item, its boss, the winner, and what they had answered if you were on the council. The
  box on top searches raiders, items, bosses and instances ("wren hyjal": what Wren won in Hyjal Summit).
  Point at a row for the winner's roll and who awarded it; Shift-click links the item. The log is kept for good,
  for all your characters, also once a session ends; a changed or cleared award changes its line.
- Right-click an item (the master looter) to **Remove** it, or put it back.
- **Council** (the raid leader or the master looter): tick the raid members who see the answers and award the
  items. It is kept for your next sessions.
- **Add from bags**: tradeable items at or above the threshold in your bags that the session lacks.
- **End session** (two clicks) ends it for the whole raid.
- **Sync** (a council member): asks the master looter for every answer on items not awarded yet.
- Trading: you put the items in the trade window yourself; one handed to its winner is marked "(traded)".

Answers travel over the game's hidden addon channel; another addon could read them. Messages wait
through a boss fight (the game holds addon messages then). After a /reload the session is still there, and
the items, winners and recent answers you missed come again, also after a disconnect. Someone who joins late
gets every item so far, one after the other (the game allows about a message a second).
`/grey council test` shows a sample session with made-up raiders, only on your screen: its raid warnings are
chat lines only you see, and its awards are in the log's window until you end it, never saved.

### BiS Tracker

`/grey bis` (or Loot > **Open list**) opens your best in slot list: a row per slot with the item, where it
comes from and a tick once you have it (green: you wear it; grey: in your bags or bank), and how many of
them you have in the title bar. Each character has their own.

The first time, pick a list: your class's, by spec, from Wowhead's WoW: Forever best in slot guides (read
2026-12-26). A spec has the lists its guide has: raid, pre-raid or both, many with a budget one or variants
(a tank's offensive and defensive gear, a hunter's melee weaving). The guides' lists are as the guides have
them: they can't be changed. The button over the list switches to another one, a guide's or one of yours.
Items with a version for each side are your side's.

**Your own lists**: **New list** (over the list) makes one of yours, a copy of every slot of the list shown,
and asks for its name in a box where the list's button was (Enter keeps it, Escape the name it suggested).
Yours can be changed slot by slot, **Rename**d and **Delete**d (two clicks; the guide's list it came from is
shown again). They are listed under "Your lists" after the guides'. Changes made to a guide's list before
0.1.18 became a list of yours named after it ("Arcane Raid BiS, edited").

**In a dungeon or a raid**, the items and alternatives you can still get there light up in the accent
colour, and a line over the list counts them: boss drops, trash, chests and the quests that belong to the
instance. A raid set's piece lights up where its token drops; point at it for which token.

**Click a slot** for its items, in a window beside the list: the list's item and the guide's ranking for the
slot, each with its source. On a guide's list that's all; on one of yours you change it there:
- The box takes any item ID, or a linked item: while it has the cursor, Shift-click an item anywhere. Enter
  puts it in the slot.
- **BiS** makes an item the slot's (again: leaves the slot empty), **Alt** an alternative, shown under the
  slot's item.

Shift-click links an item in chat, Ctrl-click tries it on. Where items come from is built in for every item
you can wear of uncommon quality and up, mostly from AllTheThings' WoW: Forever data, so an item of your own
shows its source as well: its boss (also when the loot is in a chest), the chest by name, or the standing a
quartermaster asks for. "Source not known": no guide or database has it.

## Mail

**Open All skips mail from players** (off): the inbox's Open All button takes gold and items only
from mail the game sent (the auction house, NPCs, the postmaster). Mail from players (including
your alts) stays unopened, for you to open yourself; chat says how many were left. Blizzard's own
rules still apply: GM and cash-on-delivery mail are never opened by Open All.

## Professions

Formerly the Craft Forever addon. Everything happens inside Blizzard's Professions window, for
every profession (the crafting ones, Cooking, First Aid, Poisons, smelting and the Camping
recipes of the gathering professions); settings on the **Professions** page (or `/cf`). Each part
below is off until switched on there (or in the setup wizard).

- **A compact recipe list** in place of Blizzard's, with the same search box, filters and
  favorites: each recipe's **profit or loss** on its row (hover a recipe for its cost and sale
  value), names colored by difficulty as in Classic (or Blizzard's skill-up icons), and two
  orders: Blizzard's categories, or **most profitable first**.
- **Clickable reagents:** click a reagent you can craft yourself (Bolt of Linen Cloth under Brown
  Linen Pants) to go to its recipe.
- **Reagent costs** under the reagents of the selected recipe: each reagent's price with a tick
  box, the total and the profit. Untick the ones you already have: they then cost nothing, in
  every recipe and in the list's profits too. At the auction house a **Search** button looks up
  the crafted item and the ticked reagents with Auctionator. While the panel is on, Auctionator's
  own crafting costs are turned off; turning the panel off brings them back.
- **A Prices tab:** the lowest of the tabs down the Professions window's right side, under the
  overview's and your professions' (a pile of gold coins). It has a search box for any item that
  can be traded: each item Auctionator has a price for shows that price from its last scan and how
  old it is (grey once older than the stale days setting), items whose name starts with what you
  typed first. Click an item's star (or right-click it) to keep it among your **favorites**, which
  the tab shows while the search is empty. They are the auction house's own favorites (the star on
  an item there), kept the same while the auction house is open: starring or unstarring in either
  place does both (a star on the tab while it's closed reaches it the next time you open it), and
  items starred there join the tab. One unstarred in the auction house keeps its price history. Hover an item for its tooltip; Shift-click links it in
  chat. Each favorite's price is kept for **30 days**: the price Auctionator saw, under the day
  it saw it (a day keeps its last price), for each auction house apart (your realm and faction).
  The item's tooltip on the tab then shows the last 30 days' lowest, average and highest price.
  Auctionator gives addons only its last price, so the history starts when you make an item a
  favorite and grows with your scans. Unstarring an item deletes its history (at every auction
  house): when it has one, the tab asks first, and only **Remove** goes ahead (Cancel, a click
  beside the question or leaving the tab keeps it all). **Click an item** for its page: its last price and when,
  a line graph of the last 30 days, a point on each day that had a price and a line joining them
  (point at a day for its date and price, the lowest and highest marked), their lowest, average
  and highest, and the days, newest first.
  Its star is there too; Shift-click its icon to link it. **Back** returns to the list as it was
  (leaving the tab does too). Shift-click and right-click on a row do what they did. Any other tab goes back, as does opening a profession, and the window opens on its own
  pages each time. **Prices tab** on the Professions page switches it on or off.

Prices: reagents cost the cheaper of the vendor and auction price (Grey Tools knows which reagents
vendors sell without stock limits, so thread, dyes and the like are priced from the first
launch); what you craft sells for the better of the vendor price and the auction price after the
5% cut (soulbound items only at the vendor); enchantments make no item, so their profit is minus
the reagents' cost. Auction prices come from **Auctionator's** scans; profits that use auction
prices older than a week (a setting) are dimmed, and a missing price shows as `?`, never a
guess. Which reagents vendors sell comes from the game's own files, AllTheThings and the cMaNGOS
classic database ([data report](docs/professions/DATA_REPORT.md)).

**Cooldowns** of all your characters: Mooncloth (95 hours), transmutes (one cooldown shared by
all of them: Arcanite and Legionite 47 hours, the elemental ones 23), the Salt Shaker (71 hours)
and Essence of Innovation (23 hours, any crafting profession at 300). The game only tells the
cooldowns of the character you're on, so each character's are saved whenever it is online: at
login, after one of these crafts, and when a profession window opens (a character that has never
made one shows up once it does, or once its profession window has been open). **Say when
cooldowns are ready** (off): a chat line such as `Ready on Tim Ashvale: Mooncloth.` once each time one is
ready, also for your other characters, and at login for those that came ready while you were
away. **Countdown in chat** (off): as the daily reset's, `Mooncloth on Tim Ashvale ready in 10
minutes.` 1 hour, 30, 10, 5 and 1 minute before each cooldown is ready, then the ready line (a line
due during a fight comes when it ends). **Reminder at login** (off): at your first login of a
session (not a /reload), a window with every character's cooldowns that are ready or will be within
8 hours, each with the time left; its X or Escape closes it. `/cf cd` (or **Your characters'
cooldowns > Show**) lists them all with the time left;
`/cf cd forget <name>` drops a character you deleted (its first name and surname; a first name
alone drops everyone who has it). Characters are named with their surname on WoW Forever, where
first names repeat. The **Cooldowns tab** (a pocket watch, under the Prices tab on the Professions
window's right side) shows the same as a page: each character in their class colour, then each of
their cooldowns with its **gold per day** ("+13g 76s/day"), the time left and the day and time it's
ready (24-hour when the game's clock is), or **Ready**, and at the top which one is next; under the
list, the gold per day of them all. Gold per day is the craft's profit (what it makes sells for,
minus its reagents, priced as in the recipe list) over the days between two: Mooncloth every 4
days, the Salt Shaker every 3, Arcanite and Legionite every 2, the elemental transmutes and Essence
of Innovation every day. A transmute cooldown counts the best transmute that character knows (seen
once it has logged in since; until then it shows ?). Point at a cooldown for its craft, cost, sell
price and profit. It keeps counting down while it shows. **Cooldowns tab** on the Professions page
switches it on or off.

Coming from the Craft Forever addon: with both installed, Grey Tools copies Craft Forever's settings
once and keeps its Professions part off until Craft Forever is removed or disabled.

## Performance

**Addon memory**: every installed addon with the memory it uses, highest first, a bar for each
next to the biggest, and the total. Addons that aren't loaded come last, with the game's reason
(Disabled, Out of date...). Point at a row for the addon's folder and notes. Counting takes the
game a moment, so the page counts when it opens, every 15 seconds while it stays open and when
you click Refresh; never while it is closed.

## Moving things

Blizzard's Edit Mode or `/grey move` shows a blue frame over the alerts feed, the kill feed, the
loot roll panel, the buff counter, the Sit button, the waypoint arrow, the XP bar and the trinket bar, and a thin blue line down the middle of
the screen. Drag a frame, nudge it with the arrow keys while pointing at it (Shift: 10 pixels),
right-click to lock. Drop a frame with its centre near the line (within 16 pixels) and it snaps
onto it, centred; the line turns white while a drop would snap. The loot roll panel also moves
with Shift + drag.

## Commands

`/grey`: the settings window (opens or closes it); `/grey setup`: the setup wizard;
`/grey profile [name]`: your profile, or switch to another. `/cf` opens the settings' Professions page.
`/grey test`, `/grey move`, `/grey reset`, `/grey buffs` (your buffs with spell IDs),
`/grey add gained|expired <spell IDs> [message]`, `/grey list`, `/grey remove <number>`, `/grey status`;
`/grey add ready <spell IDs> [message]` adds a spell-ready message, `/grey add item <item IDs> [message]` an
item-ready one. `/way` sets a waypoint (Waypoints). `/grey guild` opens or closes the guild changelog.
`/grey lc`: the Loot Council window; `/grey lc log`: who won what; `/grey lc test`: a sample session;
`/grey loot`: your own loot council items. `/grey bis`: your best in slot list (the BiS Tracker). `/grey version`: the Grey Tools version of everyone in
your group.
`/grey trinkets` opens the Trinkets page; `/grey trinkets pause|resume [top|bottom]` pauses or resumes
the trinket rotation (until a reload), `/grey trinkets load <queue> top|bottom` loads a saved queue,
`/grey trinkets test` shows a ready alert.

`/greytools` is the same as `/grey`. Commands of the addon's earlier names that still work: `/timmy`,
`/timmyui` and `/stf`.

## Development

- The folder `TimmyUI/`, the saved data (`TimmyUIDB`), the loot council's message channel and the names of
  frames and key bindings keep the addon's earlier name on purpose: `tests/name_test.lua` says why.
- `./scripts/test.sh`: offline tests against fake game clients, then luacheck.
- `./scripts/install.sh`: copies `TimmyUI/` into the AddOns folder(s) listed in
  `.tools/addons-path`. A new addon folder needs a full game restart; later changes need only
  `/reload`.
- `./scripts/check-dist.sh`: privacy check of everything that gets published.
- `./scripts/bootstrap.sh`: installs the toolchain (Lua 5.1, luacheck, StyLua) into `.tools/`.
- `scripts/flight-times.py`: rebuilds `TimmyUI/FlightPath/FlightData.lua` (flight points and
  flight times) from the game's tables (CSV from wago.tools) after a game update adds flight paths.
- `python3 -I tools/build.py`: downloads the pinned inputs (`tools/inputs.json`) into `.cache/` and
  writes `TimmyUI/Professions/Data/Vendors.lua` and `docs/professions/DATA_REPORT.md` (format:
  `docs/professions/DATA_FORMAT.md`).
- `python3 -I tools/bis.py --write`: rewrites `TimmyUI/Bis/Data.lua` (the BiS Tracker's lists and item
  sources) from `tools/bis/guides.txt` (the items Wowhead's guides pick) and the pinned inputs; without
  `--write` it checks that the file is up to date. `tools/bis/read_guides.js` says how to read the guides
  again after they change.
- `./scripts/test.sh` also runs the Professions tests (their own fake Professions window in
  `tests/craft/harness`) and the data tools' Python tests.
- Releases: push a tag `vX.Y.Z`; `.github/workflows/release.yml` packages it with the BigWigs
  packager (needs the `CF_API_KEY` secret and `## X-Curse-Project-ID` in the TOC).

GPL-3.0 (see [LICENSE](LICENSE)). Data credits: [THIRD_PARTY_NOTICES](THIRD_PARTY_NOTICES).
