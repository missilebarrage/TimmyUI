# In-game verification

Run with BugSack open and `/console taintLog 1` (the taint log is in `Logs/taint.log`), on
Tailoring first, then once in every other profession you have (section 7). Riskiest first.

## 1. Selecting and crafting

- Click recipes in the compact recipe list: Blizzard's panel follows at once.
- Create and Create All craft the selected recipe.
- The profession tabs on the right still switch professions, also in combat.
- Close and reopen the window: no "Interface action failed" and nothing about the Professions part in
  the taint log.

## 2. The list

- Blizzard's list is invisible and can't be clicked or scrolled through the Professions part's.
- The mouse wheel scrolls the compact recipe list.
- The search box and the filter menu (Has skill up, Have materials, Slots) change the list at once.
- Switching to the book page and back keeps the list.
- Another profession shows Blizzard's list unchanged.
- Names are colored like Blizzard's difficulty (also with a racial bonus); with the skill-up icons
  option, icons show where Blizzard's would.

## 3. Profits

- Thread and dyes count at their vendor price before any auction scan; the row tooltip says
  "vendor".
- After an auction house scan with Auctionator, the profits change within a few seconds.
- A recipe whose reagent has no price shows `?`.

## 4. Reagent clicks

- Click Bolt of Linen Cloth under a recipe that uses it: the Bolt of Linen Cloth recipe gets
  selected. Thread does nothing. Shift-click still links. It keeps working after switching
  recipes many times.

## 5. Reagent costs

- Under the reagents: one line per reagent with a ticked box and its price, then Total and
  Profit; Auctionator's "To Craft / Profit" lines are gone.
- Untick a reagent: Total, Profit and the list's profit change at once, also for other recipes
  using it; still unticked after a /reload.
- At the auction house the panel's Search button shows above its lines; it opens Auctionator's
  Shopping tab with the crafted item and the ticked reagents (unticked ones left out). Away from
  the auction house the button is gone.
- A recipe with five or more reagents (two columns): the panel doesn't run into Track Recipe or
  the Create buttons.
- Auctionator's "Show crafting costs in the crafting view" is unticked after the first login with
  the Professions part; the first recipe after opening the window shows no Auctionator text under the
  panel.
- The "Show reagent costs" option off: the panel goes, Auctionator's option is ticked again and its
  line comes back.

## 6. Fresh launch

- A new character or an emptied cache: rows have names; profits fill in as item data arrives.

## 7. Every profession

For each profession you have (also Mining's smelting, Cooking, First Aid, Poisons and the Camping
recipes of Herbalism, Skinning and Fishing): the list replaces Blizzard's, profits show (vials,
flux, spices and the like at their vendor price), reagent clicks work, and Enchanting's
enchantments show their reagent cost as a loss.

## Results

- 2026-10-22, build 70532: nothing worked. Opening the window raised "FontString:SetText(): Font
  not set" in the new cost panel (its Total label had no font yet), which stopped the Professions part
  from hooking into the window. Fixed; the test fake now refuses text on a font-less FontString as
  the client does, and the cost panel and reagent clicks are set up isolated from the list, so an
  error in one of them no longer takes the list down. Blizzard's professions code changes between
  70374 and 70532 (gamepad footers, flyout and list-row tooltip guards, output name width) don't
  touch what the Professions part hooks.

- 2026-10-14, build 70374, Tailoring 150/150, first development version (with the features since
  removed): `OpenRecipe` selected synchronously (list rebuilt inside the call, 6.9 ms); recipe,
  reagent and difficulty data matched the game for all 37 learned recipes; every API Craft
  Forever uses exists. Sections 1 to 5 not checked yet with this version.
