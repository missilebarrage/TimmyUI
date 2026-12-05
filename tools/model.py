"""Decides which reagents vendors sell, and for how much, for the professions TimmyUI covers.

A reagent of any recipe a player can learn in a covered profession (DB2 SkillLineAbility +
SpellReagents, without Season of Discovery, unfinished and never-learnable recipes) counts as
vendor-sold when some vendor sells it for gold without a stock limit:
  * cMaNGOS classic-db: npc_vendor rows without maxcount, on a creature that spawns outside
    holiday events;
  * AllTheThings (Forever's own data): items under an NPC's vendor header with a copper cost,
    not limited, not seasonal;
  * reviewed overrides (tools/overrides) decide what neither source settles.
The price is Forever's DB2 BuyPrice / VendorStackCount. The factions that can buy it come
from each vendor's faction template (Forever DB2) or ATT's faction marker.

Shipped sources: DB2 (wago.tools), AllTheThings (MIT) and cMaNGOS (GPL-3.0). QuestieDB is only
read by crosscheck.py.
"""

import json
import re
from collections import defaultdict
from pathlib import Path

import att
import cmangos
import db2

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent
CMANGOS_DUMP = ROOT / ".cache" / "inputs" / "github" / "cmangos" / "Full_DB" / "ClassicDB_1_12_1_z2815.sql.gz"
PARSED = ROOT / ".cache" / "parsed"

LAST_CLASSIC_ITEM = 25818  # anything higher is Forever-new
ALLIANCE_FACTION, HORDE_FACTION = 469, 67
ACQUIRE_NEVER = 3  # SkillLineAbility.AcquireMethod of recipes nobody can learn
EXCLUDED_ORDERS = {8888, 9999}  # TradeSkillCategory.OrderIndex of NYI/PH and Season of Discovery
PROTOTYPE_SKILL_LINES = {2933, 2934}
PLACEHOLDER = re.compile(r"(^|\W)(PH|NYI|DNT|Test|Unused)(\W|$)", re.IGNORECASE)


def all_professions(lines=None, abilities=None):
    """Every profession (base skill line) with recipes in DB2, test and prototype lines left out."""
    lines = lines if lines is not None else db2.by_id("SkillLine")
    found = set()
    for row in abilities if abilities is not None else db2.load("SkillLineAbility"):
        profession = int(row["SkillLine"])
        if int(row["SkillupSkillLineID"]) == 0 or profession in PROTOTYPE_SKILL_LINES:
            continue
        line = lines.get(profession)
        if line and int(line["ParentSkillLineID"]) == 0 and not PLACEHOLDER.search(line["DisplayName_lang"]):
            found.add(profession)
    return sorted(found)


def load_json_dir(directory):
    entries = []
    for path in sorted(Path(directory).glob("*.json")):
        entries.append(json.loads(path.read_text(encoding="utf-8")))
    return entries


class Reaction:
    """Which player factions an NPC's faction template lets trade with it ("A", "H", "AH", "")."""

    def __init__(self, templates=None):
        rows = templates if templates is not None else db2.load("FactionTemplate")
        self.rows = {int(row["ID"]): row for row in rows}

    def of(self, template_id):
        row = self.rows.get(template_id)
        if row is None:
            return None
        enemy_group = int(row["EnemyGroup"])
        enemies = {int(row[f"Enemies_{index}"]) for index in range(8)}
        friends = {int(row[f"Friend_{index}"]) for index in range(8)}
        result = ""
        for letter, bit, faction in (("A", 2, ALLIANCE_FACTION), ("H", 4, HORDE_FACTION)):
            hostile = (enemy_group & bit or faction in enemies) and faction not in friends
            if not hostile:
                result += letter
        return result


def offer(source, limited=False, gold=True, seasonal=False, price=None):
    """One vendor listing. `source`: "c" cMaNGOS, "a" ATT, "r" reviewed override."""
    return {"source": source, "limited": limited, "gold": gold, "seasonal": seasonal, "price": price}


def usable(listing):
    """Whether a listing makes the item buyable at a fixed gold price, in any amount."""
    return listing["gold"] and not (listing["limited"] or listing["seasonal"])


