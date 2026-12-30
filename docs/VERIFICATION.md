# In-game checks

The offline tests model the game's rules; these confirm them in the real client.
Install with `./scripts/install.sh`, then restart the game (a new addon folder isn't picked
up by `/reload`).

## 1. Loads cleanly

- [ ] The AddOns list shows Grey Tools 0.1.0-dev; no Lua error (BugSack) at login.
- [ ] `/grey` opens Grey Tools' settings window (section 27); `/timmy` does too.

## 2. Combat state

- [ ] Pull a mob: `+Combat` appears under the middle of the screen, holds about 3 s, fades.
- [ ] Combat ends: `-Combat` appears.

## 3. Moving

- [ ] Esc > Edit Mode shows the blue Grey Tools frame; drag it, close Edit Mode, and
      the feed stays where you left it (also after `/reload`).
- [ ] `/grey move`, arrow keys while pointing at the frame, right-click to lock.
- [ ] `/grey move` (and Edit Mode): a thin blue line down the middle of the screen. Drag a frame
      until its centre is near the line: the line turns white; drop it: it snaps onto the line
      (its box says 0 as the first number). Dropped farther away it stays where you let go.
      Locking hides the line.
- [ ] The feed never blocks clicks while locked.

## 4. Buff gained (the important one)

Add on the Messages page: Buff gained, spell ID `10060`, message `PI'd!`.

- [ ] Out of combat, get Power Infusion: `PI'd!` shows below the center line and fades.
- [ ] In combat, get Power Infusion: same. **This is the check that matters**: it proves the
      game's aura container shows addon text in combat.
- [ ] The text fades after the Show for time while PI is still up (the game fades it by the
      buff's age). `/grey status` says "fade by buff age (alpha)" (or vertex/text/secret: where
      the start-up probe found the game puts the fade). "fade animation (none)" means the game
      ignored the curve's alpha and the addon fell back to an arrival animation, which the
      game's rebuilds replay: report it.
- [ ] With PI still up, leave combat or get stunned: the message must NOT come back.
- [ ] With a long buff up (Might of Stormwind) and its buff-gained message on, enter combat
      and get a Revelation proc: `+Revelation` sits right under `+Combat`, no empty line.
- [ ] The icon in front of the text fades with it.
- [ ] Revelation: find its buff ID with `/grey buffs` (or TooltipID) when it procs out of
      combat (likely `1248808`), add it, and watch it proc in combat.
- [ ] No BugSack errors after a fight with these messages on.
- [ ] Sound: on the PI'd! row, click the speaker and pick a sound (it plays at once; the speaker
      is no longer struck through). In combat, get Power Infusion: the sound plays the moment it
      lands, with the message. Same for Innervate. Pick a sound for +Combat: heard as a fight
      starts. Change a sound during a fight: the new one works after the fight.

## 5. Buff expired

Add: Buff expired, spell IDs `1459, 1460, 1461, 10156, 10157, 23028`, empty message.

- [ ] Right-click Arcane Intellect off out of combat: `-Arcane Intellect` shows.
- [ ] Cast it, pull a mob, right-click it off during the fight (if the game allows), and
      check the message shows when combat ends.

## 6. Settings

- [ ] General > Font: the list shows "EllesmereUI font (Expressway)" and EllesmereUI's fonts;
      picking one previews it at once (feed, kill feed if on, loot roll panel). Change
      EllesmereUI's font: the next message uses the new one.
- [ ] The chosen font is also on: flight path labels, the price on a loot roll popup, the
      Professions recipe list and reagent costs, and the boxes of /grey move. Each keeps its
      size; the settings window keeps EllesmereUI's Expressway.
- [ ] Show for / Fade out / Text size / Outline / Icons / Layout change the feed (`/grey test`).
- [ ] Changing a buff-gained message during combat applies when combat ends.

## 7. Kill feed

- [ ] /grey > PvP: switch on Show kill feed, press Test: two sample
      kills in their own frame above the middle; Move shows both feeds' frames.
- [ ] Kill another player (battleground, world PvP): `[mage icon] Tim ⚔ Name` with the victim's
      class color; a second kill goes right below the first.
- [ ] Mob kills don't show.

## 8. Grey Tools sections

- [ ] /grey lists Alerts (with a Messages tab), PvP, Flight Path (Labels tab), Waypoints, Quests,
      XP Bar, Dungeons, Buffs (Lists tab), Loot, Professions, Mail, General, Tooltips, Misc,
      Performance; your messages, font and positions are as they were.
- [ ] Flight Path: at a flight master, every flight point has a label: SW, IF, WF (Sentinel Hill), RR,
      DW, LM, WPL, EPL, SG, BS, BL, BB...; the one you stand at is green. Unticking "Show flight
      path labels" removes them; "Flight label size" makes them bigger or smaller at once.
- [ ] Flight map near Eastern Plaguelands (or anywhere nodes sit close): no label covers
      another label or a flight point icon.
- [ ] Flight Path > Customize (or the Labels tab): your faction's flight points by
      continent and zone, defaults in gray. Type MH for Menethil Harbor with a flight map open:
      the map shows MH at once; clear the box: WL again. Reset all labels clears them all.
- [ ] Misc: with "Mute Lua errors" on (it is, migrated from Mute Errors), no error pop-ups.
- [ ] Quests: tick Auto share; in a party, accept a quest: a moment later it is shared.
- [ ] Quests: tick Auto accept: talking to a quest giver takes the quest (from a gossip list
      too); holding Shift, nothing is taken. A quest a party member shares is accepted.
- [ ] Quests: tick Auto complete: a finished quest is handed in; one with a reward choice waits
      for you; one that costs money waits for you. With EllesmereUI's own quest automation on
      too, each quest is taken or handed in once (no errors, no second click).

## 9. Dungeons

- [ ] In a party, outside the dungeon, as leader: right-click your portrait > Reset all
      instances > Yes. Party chat shows the game's line ("The Deadmines has been reset.").
- [ ] With someone still inside: party chat shows "The Deadmines has been reset. Anyone still
      inside has to leave and come back in." (not the game's "Cannot reset" line). They leave and
      come back in: the dungeon is fresh.
- [ ] Alone: nothing is posted. Unticking Dungeons > Announce instance resets: nothing is posted.

## 10. Loot rolls

- [ ] Loot > Test: two sample rows, each with its winner left of its counts: Cruel Barb with a
      green check and your name in your class color, then `1x [Need] 1x [Greed] 1x [Pass]`; and
      Cape of the Brotherhood with a check and Grakkar (warrior brown), then
      `2x [Greed] 1x [Pass]`, opened with three players (Grakkar's Greed 72 ticked). Both fade
      out after 20 seconds. Long item names end in "..." rather than widening the panel.
- [ ] Click Cruel Barb: it opens (your Need 87 ticked); click again: it closes. Hover a row:
      the item's tooltip, on the side towards the middle of the screen.
- [ ] Shift-drag the panel: it moves, stays there after /reload, and the row you dragged
      doesn't open. Outside the rows, clicks go through the panel.
- [ ] Grow direction > Grows up, Test again: Cruel Barb at the bottom, the Cape above it; the
      panel rises from where it was. Grows down: Cruel Barb on top.
- [ ] Loot > Width (340 px): drag it with the Test rows showing: they widen or narrow at once,
      staying centred where the panel is; Text size changes the text but not the width.
- [ ] In a group, a real roll: the row shows when the roll starts ("..." until someone chooses),
      then the counts; once the roll is over, a green check and the winner's name (in their class
      color) next to them. Opened, it lists everyone and "Waiting: ..." while players choose, then
      the rolls and the winner's tick. It leaves 20 seconds after the roll ends (Hide after
      changes that). Show all rolls opens every new row.
- [ ] The Need dice sits in the middle of the panel's top edge (its bottom edge when it grows up),
      with no box behind it, half see-through; under the mouse it is solid, with no tooltip. It
      stays while rolls show: growing down, the rows start just under it; growing up, it sits on
      top of the newest row. Loot > History button off: the rows start at the top edge again.
- [ ] Click it after some rolls in a dungeon: a popover like Sesh's windows (warm dark panel,
      darker header with "Loot rolls" in EllesmereUI's accent, the dungeon's name and the item
      count, EllesmereUI's thin X). GOLD EARNED: everyone who rolled, the most first, with their
      items' worth (a bind-on-pickup item at its vendor price); point at a name for each item.
      The circling arrow right of GOLD EARNED (dim, bright under the mouse, with what it does):
      click it: "Nothing rolled since the reset.", the LOOT list unchanged; the next roll counts
      again. /reload: still reset.
      LOOT: the last boss or pack first under its name, each item with its winner and counts;
      click one for who rolled what. With the panel on the right of the screen it opens to the
      left; near the top it opens downwards. Many items: the mouse wheel scrolls it and a thin
      bar shows where you are. Escape, its X or the button closes it.
