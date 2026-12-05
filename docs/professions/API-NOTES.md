# API notes

Facts about the WoW: Forever client (build 1.60.1.70338-70532, game type "camelot") that Craft
Forever relies on. Sources are files of Blizzard's UI (Gethe/wow-ui-source, branch `forever`;
paths under `Interface/AddOns/`), unless marked as checked in game.

## Auctionator

- Its public API (`Auctionator.API.v1`) gives an item's last auction price and its age in days
  (`GetAuctionPriceByItemID`, `GetAuctionAgeByItemID`), no history: the Prices tab keeps its own
  (`Model/PriceHistory.lua`). Its days start at local midnight (`Source/Database/Mixin.lua`:
  days since `time({ year = 2020, month = 1, day = 1, hour = 0 })`), and an age is today's day
  minus the day it last saw the item. On Forever its prices are kept per faction and per ruleset
  (`Source_ModernAH/Variables/Main.lua`: with `RegionalUniqueNamesEnabled()`, the PvP / PvE / RP /
  RPPvP / HC ruleset from `C_GameRules.IsGameRuleActive(Enum.GameRule.*Ruleset)`), so the history
  is kept the same way ("PvP Alliance"). Don't key anything on `GetRealmName()` there: it names
  the realm instance you landed on ("CAMWOW US2 Realm 2 PvP", "Realm 4" another day) or returns
  "" (2026-12-03: every price history write was skipped for that reason; the user's saved data
  had favorites but no history table at all).

## The Professions window

- Camelot uses the retail-style `ProfessionsFrame` (Blizzard_Professions, LoadOnDemand, shown on
  TRADE_SKILL_SHOW). It is 673x594, has no maximize/minimize and no bottom tabs
  (`Blizzard_Professions/Camelot/Blizzard_ProfessionsFrame.xml`).
- Its tabs are down the right side: `ProfessionsOverviewTab` (ID 1, the overview, `BookPage`), then
  `Professions1Tab`..`Professions7Tab` (`rightProfessionTabs`, IDs 2-8), each anchored under the
  one before (y -2). `RefreshRightTabs` shows one per profession that has recipes, always the
  first ones, and runs on the window's OnShow, TRADE_SKILL_SHOW and SKILL_LINES_CHANGED
  (`Camelot/Blizzard_ProfessionsFrame.lua`). They're `LargeSideTabButtonTemplate` frames, not
  buttons: a click is an OnMouseUp passed to `customMouseUpHandler`, and `SetChecked` shows
  `SelectedTexture` (`Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.lua`). `RightTabSelected(tab)`
  sets `selectedGamepadTabID` to the tab's ID and checks only that tab. A profession tab's click
  casts the profession's spell (`C_SpellBook.CastSpellBookItem`, protected), so addon code never
  clicks one (`Blizzard_ProfessionsTemplates.lua`).
- Some parts of the pages are in strata HIGH, above the window (MEDIUM): the recipes' rank bar at
  (110, -40) (`Blizzard_ProfessionsCrafting.xml`) and every skill bar on the overview
  (`StatusBar` in `Blizzard_ProfessionsBook/Camelot/Blizzard_ProfessionsBookTemplates.xml`). No
  frame of the window's own strata can cover them (seen in game, 2026-11-30: they showed through
  the first Prices page), but a parent's alpha reaches them, so the Prices page sets both pages'
  alpha to 0 while it shows (never Show/Hide: their scripts would run as the addon's and taint
  them). The overview's first card starts at y -41; the recipe list at y -72. The window's border
  and corner ring (`NineSlice`, frame level 500), portrait (400) and title (510) draw over any page.
- `CraftingPage.RecipeList` (304 wide): FilterDropdown, SearchBox, ScrollBox (a WowScrollBoxList
  with a tree list view), ScrollBar, NoResultsText (`Blizzard_ProfessionsRecipeList.xml`).
- `CraftingPage.SchematicForm` (360x484) sits right of the list; Create, Create All and the count
  box are children of CraftingPage below it.
- Native rows are 20 px and colored learned/unlearned only; difficulty shows as small icons, and
  only when `canSkillUp` is true (`Blizzard_ProfessionsRecipeList.lua`).
- Selecting a recipe: the Professions part calls `CraftingPage:SelectRecipe(recipeInfo)`, what a click
  in Blizzard's own list runs (`OnRecipeSelected`): the form shows the recipe at once, then the
  hidden native list selects it (`RecipeList:SelectRecipe`, which skips collapsed categories and
  only re-inits the form when its `previousRecipeID` changes).
