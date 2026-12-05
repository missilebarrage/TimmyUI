"""Vendor facts from AllTheThings' Camelot database (MIT), via att_dump.lua.

The dump is a tree of nodes (zones > headers > NPCs > items, quests > rewards, ...). A node's
meaning depends on where it sits: an item under an NPC's vendor header is sold by that NPC
(with its cost and whether stock is limited); under a quest it's a reward, and so on.
"""

import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LUA = ROOT / ".tools" / "bin" / "lua"
DUMP = Path(__file__).resolve().parent / "att_dump.lua"
CATEGORY_DIR = ROOT / ".cache" / "inputs" / "github" / "att" / "db" / "Camelot" / "Categories"

NPC, ITEM, QUEST = "CreateNPC", "CreateItem", "CreateQuest"
ENCOUNTER, INSTANCE, MAP = "CreateEncounter", "CreateInstance", "CreateMap"
CONTEXT_KINDS = {NPC, QUEST, ENCOUNTER, INSTANCE, MAP, "Category"}

# ATT's "r" field: 1 = Horde only, 2 = Alliance only.
FACTION = {1: "H", 2: "A"}


def dump(directory=CATEGORY_DIR, lua=LUA):
    """Runs att_dump.lua over every category file; returns the nodes in file order."""
    files = sorted(str(path) for path in Path(directory).glob("*.lua"))
    output = subprocess.run([str(lua), str(DUMP), *files], check=True, capture_output=True, text=True).stdout
    return [json.loads(line) for line in output.splitlines() if line]


class Tree:
    def __init__(self, nodes):
        self.nodes = {node["i"]: node for node in nodes}
        for node in nodes:
            if not isinstance(node.get("f"), dict):
                node["f"] = {}

    def parent(self, node):
        return self.nodes.get(node["p"])

    def ancestors(self, node):
        current = self.parent(node)
        while current is not None:
            yield current
            current = self.parent(current)

    def context(self, node):
        """The nearest ancestor that gives a node its meaning (NPC, quest, encounter, map...)."""
        for ancestor in self.ancestors(node):
            if ancestor["k"] in CONTEXT_KINDS:
                return ancestor
        return None

    def npc_role(self, node, npc):
        """"vendor", "trainer", "seasonal" or "drop": how items under an NPC are obtained."""
        header = None
        for ancestor in [npc, *self.ancestors(npc)]:
            if ancestor["k"] == "CreateCustomHeader" and ancestor["id"]:
                header = ancestor["id"][0]
                break
        if header in SEASONAL_HEADERS:
            return "seasonal"
        if isinstance(node["f"].get("cost"), (int, float, list)) or header in VENDOR_HEADERS:
            return "vendor"
        if header in TRAINER_HEADERS:
            return "trainer"
        return "drop"

    def removed(self, node):
        """Marked unobtainable ("u") or removed in a patch ("rwp") here or on an ancestor."""
        if "u" in node["f"] or "rwp" in node["f"]:
            return True
        return any("u" in ancestor["f"] or "rwp" in ancestor["f"] for ancestor in self.ancestors(node))

    def faction(self, node):
        """"A"/"H" when the node or an ancestor is limited to one faction, else None."""
        for current in [node, *self.ancestors(node)]:
            value = current["f"].get("r")
            if value in FACTION:
                return FACTION[value]
        return None


# CustomHeader IDs that say how an NPC's items are obtained (see ATT's LocalizationDB).
VENDOR_HEADERS = {-58, -22}  # "Vendors", "Common Vendor Items"
TRAINER_HEADERS = {-44}  # professions
SEASONAL_HEADERS = {-574}  # Feast of Winter Veil and other holidays


def cost_kind(cost):
    """"gold:<copper>" for a copper price, "other" for currency or item costs, None if absent."""
    if isinstance(cost, (int, float)) and cost > 0:
        return f"gold:{int(cost)}"
    if isinstance(cost, list) and cost:
        return "other"
    return None


def extract(nodes):
    """Which NPCs sell which items, the NPCs' factions and the items ATT marks unobtainable.

    Returns {"npc_faction": {npc: "A"|"H"}, "item_vendor": [(item, npc, offer)], "removed": {item}}
    with offer = {"limited": bool, "cost": cost_kind(...), "seasonal": bool}.
    """
    tree = Tree(nodes)
    facts = {"npc_faction": {}, "item_vendor": [], "removed": set()}
    for node in tree.nodes.values():
        kind, ids = node["k"], node["id"]
        if not ids:
            continue
        if kind == NPC:
            faction = tree.faction(node)
            if faction:
                facts["npc_faction"][ids[0]] = faction
        elif kind == ITEM:
            if tree.removed(node):
                facts["removed"].add(ids[0])
                continue
            context = tree.context(node)
            if context is None or context["k"] != NPC:
                continue
            role = tree.npc_role(node, context)
            if role in ("vendor", "seasonal"):
                offer = {
                    "limited": bool(node["f"].get("isLimited")),
                    "cost": cost_kind(node["f"].get("cost")),
                    "seasonal": role == "seasonal",
                }
                facts["item_vendor"].append((ids[0], context["id"][0], offer))
    return facts


def load():
    return extract(dump())