- [ ] Right-click the dice: a menu with "Hide until the next dungeon or raid"; pick it: the dice
      goes, and stays gone through loading screens in the world. Enter a dungeon: it is back.
      Hide it inside a dungeon, die, run back in: still hidden; /reload: still hidden; another
      dungeon: back.
- [ ] Loot > History button off: the dice button is gone.

## 11. Flight departures

- [ ] In a party, take a flight: once you are in the air, party chat shows "Flying to <place>
      (~m:ss, ETA hh:mm)." Note the ETA, and check your landing time against it.
- [ ] Alone, or with "Announce flight departures" unticked: nothing is said. Clicking a flight
      you can't afford: nothing is said.

## 12. Bind on pickup

- [ ] Loot a bind-on-pickup item: the game asks as usual; click Okay. Chat says "<item> won't
      ask again before binding to you". Loot the same item again (another drop of it): no
      prompt, it goes straight to your bags. If it still asks, `/grey status` shows why on its
      "bind confirmations" line.
- [ ] In a group: roll Need or Greed on a bind-on-pickup item, click Okay on "Looting ... will
      bind it to you" (chat confirms it's remembered); the next roll on the same item doesn't ask.
      A Disenchant roll always asks.
- [ ] Click Cancel on another item's prompt: it keeps asking. Loot > Forget all: the first item
      asks again.

## 13. Professions (formerly Craft Forever)

- [ ] Moving over: with Craft Forever still installed, `/reload`: chat says Craft Forever is now
      part of Grey Tools and your settings were copied over; only one recipe list shows (Craft
      Forever's). Remove Craft Forever, `/reload`: Grey Tools' list shows, same settings.
- [ ] /grey > Professions has the recipe list, recipe panel and price
      settings; `/cf` opens it.
- [ ] The full checklist of the list, reagent clicks and the cost panel is in
      [professions/VERIFICATION.md](professions/VERIFICATION.md).
- [ ] Prices tab: the lowest of the tabs on the Professions window's right side, right under
      your last profession's, in the same look (a pile of gold coins; the tooltip says Prices),
      not checked. Click it: it's the only checked tab, and the Prices page fills the window
      under its title. Nothing of the recipes shows through, not even the skill bar, and the
      same from the overview (its skill bars and cards). Type "linen": Linen Cloth, then Bolt
      of Linen Cloth and other linen items Auctionator has prices for, each with its price and
      "today" / "3 days ago" (grey when older than the stale days setting).
- [ ] Click a star: it fills; clear the search: the starred items show under Favorites. Right-
      click a row: Add to favorites / Remove from favorites. `/reload`: the favorites stay.
- [ ] Hover a row: the item's tooltip (with Auctionator's lines). Shift-click with chat open:
      the item's link goes into chat.
- [ ] Click your profession's tab: back to its recipes, that tab checked. From the overview (the
      top tab) click Prices, then the overview's tab: back to the overview. Click another
      profession's tab while on Prices: its recipes open. Open a profession from the spellbook
      or a keybind while on Prices: its recipes show.
- [ ] Close and reopen the window on Prices: it opens on the recipes (or the overview). Learn or
      drop a profession: the tab moves to stay right under the last one.
      Professions > Prices > "Prices tab" off: the tab goes (and its page with it).