- `C_TradeSkillUI.OpenRecipe` is not used. It answers with OPEN_RECIPE_RESPONSE, usually
  synchronously (checked in game: the list rebuilt inside the call, 6.9 ms), but Blizzard defers
  the answer until the next TRADE_SKILL_LIST_UPDATE while `IsDataSourceChanging()` is true, and
  the call itself triggers a list update. Seen in game (2026-10-14): now and then a click selected
  nothing.
- Reagent slot buttons get new OnEnter/OnClick/OnMouseDown scripts on every recipe, never
  OnMouseUp (`Blizzard_ProfessionsRecipeSlotBase.lua`); a plain left-click on a basic reagent
  does nothing natively.
- Never Hide/Show `SchematicForm` from addon code: its OnShow re-runs Init. the Professions part only
  changes alphas, posts hooks and reads Blizzard's tables.
- A FontString created without a template refuses text until it has a font
  (`FontString:SetText(): Font not set`): set the font object first.

## Recipes (checked in game, Tailoring, 2026-10-14)

- `GetAllRecipeIDs` lists learned and unlearned recipes alike (471 for Tailoring: 37 learned,
  434 unlearned, Season of Discovery ones included); `GetRecipeInfo(id).learned` tells them apart.
- `GetRecipeSchematic` gives reagents, product and yield for any recipe; reagents and products
  matched the DB2 tables for all 37 learned recipes.
- `relativeDifficulty` (0 orange, 1 yellow, 2 green, 3 gray) matched DB2's skill thresholds for
  all 37 learned recipes; `maxTrivialLevel` is the gray threshold. No API gives a skill-up chance.
- At Tailoring 150/150 (the Journeyman cap) every sampled recipe reported `canSkillUp = false`;
  the learned ones sampled were gray anyway.
- `GetRecipeSourceText` returns nothing on Forever.

## Other APIs

- Global `GetItemInfo` is absent; `C_Item.GetItemInfo` gives the sell price (11th value) and bind
  type (14th) once the item is cached; `C_Item.RequestLoadItemDataByID` then
  ITEM_DATA_LOAD_RESULT loads it.
- EllesmereUI's skin hides textures placed directly on SchematicForm and RecipeList and restyles
  unnamed child frames: the Professions part's frames are named and own their textures.
- Auctionator (v340) API v1: `GetAuctionPriceByItemID` (may be fractional),
  `GetAuctionAgeByItemID`, `GetVendorPriceByItemID` (only merchants the player opened),
  `RegisterForDBUpdate` (called inside its scan processing).
- Auctionator (341) shows its crafting line in `AuctionatorCraftingInfoProfessionsFrame`, a child
  of SchematicForm (frame level 520, 300 wide): a `Total` FontString ("To Craft" and "Profit") and
  a `SearchButton` at its top right, shown only at the auction house. It places itself below the
  lowest reagent container after every form Init (`ShowIfRelevant`) and sets the text in
  `UpdateTotal` (also after price updates). the Professions part post-hooks `UpdateTotal` and
  `UpdateSearchButton` to blank the text and keep the frame only as tall as the Search button.
- Auctionator's search: `Auctionator.API.v1.MultiSearchAdvanced(callerID, terms)` with
  `{ searchString = name, isExact = true, quantity = n }` terms (its own crafting Search button
  sends the crafted item with quantity 0, then the reagents, skipping bound items). It errors unless
  the auction house is open, switches to its Shopping tab and fills a temporary list named
  "<callerID> (temporary)". The auction house opening and closing come as
  PLAYER_INTERACTION_MANAGER_FRAME_SHOW/HIDE with `Enum.PlayerInteractionType.Auctioneer`.
- Auctionator's settings: `Auctionator.Config.Get/Set(Auctionator.Config.Options.CRAFTING_INFO_SHOW)`
  ("crafting_info_show", default true), loaded at Auctionator's ADDON_LOADED (before PLAYER_LOGIN),
  per character when the player chose character settings. Off hides the whole crafting frame (its
  Search button too) and Auctionator's costs for tracked recipes in the objective tracker.
- The reagent slots (160 wide on Forever) are laid out in columns of four
  (`Professions.LayoutReagentSlots`, stride 4): a fifth reagent starts a second column, so the
  reagent area is never more than four slots tall.
