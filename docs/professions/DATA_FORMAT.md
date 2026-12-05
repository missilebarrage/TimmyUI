# Data format (TimmyUI/Professions/Data/Vendors.lua)

`tools/build.py` writes one Lua file into the addon. It's loaded with the addon (TOC order, before
the models) and fills two tables in the addon's namespace:

```lua
local _, ns = ...

--- Reagents vendors sell without a stock limit, for gold: copper for one item.
ns.VENDOR_PRICES = {
	[2320] = 10, -- Coarse Thread
	[4470] = 38, -- Simple Wood
}

--- Reagents only one faction's vendors sell: "A" (Alliance) or "H" (Horde).
ns.VENDOR_FACTIONS = {}
```

The generated file has no comments next to the entries; they're shown here only for reading.

| Table | Meaning |
|---|---|
| `VENDOR_PRICES[item]` | DB2 `BuyPrice / VendorStackCount` of a reagent that a friendly vendor sells for gold, without a stock limit and outside holiday events (up to two decimals) |
| `VENDOR_FACTIONS[item]` | present only when the vendors of one faction alone sell it; such a price doesn't count for the other faction |

Which reagents are covered: every reagent of every recipe a player can learn in the professions
the build covers (`--professions`; by default every profession with recipes), from the DB2 tables
SkillLineAbility and SpellReagents, without Season of Discovery, unfinished and never-learnable
recipes.

How a reagent is decided (`tools/model.py`):

1. A cMaNGOS `npc_vendor` row without `maxcount`, on a creature with a spawn outside holiday
   events, whose faction template lets Alliance and/or Horde players trade with it.
2. An AllTheThings (Forever) listing under an NPC's vendor header with a copper cost, neither
   limited nor seasonal.
3. A reviewed decision in `tools/overrides/*.json` (each with its reason and evidence), which wins
   over both.

The build fails (gates in `tools/crosscheck.py`) when a Forever-new reagent has a DB2 price but no
decision. QuestieDB's Forever item data is the independent cross-check; differences are listed in
[DATA_REPORT.md](DATA_REPORT.md).

At runtime, a price Auctionator saw at a merchant (`GetVendorPriceByItemID`) takes precedence over
the shipped one.