- [ ] After an Auctionator scan at the auction house, the tab shows the new prices.
- [ ] Star an item with a price: hovering it on the Prices tab shows "Last 30 days" with its
      Lowest, Average and Highest (all today's price) and "A price on 1 day". Scan again on
      another day: "A price on 2 days", and the three follow. On a character of the other faction
      the history starts empty (each auction house keeps its own).
- [ ] `/reload`, and a day later: the history is still there.
- [ ] Click a starred item on the Prices tab: its page over the list: icon, name (quality colour),
      "price · today", the star filled; "Last 30 days" as a line graph: a gold point on each day
      it had a price and a line joining them, today at the right, its highest and lowest marked on
      the left; "Lowest ... Average ... Highest ... A price on N days"; the days below, newest
      first. Point at a day: a thin guide down through it, its point larger, and the date, how
      long ago, the price; at an empty day: "No price". Point at the icon: the item's tooltip;
      Shift-click it with chat open: its link.
- [ ] Back: the list as it was (the search and where it was scrolled). Leave the tab or close the
      window on an item's page: it opens on the list next time.
- [ ] Click an item you haven't starred: "Star it to keep its price for the next 30 days." and
      an empty chart; click its star: a point on the day Auctionator saw it (a line once it has two).
- [ ] Shift-click a row: links it (no page); right-click: its menu (no page).
- [ ] Click the star of a starred item with a price history (from its row, its right-click menu
      "Remove from favorites", or its page): "Remove from favorites?" over the tab, saying its
      price history saved on this computer goes too. Cancel, or a click beside the box: still
      starred, its history still in its tooltip. Again, Remove: unstarred, and its tooltip and
      page show no history. Starred on your other faction too? That history goes as well.
- [ ] Star an item Auctionator has no price for, then unstar it: no question.

## 14. Mail

- [ ] With auction house mail and mail from a player (or an alt) in the inbox, click Open All:
      the auction house's gold and items are taken, the player's mail stays unopened, and chat
      says "Open All left 1 mail from players unopened". Pointing at Open All shows the hint.
- [ ] Untick Mail > "Open All skips mail from players": Open All takes the player's mail too.

## 15. Spell ready and Item ready

- [ ] Alerts > Messages: add a row, When = Spell ready, spell ID of a spell with a
      cooldown (Evocation 12051, Blink 1953), message empty. Cast it: when it comes off cooldown
      the feed shows "Evocation ready" (or your text). In combat too.
- [ ] Casting other spells (just the global cooldown) never shows it.
- [ ] Add a row, When = Item ready, the item ID of a potion you carry (Major Healing Potion
      13446, Major Mana Potion 13444): the row shows the potion's icon, pointing at the ID box
      shows its name. Drink one (in combat too): when you can drink again, the feed shows
      "Major Healing Potion ready" (or your text), with its icon.
- [ ] A different potion that shares the cooldown counts too: drink it, the row's message
      shows once when the cooldown ends.
- [ ] An item ID that doesn't exist (99999) shows in red; the tooltip says "Unknown item ID".
- [ ] Range: add a row, When = Range (no IDs; default text "Out of range"). In the open world,
      target a mob about 40 yards away, walk a few steps toward it and back, then cast
      Frostbolt (30 yd) from about 33 yards: Frostbolt's icon and "3 yd", in the message's colour
      (give or take a yard; never a "~"). Walk in: the number counts down; when Frostbolt
      reaches, the line goes at once (no "In range" message, no fade). With Show icons off, the
      line reads "Out of range: 3 yd". Casting again while it shows keeps one line; its
      sound plays once. In combat too.
- [ ] In a dungeon (your position is hidden): the line shows steps such as "under 5 yd",
      "5-10 yd".
- [ ] The same from an action button, from a /cast macro and by keybind. If the line shows
      just "Out of range" with no icon, the game didn't say which spell failed: note how it
      was cast.
- [ ] A heal on a party member out of range in the open world shows exact yards ("5 yd").
- [ ] Change target, or wait 10 seconds without casting: the line fades.
- [ ] Healing a friend outside your group in combat never shows "Interface action failed" or
      an ADDON_ACTION_BLOCKED (item and follow checks on friends are skipped in combat).

## 16. Performance

- [ ] /grey > Performance lists every installed addon: loaded ones by memory,
      highest first (compare with the memory Blizzard's AddOn List shows when pointing at an
      addon), then those that aren't loaded, grayed, with the reason (Disabled, Out of date).
- [ ] The total at the top adds up the loaded addons. Colored addon titles show as
      plain text; pointing at a row shows the addon's folder and notes.
- [ ] Opening the page, the game may pause for a moment while it counts (and again every 15
      seconds while the page stays open); Refresh counts at once. With the page closed there
      are no pauses.

## 17. Price on roll popups

- [ ] With Auctionator (and a scan done), roll on a bind-on-equip item in a group: the game's
      roll popup shows just the price under the item's name, above the timer bar, without
      covering the Need/Greed/Pass buttons. With EllesmereUI's skin on, the text is still
      readable.
- [ ] A random-suffix green ("... of the Monkey") shows that suffix's price, as Auctionator's
      tooltip does for the same item.
- [ ] A bind-on-pickup boss drop (vendors buy it) shows what a vendor pays, then a gray
      "(vendor)"; so does a bind-on-equip item Auctionator never saw, or one a vendor pays more
      for than the auction house. An item vendors don't buy and Auctionator never saw: no line.
- [ ] Untick Loot > Show price: the line goes away (also on an open popup).
- [ ] No "Interface action failed" or blocked-action messages around the popups.

## 18. Tooltip IDs

- [ ] With the TooltipID addon still enabled: chat says Grey Tools leaves tooltip IDs to it, and
      tooltips show only TooltipID's lines (no doubles).
- [ ] With TooltipID disabled: an item in your bags shows "Item ID: ..." at the bottom; a
      spell in the spellbook and a buff on you show "Spell ID: ..."; an NPC in the open world
      shows "NPC ID: ..." (in a dungeon: no NPC ID, no error); a quest in the quest log shows
      "Quest ID: ...".
- [ ] Untick Tooltips > NPCs: NPC tooltips lose the line at once (no reload); untick Show IDs on
      tooltips: all lines go.
- [ ] In combat (a dungeon pull), pointing at buffs and items gives no Lua errors.

## 19. Sit button at campfires

- [ ] Walk up to a campfire until you get the Campfire Nearby buff: no button while you walk;
      stop, and a Sit button shows under the middle of the screen. Walk, strafe or jump forward:
      it hides until you stop again (turning on the spot doesn't hide it). Click it: you sit
      down, as with /sit (no "Interface action failed").
- [ ] Sitting: the button greys out and counts down from 1:00; at 0:00 Camp Benefits arrives and
      the button says Sit again. Stand up early: Sit again at once.
- [ ] Pointing at the button before sitting: just "Sit". After the minute: "Sit" and the camp's
      buffs with their icons (Boosted Intellect...). At another campfire: just "Sit" again.
- [ ] Walk away (the buff goes): the button goes. Pull a mob next to a campfire: the button hides
      for the fight and comes back after it (if the buff is still on).
- [ ] /grey move shows a "Sit button" box to drag (campfire or not); Misc > Reset puts it back.
- [ ] Untick Misc > Sit button at campfires: no button by campfires.

## 20. Dungeon Journal tracker

Needs the DungeonJournal addon (ForeverDungeonJournal). `/dj tracker` shows its Dungeon Tracker
for the last run, in or out of a dungeon.

- [ ] The tracker has no gold frame and no dark box: a thin accent line along its top, the book
      icon with a black edge, the dungeon's name in EllesmereUI's accent color, the columns (names
      in gray, values in white) over a faint line, and the boss portraits, all in Grey Tools' font
      with a shadow. It sits like EllesmereUI's quest tracker.
- [ ] The X top right is EllesmereUI's thin white X, brighter under the mouse; it still closes
      the tracker. While a run is going, the reset arrows after the name are white and dim,
      brighter under the mouse, and still reset the tracker (with DungeonJournal's question).
- [ ] A killed boss's portrait: gray, with a small green tick in its bottom right corner (no red
      X). Right-click a boss: its loot row opens under it, flat and dark with a faint edge. A
      group's + opens its bosses' row, styled the same.
- [ ] Right-click the top part: DungeonJournal's Options menu, dark and flat.
- [ ] Dungeons > Tracker background at 60%: a dark background behind it all; back to 0%:
      see-through again. Drag the size grip (bottom right): the lines stay one pixel thin.
- [ ] Untick Dungeons > Modern Dungeon Tracker: DungeonJournal's own look is back at once (gold
      frame, red X, gold title). Tick it again: the modern look at once, no /reload.
- [ ] Change General > Font: the tracker's texts follow. Change EllesmereUI's accent color: the
      name, Rares and the top line follow.
- [ ] In a fight: nothing breaks; clicking a boss's portrait still targets it.

## 21. Waypoints (/way)

TomTom isn't installed any more, so /way is Grey Tools'.

- [ ] `/way 50 50 Test` in a zone: chat says "Waypoint: Test (<zone> 50.0, 50.0), N yd away.", a
      placing sound plays, and an arrow shows low under the middle of the screen (where TomTom's
      arrow was), with "Test" and the distance under it.
- [ ] Turn around: the arrow turns with you, green when you face the spot, red behind you. Walk
      there: the distance counts down; within 10 yards it says "Arrived: Test." with a ping and
      the arrow goes.
- [ ] Open the world map: a gold map-pin marker on the spot, on the zone's map and on the
      continent's, the same size when zooming. The mouse goes through it: clicking the map under it
      works, an icon under it (Questie, Leatrix) keeps its tooltip, the cursor coordinates stay.
- [ ] `/way Elwynn Forest 42.5 61.3`, `/way #1429 42.5 61.3 Hogger`, `/way stormwind 50 50`,
      `/way sw 50 50` (Stormwind) and `/way 42,5 61,3` all work; `/way Nowhere 1 1` says no such
      zone; `/way plaguelands 1 1` lists what it could be.
- [ ] Left-click the arrow: the world map opens on the waypoint's zone. Right-click it: "Waypoint
      removed.". `/way reset all` removes it too. `/way` alone: "You are at: /way #<map> x y"
      (paste it to a friend), and the usage lines have "Grey Tools:" once.
- [ ] Shift+click a spot on the world map: "Waypoint: <zone> x, y" and the arrow leads there. On a
      zoomed or maximized map too. Shift+drag a zoomed map: it pans, no waypoint.
- [ ] Shift+click a Leatrix dungeon entrance or flight point: the waypoint sits on the icon, named
      after it (The Deadmines); Leatrix's dungeon icon also opens its dungeon map, and Shift+clicks
      on that dungeon map set nothing. A Blizzard flight point or a TimmyTools cave: on the icon,
      named. An EllesmereUI travel pin: on the pin, unnamed (and EllesmereUI's own link line).
- [ ] Shift+click a zone on the continent's map: the waypoint is on that zone's map (and the map
      opens it). With chat open for typing, Shift+click links as usual and sets nothing.
      Ctrl+Shift+click: nothing of Grey Tools'. Shift+click the game's own map pin: it shares as
      usual, and the arrow keeps following it.
- [ ] Near a DungeonJournal route line, Shift+click: the waypoint has no name like "Right click to
      remove route".
- [ ] Shift+click a Questie quest giver (!): the waypoint is set and named after the giver, chat says
      once that Questie also asks to hide the quest (answer No); Ctrl+click it instead: the
      waypoint, no question. A Questie flight master or innkeeper icon: no such note.
- [ ] Shift+click a TimmyTools cave entrance: one sound, one chat line, named "<cave> entrance".
- [ ] Waypoints > Shift+click on the world map unticked: Shift+click sets nothing.
- [ ] With a /way set, die and release: "Waypoint: Your corpse (...)" and the arrow leads back to the
      corpse (also from a graveyard in the next zone); the map shows only the game's corpse icon.
      Walking onto the corpse keeps it; accept the resurrection: the arrow goes back to the /way
      waypoint. Die again and take the spirit healer: the same. /reload as a ghost: still led to it.
- [ ] Untick Waypoints > Lead to your corpse: dying leaves the waypoint as it was.
- [ ] Ctrl+click on the world map (the game's map pin): the arrow leads there too, and the map shows
      only the game's pin there (its tooltip offers sharing). /reload: still led there.
- [ ] Ctrl+click a pin, then `/way 40 60 Other`, then /reload and take a loading screen (hearth or a
      portal): the arrow still leads to "Other", not to the pin.
- [ ] Questie: Ctrl+click a quest giver on the map (or the tracker's Set TomTom Target): the arrow
      leads there. TimmyTools: click a cave entrance marker on the map: the arrow leads there.
- [ ] /reload with a waypoint: it is still there. Log another character: its own (none at
      first); back on the first one, its waypoint is still there.
- [ ] Waypoint on another continent: no arrow, "In <zone>" under the name. In a dungeon: the same.
- [ ] /grey move: a "Waypoint arrow" box to drag; Waypoints > Reset puts it back.
- [ ] Untick Waypoints > Waypoints (/way): arrow and marker go; /way says they are off; clicking a
      TimmyTools cave entrance prints its coordinates (as without TomTom). Tick it: back.
- [ ] Set a waypoint in a fight (or arrive in one): the chat line comes after the fight.

## 22. Daily reset countdown

- [ ] Misc > Daily Reset > Next reset > Show: chat says when the next reset is, such as "Next
      daily reset in 3 h 12 min, at 10:00 AM." (10 AM Eastern Standard Time on US realms).
- [ ] Logged in before the reset: "Daily reset in 1 hour." at 9:00, then 30 minutes at 9:30, 10 at
      9:50, 5 at 9:55, 1 at 9:59, and "Daily reset now." at 10:00, each once.
- [ ] In a fight when a line is due: it comes when the fight ends, with the time left then.
- [ ] Untick Daily reset countdown: no lines; tick it again: lines from the next mark on.

## 23. Profession cooldowns

- [ ] On a tailor who has made Mooncloth before, log in: `/cf cd` lists "Mooncloth" with the time
      left (or "ready"). The same on an alchemist (one "Transmute" line), a leatherworker with a
      Salt Shaker in the bags, and a character with Essence of Innovation.
- [ ] A character that never made one: open its profession window once; `/cf cd` lists it.
- [ ] Make Mooncloth: a few seconds later `/cf cd` shows about 95 h for it.
- [ ] On another character, wait for (or log in after) a cooldown's end: "Ready on <name>:
      Mooncloth." once; logging in again doesn't repeat it.
- [ ] A line due during a fight comes when the fight ends.
- [ ] Professions > Say when cooldowns are ready off: no lines; the list still works.
- [ ] `/cf cd forget <name>` drops that character from the list.

## 24. Buffs

Needs a full game restart (new files). First check what the game gives: `/dump
C_Item.GetWeaponEnchantInfo(0)` with an oil on your weapon should list one entry with
enchantType 2 and timeLeft in milliseconds.

- [ ] Zone into a dungeon with a priest and a druid in the group: the counter (left of the
      middle) shows 0/4 or so; it isn't there outside instances (unless Show it everywhere is on).
- [ ] Click it: a checklist window with Arcane Intellect ("You"), Fortitude and Divine Spirit (the
      priest's name in white), Mark of the Wild (the druid's name in orange), boxes empty and
      names dimmed light grey (someone here can give them). An item with none in your bags has a
      red name; with some in your bags it is light grey. As each buff lands, its row gets a green
      tick and its time left where it is, its name turns white, and the count goes up.
- [ ] With two paladins: two blessings expected (Kings and Wisdom on a mage); one paladin: one.
- [ ] Buffs > Lists: New > Empty list, name it, tick Dungeons. Add an Item row with an elixir's ID, a Weapon
      row with Brilliant Wizard Oil (20749), a food (Nightfin Soup 13931) and a Buff row with Mage
      Armor's spell ID. The counter counts them; the window shows each item's bags and bank counts
      (section 40).
- [ ] Click the elixir's row in the list: you drink it. Click the oil's row: the oil goes on your
      main hand (the game asks first if another enchant is on it). Click the food: you sit and eat;
      Well Fed counts it. Click Arcane Intellect (when missing): cast on you.
- [ ] A buff in its last five minutes shows its time in amber, and clicking it renews it.
- [ ] Pull a mob with the list open: it closes, no error and no "Interface action failed"; it
      doesn't come back on its own after the fight. The counter hides in combat and comes back
      a moment after.
- [ ] At a boss with a roleplay intro (an encounter before combat), the counter hides.
- [ ] Right-click the counter: "List in use" with your lists; picking one switches the count (see
      section 47).
- [ ] Export a list; on another character Import the text: a preview, then the list (named
      "X (2)" if the name is taken). Pasting garbage says why it can't be read.
- [ ] The export window sits above the options window; Escape (box focused) closes only it.
- [ ] Move mode shows a "Buffs" box over the counter; dragging moves it; Reset puts it back.
- [ ] In a raid: a warrior's Battle Shout ticked in a list counts only with the warrior in your
      group; Trueshot Aura and Moonkin Aura likewise.
- [ ] Buffs > Lists > New: "Mage presets" first (Arcane, Fire, Frost, each Dungeon and Raid), the
      other classes' presets under Other classes. Make "Arcane Mage: Raid": 13 entries; its
      Scroll of Spirit IV row reads "Scroll of Spirit IV (only without Divine Spirit)".
- [ ] A warlock with a Wizard Oil and a Spellstone on the main hand: both entries count; a rogue's
      poison and sharpening stone on one hand likewise. `/dump C_Item.GetWeaponEnchantInfo(0)`
      should list two enchants then (types 2 and 3) with the enchant IDs in Buffs/WeaponItems.lua.
- [ ] A mage list made from "Arcane Mage: Dungeon": with a staff in hand the Scroll of Imbue
      Precision row counts and a click imbues the staff; with a sword (Sageblade) it isn't
      listed. Scroll of Cat Familiar counts once the cat is out (+12 Intellect).
- [ ] Same list, no priest in the group: Scroll of Spirit IV counts (light grey with some in your
      bags). A priest of level 30 or more joins: its row goes and the count drops by one; it
      stays gone while Divine Spirit is on you. (Confirmed in game 2026-11-29: Forever won't
      apply a Scroll of Spirit IV while Divine Spirit is on you; a weaker buff of a stat can't
      replace a stronger one.)
- [ ] A shaman's list made from "Enhancement Shaman: Dungeon": Windfury Weapon counts once it is
      on the weapon (beside the Shadow Oil, which counts on its own row); a click casts it. If
      `/dump C_Item.GetWeaponEnchantInfo(0)` shows its enchant ID (283, 284, 525 or 1669 by rank),
      Buffs/WeaponItems.lua is right; if the oil and Windfury replace each other, they aren't
      imbues side by side after all.
- [ ] A paladin's preset: the aura row ticks with Devotion, Retribution, Concentration or a
      resistance aura on; a click casts Retribution Aura (Protection, Retribution) or Devotion
      Aura (Holy).

## 25. XP bar

- [ ] Log in on a character below 60: low under the middle of the screen, a bar with "Level N",
      "XP / level's XP (what it still needs)" and the percent on it; "This level: --" for a moment,
      then the time at this level (compare `/played`'s "Time played this level"); "Session: 0m".
      No "Total time played" lines in the chat at login.
- [ ] Type `/played`: the chat prints it as ever.
- [ ] Kill a few mobs over a couple of minutes: "Level-up in" and "(N XP/h)" appear and make sense
      for this session; the session counts up by the minute.
- [ ] With a quest done (objectives complete) in the log: an orange stretch after the purple, the
      percent reads "78.1% (90.4%)" style, and "Quests done" shows its share. Hand it in: the
      purple grows by its XP and the orange goes.
- [ ] Rested (log out in an inn a while): a blue stretch after the orange, "Rested: N%" in blue.
- [ ] `/reload`: the session and the time at this level carry on (no `/played` lines either).
      Log out and back in: the session starts again at 0m.
- [ ] Level up: "This level: 0m", the new level's numbers, and the XP/h keeps counting the XP of
      both levels.
- [ ] At 60: no bar (and no /played asked). /grey > XP Bar > Show the XP bar off:
      gone; on: back.
- [ ] /grey move shows an "XP bar" box to drag; XP Bar > Reset puts it back. Clicks go through
      the bar to the world.
- [ ] XP Bar > Width: drag it to 800, then 300. The bar widens and narrows around its middle; the
      texts above and below stay at its corners, "Level N" at its left end, the percent at its
      right end, the XP numbers in its middle; the fills keep their shares; the move box follows.
- [ ] With RestedXP's leveling tracker on (it asks /played after each quest), no /played lines
      show in the chat, and "This level" stays right.
- [ ] With the game's own XP bar showing (EllesmereUI's XP Bar style "Blizz Default", as in the
      Early Game Mage and Hunter profiles): it's gone while Grey Tools' XP bar is on, and pointing
      at where it was shows no XP text and no rested tooltip. Nothing around it moves.
- [ ] Quit the game fully, start it again and log in on such a character: the game's XP bar
      doesn't show over Grey Tools' (at most for a second after the loading screen). (It used to
      stay until Show the XP bar was switched off and on.)
- [ ] Watch a faction: its reputation bar shows as ever, with its frame (stop watching: it goes).
- [ ] /grey > XP Bar > Show the XP bar off: the game's XP bar is back at once; on:
      gone again. Edit Mode shows the game's XP bar to place; leaving Edit Mode hides it again.
- [ ] Gain XP and level up with the game's bar out of sight, then watch a faction: the reputation
      bar still comes (the game's bar swaps aren't stuck). No errors in BugSack.

## 26. Cooldowns tab

- [ ] Open the Professions window: a pocket watch tab sits under the Prices tab, at the bottom of
      the right-side tabs; its tooltip says "Cooldowns". Professions > Prices tab off: it moves up
      into the Prices tab's place.
- [ ] Click it: a page over the window with "Profession cooldowns", each character (class
      coloured) and under it each cooldown with its icon (Mooncloth, Philosopher's Stone, Salt
      Shaker, Essence of Innovation), the time left and the day and time it's ready, or a green
      "Ready". The caption names the next one. The overview's skill bars don't show through.
- [ ] Leave it open a minute: the times count down. Make Mooncloth with it closed, reopen it: the
      new time shows.
- [ ] With the game's clock on 24-hour time, the ready times are 24-hour.
- [ ] Click the Prices tab, then the Cooldowns tab: each page swaps with the other; a profession
      tab (or the overview's) goes back to its page, which looks as before. Opening a profession
      or closing the window does too.
- [ ] Professions > Cooldowns tab off: the tab goes (and its page, if open); on: back.
- [ ] No errors in BugSack.

## 27. Settings window and setup wizard

Restart the game fully first (the window's files are new).

- [ ] `/grey` opens the window in the middle of the screen, in EllesmereUI's options look: a
      sidebar with Grey Tools and its version, Setup Wizard and Move Frames, then the groups in
      your EllesmereUI accent colour; the page's name in large text with a line about it; the
      text in Expressway. `/grey` again closes it; so do Escape, Close and the X.
- [ ] The sidebar's sections are folded; the one holding the page showing has the accent bar. Click a
      section's name: its pages show under it, its arrow turns down; click again: folded. `/cf` (or a button
      that opens a page) unfolds that page's section. The background is slightly darker than before.
- [ ] Loot > Loot Rolls: a small Defaults button at the title's right. It asks; Defaults: the section's
      settings are back (Show loot rolls off, text size 14, the panel right of the middle), Roll Popup and
      the rest as they were. Alerts > Position has none.
- [ ] Every page shows your current values (nothing changed by the update: flight labels, the XP
      bar, loot rolls and the rest are as they were). Point at a setting: its help shows above
      it. Flip a toggle, drag a slider, type in a slider's box, pick from a dropdown: each takes
      effect at once (`/grey test` for the alerts look).
- [ ] Alerts > Messages, Flight Path > Labels, Buffs > Lists: the tabs show the editors in the new
      look: add a message, pick its sound (it plays), recolour it, move it up and down; type a
      flight label; make a list, add entries, Export and Import one (the dialog sits above the
      window). Performance lists the addons and refreshes.
- [ ] Drag the window by its sidebar or header; it stays on screen. A long dropdown (General >
      Font) scrolls with the mouse wheel; a click beside it closes it.
- [ ] Enter combat with it open: it closes, with a chat line; `/grey` in combat says it opens
      after combat.
- [ ] Reload UI in the footer reloads.
- [ ] Esc > Options > AddOns > Grey Tools: one line and an Open Grey Tools button, which closes the
      game's options and opens the window.
- [ ] Your install: no setup wizard at login. `/grey setup`: the wizard, ticked as your
      features are; Cancel leaves everything as it is.
- [ ] `/timmytools` is TimmyTools' command now (`/timmytools debug`); `/grey` and `/timmy` are Grey Tools'.
- [ ] A new install (a test account, or a copy of WTF without TimmyUI.lua): everything is off but the
      minimap button; half a second after the loading screen the wizard shows over a dimmed screen.
      Tick a few features on both pages, Check All and Uncheck All a card, Back and Next; the summary lists
      them; Finish switches them on without a reload. Log out and in: no wizard again.
- [ ] No errors in BugSack.

## 28. Profiles

- [ ] After the update (a /reload is enough if section 27's restart is done; a full restart if
      not): every setting, frame position and message is as before. `/grey`: the sidebar says
      "Profile: Default"; the Profiles row shows "Tim uses Default", "Used by Tim."
- [ ] New profile: a profile named after the character, in use at once, its name selected in the
      box; type another name and press Enter: renamed. Change a setting and a message: switch back
      to Default in the dropdown: Default's values come back at once (frames move, the feed's
      messages follow, the Professions window's settings too).
- [ ] Copy from..., Reset and Delete each ask first; Cancel and a click beside the box do nothing.
      Delete is greyed out on the profile new characters use.
- [ ] Log in on another character: it uses the profile for new characters; the first one is in
      its list of other characters with its profile; picking another there takes effect at that
      character's next login.
- [ ] `/grey profile` names the profile in use and the others; `/grey profile default` switches;
      in combat it says profiles switch after combat.
- [ ] No errors in BugSack.

## 29. Price history on WoW Forever (fix)

Before this fix no price history was ever saved: on Forever the game's realm name is the realm
instance you landed on, or empty, and history was refused without one. It is now kept per
ruleset and faction ("PvP Alliance"), as Auctionator keeps its prices there. Days before the fix
can't be recovered: Auctionator's public API gives only its last price.

- [ ] After a /reload: open the Professions window, Prices tab, click a favorite: its page shows
      at least one bar, for the day of Auctionator's last scan of it ("A price on 1 day").
- [ ] Scan at the auction house on another day: the favorite gets a second bar for that day,
      also after logging in again (another realm instance).
- [ ] Profiles: the list of characters names them with their surname ("Tim Ashvale"), with no realm.

## 31. XP bar: the done quests' tooltip

- [ ] /reload. With quests ready to turn in, point at the orange part of the XP bar: a tooltip
      "Quests ready to turn in" lists them with their XP, most first, and a Total line with the
      share of the level. Quests not done yet aren't in it.
- [ ] Each quest shows its zone after its name in grey ("Red Linen Goods · Westfall"), the same
      heading it has in the quest log (L); class or profession quests show that heading instead.
- [ ] Collapse that zone's heading in the quest log (click the heading), point at the orange part
      again: its done quests are still listed, and the orange part and "Quests done" stay the same.
- [ ] Hand one in while pointing (or right after): the list and the total follow.
- [ ] Clicking on the bar (orange part included) still reaches the world behind it (camera turns,
      targeting); the purple and blue parts show no tooltip.
- [ ] No errors in BugSack.

## 32. Trinkets (the core of Forever Trinket Menu)

New files and a Bindings.xml: restart the game fully (not just /reload).

- [ ] With Forever Trinket Menu enabled: Grey Tools' trinket bar doesn't show; if "Show the trinket
      bar" was on, chat says Forever Trinket Menu is enabled. `/grey` > Trinkets: the toggle is
      greyed out and its tooltip says why; the setup wizard doesn't offer it. Then disable Forever
      Trinket Menu in the AddOns list and restart.
- [ ] `/grey` > Alerts & Combat > Trinkets: switch on "Show the trinket bar". Two square buttons
      with your trinkets show below the middle of the screen, black edges, accent edge on hover.
- [ ] Spacing: the slider moves the two trinkets apart at once, 0 (touching) to 40 px; type 1: a line one
      screen pixel wide between their black edges (zoom into a screenshot), also after Size changes and
      with the bar somewhere else. Size alone no longer changes the space.
- [ ] Left-click a button: the trinket is used (and its cooldown sweeps with numbers). Right-click:
      not used.
- [ ] Point at a slot: the list opens (upwards for a bar below the middle), the slot's trinket
      first and greyed, your bag trinkets after, with no item tooltip over it (Item tooltips:
      None, also in a profile saved by the first build; pick a place there to get them back). Click a bag trinket: it goes on, the old one goes
      to the bag. Moving the mouse off closes the list a moment later. Escape closes it.
- [ ] In combat: click a trinket in the list: chat says it goes on after combat, the slot shows its
      small icon; it goes on as the fight ends. Again, then right-click the slot: cancelled.
- [ ] During a cast (Hearthstone, mining): the swap waits and goes on as the cast ends. Dead: it
      waits until you are alive.
- [ ] Esc > Options > Keybindings: a Grey Tools section with "Use the top trinket" and "Use the
      bottom trinket". Bind both: the keys show top right on the buttons and use the trinkets, in
      combat too. Unbound, a `/use 13` macro or the trinket itself on an action bar (EllesmereUI's
      included) shows its key there.
- [ ] Rotation tab: add two Use: trinkets to Top (or Alt+click them in the list: their number
      shows), switch on "Rotation for this character". Use the top one: after its buff ends it
      swaps to the other when that is ready (30 s or less left); a ready one isn't swapped out
      unless one higher up is marked Priority. Keep until used: it stays until you use it.
- [ ] Put on a trinket that isn't in the list yourself: a lock shows on the slot and it stays;
      click the lock (or Alt+right-click the slot): the rotation takes over again.
- [ ] Saved queues: save the Top list, load it into Bottom, delete it (it asks first);
      `/grey trinkets load <name> bottom` works too. `/grey trinkets pause` / `resume`.
- [ ] Alerts: when a used trinket is ready, its icon shows in the middle of the screen and fades,
      the button flashes, the picked sound plays; Chat line on: "<trinket> is ready."; Ready soon
      at 30: a fainter icon 30 s before. The Test button shows it.
- [ ] Shift+drag the bar moves it; `/grey move` shows its box; Lock the bar stops Shift+drag.
      Show: In combat / Out of combat; opacity out of and in combat (full while pointed at);
      Vertical layout; Size.
- [ ] A bind-on-equip trinket picked from the list: the game asks before equipping it.
- [ ] On a small screen the settings window's sidebar scrolls; opening Performance scrolls its
      row into view.
- [ ] No errors in BugSack.

## 35. Prices tab favorites = the auction house's favorites

- [ ] With the Prices tab on, open the auction house: everything starred on the Prices tab is now
      starred in the auction house (the star on an item's Buy page), and items starred there (on
      sale) show among the Prices tab's favorites.
- [ ] In the auction house, star an item: it is on the Prices tab's favorites at once (`/reload`
      not needed). Unstar it there: off the tab, its price history kept (its page still shows it).
- [ ] With the auction house open, star an item on the Prices tab (Professions window): its Buy
      page in the auction house shows the star.
- [ ] Away from the auction house, star or unstar an item on the Prices tab; open the auction
      house: it follows.
- [ ] No errors in BugSack.

## 36. Buff lists per profile

- [ ] `/reload` on the character whose profile had picked a list (Buffs > Lists): its lists are
      all there, with the same Dungeons/Raids ticks; the label reads "This profile uses it in:".
- [ ] On a character with another profile that never picked one: Lists says "This profile has no
      lists yet". Make one there; back on the first character, it isn't in that profile's lists.
- [ ] Profiles: switch this character to the other profile; the buff counter and the Lists tab
      follow at once (that profile's lists and picks). Switch back.
- [ ] New profile: the copy has the same lists. Reset asks first and says the buff lists go.
- [ ] No errors in BugSack.

## 37. No help paragraphs in /grey

- [ ] Alerts > Messages, Buffs > Lists, Trinkets > Rotation, Flight Path > Labels, Performance and
      Profiles: no paragraph at the top; the columns, lists and buttons start right under the tabs,
      nothing overlaps or is cut off.
- [ ] Buffs > Lists: the party buff ticks sit right under "PARTY BUFFS".
- [ ] Every page's line under its title fits on one line. Pointing at any setting (and at the
      wizard's cards): its tooltip is a line or two.
- [ ] Pointing at an empty IDs box (Messages or Lists) says to enter the IDs separated by commas.
- [ ] `/grey setup`: the welcome page is its title and one line; Ready lists what you picked.

## 38. Cooldowns tab: gold per day

- [ ] /reload, open a profession window and its Cooldowns tab (the pocket watch): each cooldown
      with its amount and a grey "/day" (green, or red with a minus for a loss), or ?, and at the
      bottom of the page a Total line that adds them up (with "/day" too). No column heading.
- [ ] Point at a cooldown: the craft (an alchemist's best transmute, such as Transmute:
      Arcanite), "Cost ... · Sells ... (AH)" and "... profit every N days" (Mooncloth 4, Arcanite 2,
      an elemental transmute 1, the Salt Shaker 3). Compare with the recipe list's profit for that
      recipe: the same, divided by the days.
- [ ] An alt alchemist that hasn't logged in since this version: its transmute shows ?, and
      pointing at it says to log in on it. Log in on it once, then back: its best transmute counts.
- [ ] After an Auctionator scan, the amounts follow (the tab open).
- [ ] No errors in BugSack.

## 39. Cooldown countdown and login reminder

A new file: restart the game (a /reload doesn't load it).

- [ ] /grey > Professions, under Cooldowns: Countdown in chat and Reminder at login, both off.
- [ ] Countdown in chat on, with a cooldown (any character's) ready in a bit over an hour: chat
      says "<cooldown> on <character> ready in 1 hour.", then 30, 10, 5 minutes and 1 minute, then
      "Ready on <character>: <cooldown>." (once, also with Say when cooldowns are ready on).
- [ ] A line due during a fight comes as the fight ends, with the minutes left then.
- [ ] Reminder at login on: log out and in (not a /reload) with a cooldown ready or under 8 hours
      away: a few seconds after the loading screen, a "Profession cooldowns · within 8 hours"
      window lists those (each character in its class colour, the time left or Ready); none 8 hours
      or more away. X and Escape close it. A /reload shows nothing.
- [ ] Nothing ready within 8 hours: no window at login.
- [ ] No errors in BugSack.

## 40. The buff checklist window

- [ ] In a dungeon or raid with a list picked, click the buff counter: a window in the middle of
      the screen (no longer beside the counter) titled "Buffs", with the list's name and the count.
- [ ] Sections in this order: SELF BUFFS (Mage Armor and other spells of your list), PARTY BUFFS
      (class buffs, then blessings), ITEMS. A section with nothing in it isn't there.
- [ ] Items: one column "Bags" with how many are in your bags; none while the buff is missing: a
      red 0. A weapon oil or stone has its hand in grey right after its name ("Brilliant Wizard Oil
      Main hand"), ticked or not.
- [ ] The counts are at the window's right edge, under their heading; an active item's time left is
      just before its count; self and party buffs have their time (or who can give them) at that
      same right edge. No hint line at the bottom.
- [ ] The button beside the X (the banker's purse, dim until pointed at, "Show in banks"): the column
      turns into "Banks", each item's bank and Warbank count together (a dash for none), matching
      both banks, away from them too; the button becomes a bag ("Show in bags"). Click again: bags.
      The choice stays over closing it, a /reload and per profile.
- [ ] Use an elixir, deposit or withdraw some at the bank with the window open: the counts follow
      within a second.
- [ ] Drag it by its header or an empty part: it stays there, also after closing and opening it;
      a /reload puts it back in the middle. X, Escape and the counter close it.
- [ ] Clicking rows still uses the item, puts the oil on the weapon or casts the buff.
- [ ] Pull a mob with it open: it closes, with no error and no "Interface action failed".
- [ ] No errors in BugSack.

## 41. Potions in buff lists

- [ ] After a /reload, /grey > Buffs > Lists: each list made from a built-in preset and still named
      after it ("Arcane Mage: Raid") has potions under its entries, a POTIONS table with IDS and ANY
      OF; a list of your own has an empty one. The names line up with the entries' names.
- [ ] Add potion: a new row at the list's end, ready for IDs. Type "20520, 12662": "Dark Rune, Demonic
      Rune" with the rune's icon. Up, down and remove work; the entries stay as they were.
- [ ] With the list scrolled to the potions, Add item scrolls up to the new entry's row.
- [ ] The counter's window ends with POTIONS: those in your bags ticked, with how many (a row's items
      together), the others' names and 0 in red. The tooltip is the item's, without a click line, and
      clicking the row drinks nothing.
- [ ] The count (6/8) is the same as without the potions; all buffs up is the green tick even with a
      potion missing.
- [ ] Drink one, trade some or take them out of the mailbox with the window open: the count follows
      within a second. The header's button shows the banks' counts; the ticks stay your bags'.
- [ ] In a raid with a full list the window shows every row without scrolling (if it's at most 70% of
      the screen), and opens in the middle.
- [ ] Export a list with potions and import it: the preview counts them, and the new list has them.
- [ ] No errors in BugSack.

## 42. Guild roster: search and filters

New files: restart the game (a /reload doesn't load them).

- [ ] /grey > Social > Guild: Search and filters (your pick from Misc is kept). On the guild roster a
      "Search members" box at the top right and a Filters button at the left, where Show Offline Members
      was. Not on the chat, info or other tabs.
- [ ] Type part of a name: only those members show, as the roster shows them (level, class icon, name
      in class colour, crown, zone, rank, note), under the same column names. Clicking a column name
      sorts them. Offline members are grey with how long ago they were on.
- [ ] Left-click a match: the game's detail window for that member. Right-click: its menu, with
      Whisper, Invite and the rest.
- [ ] The same for a member far down the roster (an offline one): the right person's window opens, and
      nothing flickers or sticks out of the window.
- [ ] As an officer or the guild master, from a match's detail window: change a rank and back, edit
      the note. No "blocked" message. Clear the search and do the same from the roster itself.
- [ ] The X and Escape bring the whole roster back, as do closing the window and changing tabs. With
      many matches the wheel scrolls them.
- [ ] Filters: the panel opens under the button, over the column names and the roster, with Everyone,
      Online and Offline and the guild's classes with their counts. A click elsewhere closes it.
- [ ] Online: the roster as with Show Offline Members unticked; the button says Online. After a /reload
      it still does. Change a rank or a note there: no "blocked" message. Everyone: all of them again.
- [ ] Offline: only offline members. Tick Mage, then a second class: the button says "Offline, Mage",
      then "Offline, 2 classes". Search a name among them. Clear: the whole roster.
- [ ] With Online picked, search an offline member: "Only offline members match."
- [ ] In combat, a click on a match, and Online or Everyone, say "Not in combat."; classes still filter.
- [ ] Switch Search and filters off: the game's Show Offline Members is back.
- [ ] Opening and closing the guild window in combat gives no error. No errors in BugSack.

## 43. Minimap button

New files (code and picture): restart the game (a /reload doesn't load them).

- [ ] With EllesmereUI's minimap: without switching anything on, it is in the group of addon buttons, as
      "Grey Tools", the GREY logo filling its box. Its minimap options can ungroup it onto the row.
- [ ] Click it: the settings open; click again: they close. In combat, chat says they can't open.
- [ ] /grey > General > Minimap button: off, it's gone from the group; on, it's in it again, at once and
      never on the map itself.
- [ ] Without EllesmereUI: a round button in the gold ring, the GREY logo centred in it. Drag it around the
      map; it stays there after a /reload, per profile.
- [ ] No errors in BugSack.

## 44. Guild changelog

New files: restart the game (a /reload doesn't load them).

- [ ] /grey > Social > Guild > Keep a changelog: switch it on. The guild window has a tab with a book right
      below Info, in the other tabs' look (with EllesmereUI: the icon in a flat box), and the map tab that
      was there is one place further down. Pointing at it says "Changelog".
- [ ] Click it: the changelog in place of the roster, chat or info, nothing of those showing through or
      reacting to the mouse; at first "No one has joined or left since" today. Each of the game's tabs
      brings its page back, also the one you came from, with its search and scroll as they were.
- [ ] As the guild master, after going to the Changelog tab and back to the roster: change a rank and
      back, edit a note. No "blocked" message.
- [ ] Close the window on the Changelog tab and open it again: it opens on the game's page. Make it small
      and large again from there too.
- [ ] Have someone join or leave (or invite and remove an alt) while you are logged out, and log in: after
      a few seconds a window lists them under "While you were away" (as does the tab), with who removed or
      invited them and about when. Close it: at the next login it stays away.
- [ ] The same while you play: no window; within a minute or so the change is in the changelog with its
      time. `/grey guild` opens and closes it.
- [ ] A /reload right after a change lists it too.
- [ ] Pointing at a row: class and level, rank, their note, how and when.
- [ ] Show at login off: no window; the tab has an orange mark, and "2 new" in its tooltip, until you have
      looked.
- [ ] An alt in another guild, or in none: that guild's own changelog, or "You're not in a guild."
- [ ] With the Professions part's login reminder too: the two windows side by side.
- [ ] No errors in BugSack.

## 45. Buff counter: always there when it should be

- [ ] Buffs > Show the buff counter on, Show it everywhere off. `/grey move`: the box says "Buffs (in
      dungeons and raids)"; with Show it everywhere on, just "Buffs".
- [ ] In a dungeon, with no list picked for dungeons and no class buff on you: the counter shows 0/0
      with a tick. Right-click it: pick a list; the count follows.
- [ ] `/grey status`: a "buff counter:" line, such as "shown, 3/8, list: ..." or "hidden outside dungeons
      and raids (Show it everywhere is off)".
- [ ] No errors in BugSack.

## 46. Buff lists: the add buttons under their rows

- [ ] Buffs > Lists: **Add item** sits right under the last item (or buff) row, **Add potion** right under
      the last potion. Each moves down as a row is added and stays in view, so it can be clicked again.
- [ ] A full list (40 items, 20 potions) says so beside that button.

## 47. Buff counter: the list in use

- [ ] Lists tab: one list ticked for Dungeons, another for Raids. In town (Show it everywhere on),
      right-click the counter: "List in use", each list marked "(dungeons)" or "(raids)". Pick a third
      one: the counter follows, and the Lists tab's ticks are as they were. Pick None: the same.
- [ ] Enter a dungeon: its list is in use. Switch to another there; after a /reload it is still in use.
- [ ] Enter a raid: the raids' list. Back in town it stays; the next dungeon brings the dungeons' list.

## 48. Loot council

Needs two players at least (three to see a council member who isn't the master looter). Make a raid,
set master loot (a threshold of Uncommon or Rare makes testing easy: any drop at or above it counts),
and on the master looter tick Loot > **Run the loot council**.

- [ ] As raid leader, enter a raid instance: a small Loot Council window with the instance's name and the
      Run the loot council switch. Flip it: the settings page agrees. Leave and come back, another raid, a
      /reload: not asked again. Log out and back in: asked again. Raiders aren't asked.
- [ ] A raider who never opened /grey (a new install, or one from before 0.1.9) gets the popup with
      nothing turned on.
- [ ] Solo first: `/grey council test`. The council window with five items (two instances) and made-up
      raiders: BiS first by roll, then Upgrade, OS and Pass, then No answer; gear icons with item levels and
      "+7"-style differences; notes in full on hover. Right-click a raider: Award; the item's line and the
      header name them. End session (two clicks) closes it. Nothing appears for anyone else.
- [ ] The master looter loots a corpse: each raider's window opens with the items at or above the
      threshold (after the fight, if one is on), the newest first, nothing picked. Opening the corpse again
      adds nothing.
- [ ] A raider picks Need with a note and clicks Submit: the window closes, and the master looter's council
      window shows the answer, with a roll and what they wear there. `/grey loot`: Pass, Submit, then Need
      again: the same roll.
- [ ] Loot in two instances (or an instance and a world boss's zone): the council window, titled Loot
      Council, has a filter over the items, "All instances (N)". Its menu lists each place with its count;
      picking one shows only its items, and the picked item's line names the place. Items added from bags
      are under Other.
- [ ] OS: a raider answers OS (its button's tooltip says off-spec): the council window lists it after the
      Needs, with a roll, and the item's line says "1 OS". Changed to Need and back: the same roll.
- [ ] Back and Next: after two bosses, the window says "2 / 2  ·  <boss>"; Back shows the first drop with
      your answers. Change one there and Submit: the council sees the change. Two bosses down during one
      fight: after it, the first drop shows with Next lit; Submit goes on to the second.
- [ ] The next corpse: the window shows only its items, nothing picked, no notes. Close it with its X:
      nothing is sent, and those items don't pop up again (`/grey loot` has them). Type a note while another
      corpse is looted: the note stays on its item.
- [ ] Council: the raid leader (or the master looter) ticks a member; that member's `/grey council` shows
      the answers. A raider who isn't on it gets their own list and a chat line instead.
- [ ] The master looter clicks a raider > Award: every window shows the winner; the winner gets a
      chat line and can't change their answer. Clear award: open again.
- [ ] Right-click an item > Remove: gone from the raiders' windows; Put back brings it back.
- [ ] Master looter: loot the item, open a trade with the winner: the trade window stays empty until you put
      the item in it. Trade it: the item's line says "(traded)". The council window shows each held item's
      trade time left.
- [ ] Loot an epic with Run the loot council off, turn it on, **Add from bags**: it joins the session.
- [ ] A /reload on the master looter while a raider answers: after it, the answer is there. A /reload on
      a raider: their answers are still picked.
- [ ] Someone joins the raid after the loot: their window opens with the items.
- [ ] Loot council popups off on a raider: no window; `/grey loot` still opens it.
- [ ] No errors in BugSack.

## 49. Buff list: Shop at the auction house

New file: restart the game fully (not just /reload). Needs Auctionator.

- [ ] Open the buff list window away from the auction house: no Shop button.
- [ ] At the auction house, with the window open (or opened there): a Shop button at its bottom right.
      Click it: Auctionator's Shopping tab opens and searches a list named "Grey Tools: <your list>" for the
      list's elixirs, flasks, foods (every alternative), oils and potions; class buffs aren't in it.
- [ ] Close the auction house: the button goes, the window shrinks back.
- [ ] Another list in use (right-click the counter): Shop searches that one's items.
- [ ] No errors in BugSack.

## 50. BiS Tracker

New files: restart the game fully (not just /reload).

- [ ] `/grey bis` the first time: your class's lists by spec. Pick one: the window shows every slot with its
      item (names may take a moment the first time), where it comes from, and a tick on what you have
      (green: worn; grey: in your bags or bank). The title bar counts them. `/grey bis` again: shut.
- [ ] The button over the list: another list; back: the first one again.
- [ ] On a guide's list, click Head: a window beside the list with the list's item and the guide's ranking, each
      with a source, a line saying it can't be changed, and no box, BiS or Alt.
- [ ] New list: a box where the list's button was, with a name in it ("Arcane Raid BiS"). Type one, Enter: the
      button shows it. The list is the guide's, slot for slot.
- [ ] Click Head again: type an item ID: the item shows on top; BiS (or Enter) puts it in the slot. Nonsense, or
      another slot's item: a red line says what is wrong.
- [ ] With the cursor in the box ("Item ID or linked item"), Shift-click an item in your bags: its ID is in
      the box.
- [ ] Alt on two of them: they show under Head. BiS on one: it is the slot's item and no longer under it.
- [ ] The button over the list: the guides' lists, then "Your lists" with yours. The guide's list is unchanged.
- [ ] Rename: the box again; Escape keeps the old name. Delete, Delete again: gone, the guide's list is shown.
- [ ] Your old changes to a guide's list (if you had any): a list of yours, "<spec> <list>, edited", with them.
- [ ] Zone into a dungeon or a raid with some of your list's drops: those rows light up, with "N items from
      <instance>" over the list. In Hyjal Summit a raid set's shoulders, chest and boots light up; in The Barrow
      Deeps its hands and legs.
      Loot one: ticked, no longer lit. Outside: nothing lit.
- [ ] Sources name the boss: Signet of Darkhallow "Sonya Darkhallow, The Barrow Deeps" (a caster's raid list,
      Ring 1). A rogue has raid lists too.
- [ ] Point at a raid set's piece: the tooltip names its boss and the token. Shift-click links an item,
      Ctrl-click tries it on.
- [ ] A /reload: your lists, their items and alternatives are still there. Another character has their own.
- [ ] Move the window to the screen's right edge and click a slot: its window opens on the left.
- [ ] Loot page: BiS Tracker > Open list opens the window and closes the settings.
- [ ] No errors in BugSack.

## 51. Buff list: the padlock

- [ ] In town, with Show it everywhere on, open the buff list window: a shut white padlock left of the bags and
      banks button. Click an elixir you carry: it isn't used, and the padlock turns red for a moment. The row's
      tooltip says it's locked. A buff of your own (Arcane Intellect) is still cast.
- [ ] Click the padlock: open and amber. Now a click uses the elixir. Close the window and open it again: locked.
- [ ] In a dungeon or a raid: the padlock is open and white, and a click uses items as before.
- [ ] Lock it in there: it stays locked after closing the window and after a fight. Leave and go back in: unlocked.
- [ ] No errors in BugSack.

## 52. Loot council: council awards, the raid warning and the log

New files: restart the game fully (not just /reload). The master looter and the council member need this version.

- [ ] Alone: `/grey lc test`, click a raider, Award: the item's line names them, and a chat line only you see
      says "Raid warning: ... won [...]". Log (the window's button): the item under "Test"; End session: gone.
- [ ] In a raid, a council member who isn't the master looter points at a raider in the Loot Council window:
      "Click to award." Click, Award: "Asking <master looter>..." for a moment, then every window shows the
      winner, who gets a chat line.
- [ ] One raid warning for it, "<name> won [item]", from the council member if they are the leader or an
      assistant, else from the master looter. The master looter's own awards: from them.
- [ ] The item to someone else: "Correction: <name> won [item]". Clear award: no message.
- [ ] Award during a boss fight: the raid warning comes after the fight.
- [ ] Announce winners off: no raid warning for your awards.
- [ ] Log, or `/grey lc log`: tonight's session on top under its day and instance, with item, boss, winner and
      BiS, Upgrade or OS. Type a raider's name, then an instance after it: only those items. Point at a row:
      the item, the roll, who awarded it.
- [ ] End session, /reload, log out and in, another character: the log is still there.
- [ ] The master looter trades an item to its winner: the council's windows say "(traded)" too.
- [ ] No errors in BugSack.

## 53. Loot council: the master loot warning

A /reload is enough (no new files). Needs a raid with two people with this version at least.

- [ ] Raid leader with Run the loot council on, in a raid instance under group loot: "Master loot is off" opens
      (under the Run the loot council window when that's open too): "Turn it on, with you as master looter?".
      Turn on: master loot, you the master looter; the warning closes.
- [ ] An assistant in the instance: "Only the raid leader, <name>, can turn it on.", and OK. A raider: nothing.
- [ ] The leader switches to group loot: both are warned again. Master loot back on: both warnings close.
- [ ] Not now (or OK), a fight a minute later: nothing. The end of a fight 5 minutes after closing it: back.
- [ ] The loot method changes during a fight: the warning comes after it.
- [ ] The leader without Run the loot council and an assistant with it: the leader's warning names the
      assistant; Turn on makes them master looter.
- [ ] Master loot warning off on the Loot page: no warning. A dungeon, or out in the world: none.
- [ ] No errors in BugSack.

## 54. The new name: Grey Tools

A /reload is enough for everything but the AddOns list, which shows the new name after a game restart.

- [ ] `/grey` opens the settings window, titled Grey Tools; again: shut. Everything is as you left it: your
      profile, the frames' places, buff lists, BiS lists and `/grey lc log`.
- [ ] `/timmy` and your macros with it still work; `/tui` is no command any more. Chat lines start with
      "Grey Tools:".
- [ ] Your trinket keys still work; Esc > Options > Keybindings lists them under Grey Tools.
- [ ] The minimap button's tooltip and Esc > Options > AddOns say Grey Tools.
- [ ] In a raid with someone still on TimmyUI 0.1.19 or older: loot council items, answers and awards go both
      ways.
- [ ] No errors in BugSack.

## 55. Loot council: BiS and Upgrade

A /reload is enough. The master looter and the raiders need this version.

- [ ] A raider's window: BiS, Upgrade, OS and Pass over the note, none cut off; pointing at BiS, Upgrade or OS
      says what it means. Pick one, then another: only the last one lit. Submit.
- [ ] The Loot Council window: BiS first, then Upgrade, then OS, each with a roll, then Pass and No answer; the
      answer in purple for BiS, green for Upgrade. The item's line: "2 BiS  ·  1 Upgrade  ·  1 OS".
- [ ] Award it: the item's line shows the winner instead of the counts. Log: BiS or Upgrade on its line.
- [ ] Someone still on 0.1.20 or older answers Need: it shows as Need, after the Upgrades. Their window shows
      your BiS or Upgrade as Need.
- [ ] `/grey lc test`: the made-up raiders answer all four.
- [ ] No errors in BugSack.

## 56. Newer version warning

New file: restart the game fully. Needs two people with Grey Tools at least (guild or group).

- [ ] General: an Updates header with "Newer version warning", on.
- [ ] Both on this version: no chat line about versions, at login or later.
- [ ] Once a newer release is out: whoever updated logs in; anyone online in the guild with an older one gets
      "Grey Tools <new> is out; you have <old>. Update it on CurseForge." once, about 10 seconds later. Someone
      with the old one who logs in later gets it too (an updated guildmate answers).
- [ ] The same in a group without a guild: joining the group is enough.
- [ ] Your own development build (0.1.x-dev) never makes anyone see the line.
- [ ] No errors in BugSack.

## 57. The GREY logo

New file (a picture): restart the game.

- [ ] The minimap button shows the yellow GREY logo on black, inside its ring (or in EllesmereUI's group).
- [ ] Esc > AddOns (the AddOns list): Grey Tools has the same logo as its icon.

## 58. /grey version

New file: restart the game. Needs a group with others on this version.

- [ ] `/grey version` in a raid: a window "Grey Tools versions", "Asking your group...", Ask again greyed. In a
      few seconds every member is in it: OLDER (oldest first, orange), UP TO DATE (green), TEST BUILDS, NO
      ANSWER (those without Grey Tools); "n of m answered" on top. Nothing in chat.
- [ ] Someone on 0.1.21 who joined after you: under OLDER with 0.1.21. Someone on 0.1.20 or older: NO ANSWER.
- [ ] Ask again: asks once more. Someone leaves the raid with it open: their row goes.
- [ ] `/grey version` again, Escape or the X: shut. Alone: your own version, "Not in a group".
- [ ] No errors in BugSack.

## 59. Boss loot reminder

New file: restart the game.

- [ ] Loot page: a Boss Loot header first, "Boss loot reminder" off. Switch it on; Test: two names high above the
      middle of the screen, with a sound. Move and Reset work, and Sound > None is silent.
- [ ] A dungeon boss dies: "Loot: <boss>" at once, in combat too. Loot it all: the name goes.
- [ ] Leave an item on it: "<boss> (1 left)". Take it: gone.
- [ ] A boss someone else loots, with nothing for you: no name, or it goes as they loot.
- [ ] Run on without looting: the sound after 30 seconds, or as the next fight ends.
- [ ] Leave the dungeon with a boss unlooted: "Left behind: <boss>" in red for a minute, and a chat line. Go back
      in: "Loot: <boss>" again. After a reset: nothing.
- [ ] Die and run back in: no "left behind", and the name is there again.
- [ ] A /reload with a boss unlooted: still named. Click a name: gone, also after a /reload.
- [ ] A boss whose loot is in a chest (The Seven, King Gordok; Nythus, Del'lynar Songwood, Sonya Darkhallow): the
      chest is named until you open it, or until someone gets an item out of it.
- [ ] In a master loot raid: as master looter, a boss stays named until you have taken everything. As a raider:
      does a boss you can take nothing from get named, and does opening its corpse once clear it?
- [ ] No errors in BugSack.
