"""Checks the vendor model for consistency and against an independent source.

Gates fail the build; warnings only appear in the report. QuestieDB (Forever item data with
vendor lists) is read here and nowhere else: none of its values reach the shipped data.
"""

import json
import subprocess
from pathlib import Path

import model as model_module

ROOT = Path(__file__).resolve().parent.parent
TOOLS = ROOT / "tools"
LUA = ROOT / ".tools" / "bin" / "lua"
QUESTIE_ITEMS = ROOT / ".cache" / "inputs" / "github" / "questie" / "data" / "Forever" / "foreverItemDB.lua"
QUESTIE_VENDORS = 14  # itemDB column: NPCs that sell the item

ATT_PRICE_TOLERANCE = 0.25


def gate(name, value, threshold, passed, detail=""):
    return {"name": name, "value": value, "threshold": threshold, "passed": bool(passed), "detail": detail}


def questie_vendors(path=QUESTIE_ITEMS, lua=LUA):
    """{item: {npc}} from QuestieDB's Forever item data."""
    if not path.exists():
        return {}
    output = subprocess.run(
        [str(lua), str(TOOLS / "questie_dump.lua"), str(path), str(QUESTIE_VENDORS)],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    vendors = {}
    for line in output.splitlines():
        record = json.loads(line)
        npcs = record["v"].get(str(QUESTIE_VENDORS))
        if isinstance(npcs, list):
            vendors[record["id"]] = {npc for npc in npcs if isinstance(npc, int)}
    return vendors


def check_invariants(model):
    problems = []
    for item, record in model.vendor_items.items():
        if item not in model.items:
            problems.append(f"item {item}: missing from ItemSparse")
        if not record["price"] > 0:
            problems.append(f"item {item}: price {record['price']}")
        if not record["factions"] or set(record["factions"]) - {"A", "H"}:
            problems.append(f"item {item}: factions {record['factions']!r}")
    return problems


def undecided_forever_reagents(model):
    """Forever-new reagents DB2 gives a vendor price, with no vendor evidence and no review."""
    undecided = []
    for item in sorted(model.reagents):
        if item <= model_module.LAST_CLASSIC_ITEM or item in model.rules or item in model.vendor_items:
            continue
        if model.unit_price(item) > 0:
            undecided.append(item)
    return undecided


def att_price_differences(model):
    """ATT copper prices that disagree with DB2's unit price by more than the tolerance."""
    differences = []
    for item in sorted(model.vendor_items):
        unit = model.unit_price(item)
        for npc, listing in sorted(model.vendors.get(item, {}).items()):
            if listing["source"] == "a" and listing["price"] and unit:
                if abs(listing["price"] - unit) / unit > ATT_PRICE_TOLERANCE:
                    differences.append((item, npc, listing["price"], unit))
    return differences


def compare_questie(model, vendors=None):
    """Reagents Questie says vendors sell that we don't price, and the reverse."""
    vendors = questie_vendors() if vendors is None else vendors
    only_questie, only_ours, agree = [], [], 0
    for item in sorted(model.reagents):
        theirs = {npc for npc in vendors.get(item, set()) if model.reaction_of(npc)}
        ours = item in model.vendor_items
        if theirs and not ours:
            if not (model.rules.get(item) or {}).get("vendorSold") is False:
                only_questie.append(item)
        elif ours and not theirs:
            only_ours.append(item)
        elif ours:
            agree += 1
    return {"agree": agree, "only_questie": only_questie, "only_ours": only_ours}


def run(model):
    checks = {"gates": []}
    problems = check_invariants(model)
    checks["gates"].append(gate("invariants", len(problems), 0, not problems, problems[:20]))
    undecided = undecided_forever_reagents(model)
    checks["gates"].append(
        gate("Forever-new reagents with a DB2 price but no vendor decision", len(undecided), 0, not undecided, undecided)
    )
    checks["att_prices"] = att_price_differences(model)
    checks["questie"] = compare_questie(model)
    return checks