class Model:
    def __init__(self, professions, overrides_dir=TOOLS / "overrides"):
        self.professions = list(professions)
        self.overrides = load_json_dir(overrides_dir)

    def build(self):
        self.load_sources()
        self.collect_reagents()
        self.collect_vendors()
        self.decide()
        return self

    # Loading ---------------------------------------------------------------------------

    def load_sources(self):
        self.cm = cmangos.load(CMANGOS_DUMP, PARSED)
        self.att = att.load()
        self.reaction = Reaction()
        self.items = db2.by_id("ItemSparse")
        self.skill_lines = db2.by_id("SkillLine")
        self.categories = db2.by_id("TradeSkillCategory")
        self.abilities = db2.load("SkillLineAbility")
        self.spell_reagents = {}
        for row in db2.load("SpellReagents"):
            pairs = []
            for index in range(8):
                item = int(row[f"Reagent_{index}"])
                if item > 0 and int(row[f"ReagentCount_{index}"]) > 0:
                    pairs.append(item)
            self.spell_reagents[int(row["SpellID"])] = pairs
        self.creatures = {row["Entry"]: row for row in self.cm["creature_template"]}
        spawns = defaultdict(set)
        for row in self.cm["creature"]:
            spawns[row["id"]].add(row["guid"])
        for row in self.cm["creature_spawn_entry"]:
            spawns[row["entry"]].add(row["guid"])
        holiday = {row["guid"] for row in self.cm["game_event_creature"]}
        self.spawned = {entry for entry, guids in spawns.items() if guids - holiday}

    # Model -------------------------------------------------------------------------------

    def excluded_category(self, category_id):
        """Season of Discovery, unfinished (NYI/PH) and prototype categories, and none at all."""
        row = self.categories.get(category_id)
        if row is None:
            return True
        if int(row["OrderIndex"]) in EXCLUDED_ORDERS or int(row["SkillLineID"]) in PROTOTYPE_SKILL_LINES:
            return True
        parent = self.categories.get(int(row["ParentTradeSkillCategoryID"]))
        return parent is not None and int(parent["OrderIndex"]) in EXCLUDED_ORDERS

    def collect_reagents(self):
        """Every item a learnable recipe of a covered profession uses: item -> {profession}."""
        self.reagents = defaultdict(set)
        for row in self.abilities:
            profession = int(row["SkillLine"])
            if profession not in self.professions or int(row["AcquireMethod"]) == ACQUIRE_NEVER:
                continue
            if self.excluded_category(int(row["TradeSkillCategoryID"])):
                continue
            for item in self.spell_reagents.get(int(row["Spell"]), []):
                self.reagents[item].add(profession)

    def collect_vendors(self):
        """item -> {npc: listing} from cMaNGOS, ATT and the overrides."""
        self.vendors = defaultdict(dict)
        lists = defaultdict(list)
        for row in self.cm["npc_vendor"]:
            lists[("npc", row["entry"])].append(row)
        for row in self.cm["npc_vendor_template"]:
            lists[("template", row["entry"])].append(row)
        for entry, creature in self.creatures.items():
            if entry not in self.spawned:
                continue
            for row in lists.get(("npc", entry), []) + lists.get(("template", creature["VendorTemplateId"]), []):
                limited = (row["maxcount"] or 0) > 0
                previous = self.vendors[row["item"]].get(entry)
                if previous is None or previous["limited"]:
                    self.vendors[row["item"]][entry] = offer("c", limited=limited)
        for item, npc, listing in self.att["item_vendor"]:
            if npc in self.vendors[item]:
                continue
            cost = listing["cost"]
            self.vendors[item][npc] = offer(
                "a",
                limited=listing["limited"],
                gold=bool(cost and cost.startswith("gold:")),
                seasonal=listing["seasonal"],
                price=int(cost.split(":")[1]) if cost and cost.startswith("gold:") else None,
            )
        self.rules = {}
        for entry in self.overrides:
            for rule in entry.get("vendorItems", []):
                self.rules[int(rule["item"])] = rule

    def reaction_of(self, npc):
        faction = self.att["npc_faction"].get(npc)
        if faction:
            return faction
        creature = self.creatures.get(npc)
        if creature is None:
            return ""
        return self.reaction.of(creature["Faction"]) or ""

    def unit_price(self, item):
        sparse = self.items.get(item)
        if sparse is None:
            return 0
        stack = int(sparse["VendorStackCount"] or 1) or 1
        return int(sparse["BuyPrice"] or 0) / stack

    def decide(self):
        """item -> {"price", "factions", "sources"} for the vendor-sold reagents."""
        self.vendor_items = {}
        self.unpriced = []  # vendor-sold reagents whose DB2 price is 0
        for item in sorted(self.reagents):
            rule = self.rules.get(item)
            if rule and rule.get("vendorSold") is False:
                continue
            factions, sources = set(), set()
            for npc, listing in self.vendors.get(item, {}).items():
                if usable(listing):
                    reaction = self.reaction_of(npc)
                    factions.update(reaction)
                    if reaction:
                        sources.add(listing["source"])
            if rule and rule.get("vendorSold") is True:
                factions.update(rule.get("factions", "AH"))
                sources.add("r")
            if not factions:
                continue
            price = self.unit_price(item)
            if price <= 0:
                self.unpriced.append(item)
                continue
            self.vendor_items[item] = {
                "price": price,
                "factions": "".join(sorted(factions)),
                "sources": "".join(sorted(sources)),
            }

    # Helpers for the report ----------------------------------------------------------------

    def item_name(self, item):
        sparse = self.items.get(item)
        return sparse["Display_lang"] if sparse else ""

    def profession_name(self, profession):
        row = self.skill_lines.get(profession)
        return row["DisplayName_lang"] if row else str(profession)
