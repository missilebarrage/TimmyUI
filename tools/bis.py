"""Writes TimmyUI/Bis/Data.lua: the BiS Tracker's lists for every class and spec, and where items come
from.

The lists are the gear sets of Wowhead's WoW: Forever "Best in Slot" guides, and each guide's ranking of a
slot's items for its alternatives (tools/bis/guides.txt: item IDs and ranks, no text of the guides;
tools/bis/read_guides.js reads them off the pages in a browser).

Where an item comes from covers every item you can wear that has a known place, not only the guides' ones:
anyone can put any item ID on their list. It comes from AllTheThings' WoW: Forever database (pinned in
inputs.json, MIT), with the names of places, factions and encounters from the client's own tables and the
NPCs' names from the cMaNGOS classic database, or for Forever's own NPCs tools/bis/npcs.json. CORRECTIONS
below adds what AllTheThings lacks, WRONG takes out what it has wrong; tools/bis/tier.json holds the raid
sets' pieces under the token that buys them.

Usage: python3 -I tools/bis.py [--names] [--write]
  (prints what the lists hold and any problems, and whether Data.lua is up to date; --write rewrites it;
  --names first asks Wowhead's tooltips for the NPC names npcs.json lacks)
"""

import collections
import json
import re
import sys
import time
import urllib.request
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))  # -I leaves the script's own folder off the path

import att  # noqa: E402
import cmangos  # noqa: E402
import db2  # noqa: E402

ROOT = TOOLS.parent
FLAVOR = "bis"
INPUTS = ROOT / ".cache" / "inputs" / "github"
CATEGORIES = INPUTS / "attbis" / "db" / "Camelot" / "Categories"
CMANGOS = INPUTS / "cmangos" / "Full_DB" / "ClassicDB_1_12_1_z2815.sql.gz"
GUIDES = TOOLS / "bis" / "guides.txt"
NPCS = TOOLS / "bis" / "npcs.json"
TIER = TOOLS / "bis" / "tier.json"
OUTPUT = ROOT / "TimmyUI" / "Bis" / "Data.lua"

# The guides, in the order their specs show: class, the guide, the spec's name.
SPECS = [
    ("WARRIOR", "warrior/arms", "Arms"),
    ("WARRIOR", "warrior/fury", "Fury"),
    ("WARRIOR", "warrior/protection", "Protection"),
    ("PALADIN", "paladin/holy", "Holy"),
    ("PALADIN", "paladin/protection", "Protection"),
    ("PALADIN", "paladin/retribution", "Retribution"),
    ("HUNTER", "hunter/beast-mastery", "Beast Mastery"),
    ("HUNTER", "hunter/marksmanship", "Marksmanship"),
    ("HUNTER", "hunter/survival", "Survival"),
    ("ROGUE", "rogue/assassination", "Assassination"),
    ("ROGUE", "rogue/combat", "Combat"),
    ("ROGUE", "rogue/subtlety", "Subtlety"),
    ("PRIEST", "priest/discipline", "Discipline"),
    ("PRIEST", "priest/holy", "Holy"),
    ("PRIEST", "priest/shadow", "Shadow"),
    ("SHAMAN", "shaman/elemental", "Elemental"),
    ("SHAMAN", "shaman/enhancement", "Enhancement"),
    ("SHAMAN", "shaman/restoration", "Restoration"),
    ("MAGE", "mage/arcane", "Arcane"),
    ("MAGE", "mage/fire", "Fire"),
    ("MAGE", "mage/frost", "Frost"),
    ("WARLOCK", "warlock/affliction", "Affliction"),
    ("WARLOCK", "warlock/demonology", "Demonology"),
    ("WARLOCK", "warlock/destruction", "Destruction"),
    ("DRUID", "druid/balance", "Balance"),
    ("DRUID", "druid/feral-dps", "Feral DPS"),
    ("DRUID", "druid/feral-tank", "Feral Tank"),
    ("DRUID", "druid/restoration", "Restoration"),
]

RAID, PRE, BUDGET = ("raid", "Raid BiS"), ("pre", "Pre-raid BiS"), ("budget", "Pre-raid, budget")
# A guide's set: its tab -> the key it is saved by and the name it shows; "~": a guide's only set. Raid sets
# show first whatever the guide's order.
SETS = {
    "warrior/arms": {"Raid BiS": RAID, "Pre-Raid": PRE},
    "warrior/fury": {"Phase 1 Raid BiS": RAID, "Pre Raid BiS": PRE},
    "warrior/protection": {
        "Balanced": ("raid", "Raid BiS, balanced"),
        "Offensive": ("raid-offensive", "Raid BiS, offensive"),
        "Defensive": ("raid-defensive", "Raid BiS, defensive"),
        "Balanced Pre-BIS": PRE,
        "Budget Pre-BIS": BUDGET,
    },
    "paladin/holy": {"~": RAID},
    "paladin/protection": {
        "Defensive/Balanced": ("raid", "Raid BiS, defensive"),
        "Shieldsworn Offensive": ("raid-offensive", "Raid BiS, Shieldsworn"),
        "Shockprot Offensive": ("raid-shockprot", "Raid BiS, Shockprot"),
        "Pre-Raid BIS": PRE,
        "Budget Pre-Raid": BUDGET,
    },
    "paladin/retribution": {
        "Best in Slot (UW)": ("raid", "Raid BiS, UW"),
        "Best in Slot (Shockadin)": ("raid-shockadin", "Raid BiS, Shockadin"),
        "Pre-Raid: 6pc - UW": ("pre", "Pre-raid BiS, UW 6-piece"),
        "Pre-Raid: 4pc - UW": ("pre-4", "Pre-raid BiS, UW 4-piece"),
        "Pre-Raid: Shockadin": ("pre-shockadin", "Pre-raid BiS, Shockadin"),
    },
    "hunter/beast-mastery": {"Phase 1 BiS": RAID, "pre-BiS": PRE},
    "hunter/marksmanship": {
        "Phase 1 BiS": RAID,
        "True (theoretical) pre-BiS": PRE,
        "Max Mana pre-BiS": ("pre-mana", "Pre-raid BiS, max mana"),
    },
    "hunter/survival": {
        "Full Melee": ("raid", "Raid BiS, full melee"),
        "Melee Weaving": ("raid-weaving", "Raid BiS, melee weaving"),
        "Full Melee Pre-BiS": ("pre", "Pre-raid BiS, full melee"),
        "Melee Weaving Pre-BiS": ("pre-weaving", "Pre-raid BiS, melee weaving"),
    },
    "rogue/assassination": {"Raid Best in Slot": RAID, "Pre-Raid Best in Slot": PRE},
    "rogue/combat": {"Raid Best in Slot": RAID, "Pre-Raid Best in Slot": PRE},
    "rogue/subtlety": {"Raid Best in Slot": RAID, "Pre-Raid Best in Slot": PRE},
    "priest/discipline": {"Best in Slot": RAID, "Spendy Pre-raid BiS": PRE, "Budget Pre-raid BiS": BUDGET},
    "priest/holy": {"Raid BiS": RAID, "Pre-Raid BiS": PRE},
    "priest/shadow": {"Raid Best-in-Slot": RAID, "Pre-Raid Best-in-Slot": PRE, "Pre-Raid Budget Set": BUDGET},
    "shaman/elemental": {"Tier 1 BiS": RAID, "True Pre-Raid BiS": PRE, "More Approachable": BUDGET},
    # Two raid lists that differ in a slot (not an item's two faction versions): the old one's key for the first.
    "shaman/enhancement": {
        "Raid BiS Alliance": ("raid", "Raid BiS, Alliance"),
        "Raid BiS Horde": ("raid-horde", "Raid BiS, Horde"),
        "Pre-Raid BiS": PRE,
    },
    "shaman/restoration": {"Phase 1 BiS": RAID, "Pre-Raid": PRE},
    "mage/arcane": {"Raid BiS": RAID, "Pre-Raid BiS": PRE, "Budget Pre-Raid": BUDGET},
    "mage/fire": {"Raid Best in Slot": RAID, "Pre-Raid Best in Slot": PRE, "Budget Pre-Raid": BUDGET},
    "mage/frost": {"Raid Best in Slot": RAID, "Pre-Raid Best in Slot": PRE, "Best for Budgeted Time": BUDGET},
    "warlock/affliction": {
        "Raid BiS": RAID,
        "Demonheart Set": ("raid-set", "Raid BiS, Demonheart set"),
        "Pre-raid Technical": ("pre", "Pre-raid BiS, technical"),
        "Pre-raid Realistic": ("pre-realistic", "Pre-raid BiS, realistic"),
    },
    "warlock/demonology": {
        "Shadow Raid BiS": ("raid-shadow", "Raid BiS, shadow"),
        "Fire Raid BiS": ("raid-fire", "Raid BiS, fire"),
        "Fire Pre-raid Technical": ("pre", "Pre-raid BiS, fire technical"),
        "Fire Pre-raid Realistic": ("pre-fire-realistic", "Pre-raid BiS, fire realistic"),
        "Shadow Pre-raid Technical": ("pre-shadow", "Pre-raid BiS, shadow technical"),
        "Shadow Pre-raid Realistic": ("pre-shadow-realistic", "Pre-raid BiS, shadow realistic"),
    },
    "warlock/destruction": {
        "Raid BiS": RAID,
        "Pre-raid Technical": ("pre", "Pre-raid BiS, technical"),
        "Pre-raid Realistic": ("pre-realistic", "Pre-raid BiS, realistic"),
    },
    "druid/balance": {"Active BiS": RAID, "Pre-Raid BiS": PRE},
    "druid/feral-dps": {
        "True BiS": RAID,
        "Alternative BiS": ("raid-alternative", "Raid BiS, alternative"),
        "Recommended Pre-BiS": PRE,
    },
    "druid/feral-tank": {
        "Defensive BIS 5pc": ("raid", "Raid BiS, defensive"),
        "Hybrid Offensive BIS 5pc": ("raid-offensive", "Raid BiS, offensive"),
        "Pre-Raid BIS": PRE,
    },
    "druid/restoration": {
        "Phase 1 BiS": RAID,
        "Pre-Raid Best Options": PRE,
        "Pre-Raid Low Effort": BUDGET,
    },
}

# Inventory slots a list has: all but the shirt (4), the tabard (19) and a hunter's quiver and ammo.
SLOTS = {1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18}
RINGS, TRINKETS = 11, 13  # a ranking of rings or trinkets is for both slots; it is kept under the first

# A ranking's heading -> the slot it is for (the first match counts).
HEADINGS = [
    (r"^Head", 1),
    (r"^Neck", 2),
    (r"^Shoulder", 3),
    (r"^Back", 15),
    (r"^Chest", 5),
    (r"^Wrist", 9),
    (r"^Hand", 10),
    (r"^Waist", 6),
    (r"^Leg", 7),
    (r"^Feet", 8),
    (r"^Ring", RINGS),
    (r"^Trinket", TRINKETS),
    (r"^(Wands|Idols|Librams|Relics|Ranged|Best$)", 18),
    (r"^(Off-?\s?hands?|Shields)", 17),
    (r"(Weapon|Main-Hand)", 16),
]

# How a guide's rank shows. Every rank the guides use is here.
TAGS = {
    "BiS": "BiS",
    "BIS": "BiS",
    "Great": "Great",
    "Good": "Good",
    "Option": "Option",
    "Optional": "Option",
    "Okay": "Okay",
    "Decent": "Decent",
    "Situational": "Situational",
    "Replace": "Option",
    "Near BiS": "Near BiS",
    "Great / (Agaisnt Humanoids)": "Great vs Humanoids",
    "Good / (Agaisnt Humanoids)": "Good vs Humanoids",
    "BiS against Undead": "BiS vs Undead",
    "BiS against Naga & Satyrs": "BiS vs Naga, Satyrs",
    "BiS against Dragonkin": "BiS vs Dragonkin",
    "BiS in Marsh and Swamp biomes": "BiS in swamps",
    "BiS in Grassland and Forest biomes": "BiS in forests",
    "BiS against Furbolgs": "BiS vs Furbolgs",
    "BIS vs Undead": "BiS vs Undead",
    "BIS VS Undead": "BiS vs Undead",
    "Situational / (vs Undead)": "Good vs Undead",
    "Situational / (vs Beasts)": "Good vs Beasts",
    "Situational / (vs Elves)": "Good vs Elves",
    "Good Alternative": "Good",
    "Good (Alliance Only)": "Good",
    "Pre-BiS": "Pre-raid BiS",
    "BoE/Craftable": "BoE or crafted",
    "BiS / Pre-BiS": "BiS",
    "Alternative BiS": "BiS",
    "BIS / Again": "BiS",
    "BiS - Type": "BiS",
    "BIS / Defensive": "BiS, defensive",
    "BIS / Offensive": "BiS, offensive",
    "BiS / Defensive": "BiS, defensive",
    "BiS / Hit, Defensive": "BiS, defensive",
    "BiS / Hit, Offensive": "BiS, offensive",
    "BiS Offensive": "BiS, offensive",
    "BIS Defensive": "BiS, defensive",
    "Defensive BiS": "BiS, defensive",
    "Offensive BIS": "BiS, offensive",
    "Offensive BiS": "BiS, offensive",
    "Defensive Great": "Great, defensive",
    "Offensive Great": "Great, offensive",
    "Defensive Good": "Good, defensive",
    "Offensive Good": "Good, offensive",
    "Great / Offensive": "Great, offensive",
    "Great / Defensive": "Great, defensive",
    "Great / Defensive, Passive": "Great, defensive",
    "Great / Defensive, On-Use": "Great, defensive",
    "Great / Defensive, Proc": "Great, defensive",
    "Great / Offensive, Proc": "Great, offensive",
    "Great / Offensive, Passive": "Great, offensive",
    "BIS / AoE": "BiS, AoE",
    "Great / AoE Tanking": "Great, AoE",
    "BiS (when AoE involved)": "BiS, AoE",
    "Great (When AoE involved)": "Great, AoE",
    "Great (when AoE involved)": "Great, AoE",
    "Option for AoE": "Option, AoE",
    "Situational AoE": "Situational, AoE",
    "BiS (Pure single target)": "BiS, single target",
    "Great (Pure single target)": "Great, single target",
    "Option (Pure single target)": "Option, single target",
    "BiS / Hit": "BiS, hit",
    "BiS - Hit": "BiS, hit",
    "Great / Hit": "Great, hit",
    "Great - Hit": "Great, hit",
    "Great Hit option": "Great, hit",
    "Good / Hit": "Good, hit",
    "Good - Hit": "Good, hit",
    "BiS - HP": "BiS, healing",
    "Great- HP": "Great, healing",
    "Good - HP": "Good, healing",
    "Optional - HP": "Option, healing",
    "BiS- MP5": "BiS, mana",
    "Great - MP5": "Great, mana",
    "Optional - MP5": "Option, mana",
    "BiS - Set": "BiS, set bonus",
    "Great - Set": "Great, set bonus",
    "Good - Set": "Good, set bonus",
    "Great with 2-set": "Great, set bonus",
    "BiS - Shockadin": "BiS, Shockadin",
    "Great - Shockadin": "Great, Shockadin",
    "Optional - Engi": "Option, engineers",
    "BiS Situational": "BiS, situational",
    "BiS / Raid BiS": "Raid BiS",
    "BiS / Raid BiS (set)": "Raid BiS, set bonus",
    "BiS / Raid BiS / Pre-raid Technical": "Raid BiS",
    "BiS / Raid BiS / Pre-raid BiS": "BiS",
    "Great / Pre-raid BiS": "Pre-raid BiS",
    "Good / Pre-raid BiS": "Pre-raid BiS",
    "Optional / Pre-raid BiS": "Pre-raid BiS",
    "Great / Pre-raid Technical": "Pre-raid, technical",
    "Good / Pre-raid Technical": "Pre-raid, technical",
    "Optional / Pre-raid Technical": "Pre-raid, technical",
    "Great / Pre-raid Realistic": "Pre-raid, realistic",
    "Good / Pre-raid Realistic": "Pre-raid, realistic",
    "Optional / Pre-raid Realistic": "Pre-raid, realistic",
    "Pre-raid / Pre-raid Realistic": "Pre-raid, realistic",
    "Good / Demonheart Set": "Good, set bonus",
    "Optional / Demonheart Set": "Option, set bonus",
    "Great / Behind in the full Raid BiS gear": "Great",
    "BiS /": "BiS",
    "Great /": "Great",
    "Good /": "Good",
    "Optional /": "Option",
    "BiS / Technical": "BiS, technical",
    "BiS / Realistic": "BiS, realistic",
    "BiS / Technical and Realistic": "BiS",
    "BiS / Fire Realistic": "BiS, fire",
    "BiS / Fire Technical and Realistic": "BiS, fire",
    "BiS / Shadow Realistic": "BiS, shadow",
    "BiS / Shadow Technical and Realistic": "BiS, shadow",
    # The guides of 2026-12-18. A rank that adds when an item is best keeps that.
    "Amazing": "Amazing",
    "Fine": "Fine",
    "Legendary": "Legendary",
    "Bare Minimum": "Bare minimum",
    "Pre-Raid BiS": "Pre-raid BiS",
    "Pre-Raid BIS": "Pre-raid BiS",
    "Pre-BIS": "Pre-raid BiS",
    "Amazing (Pre-BiS)": "Pre-raid BiS",
    "Pre-BiS (Hit Option)": "Pre-raid BiS, hit",
    "Budget Pre-BiS": "Pre-raid, budget",
    "Good (Budget Pre-BiS)": "Pre-raid, budget",
    "BIS Alternative": "BiS",
    "Great / Alternative BiS*": "BiS",
    "General BiS & / BiS against Elves": "BiS",
    "BiS / BiS vs Demons": "BiS",
    "Alternative Hit BiS": "BiS, hit",
    "Hit option": "Option, hit",
    "BiS Non-Set": "BiS, no set",
    "BiS (2-set)": "BiS, set bonus",
    "Great / Demonheart Set": "Great, set bonus",
    "Great Defensive": "Great, defensive",
    "Great AoE": "Great, AoE",
    "Situational AoE (Undead)": "AoE vs Undead",
    "Great / BiS Spell Pierce*": "BiS, spell penetration",
    "Good / BiS Spell Pierce*": "BiS, spell penetration",
    "BiS / Raid BiS / BiS Spell Pierce*": "Raid BiS",
    "BiS against / Humanoids": "BiS vs Humanoids",
    "Great or / BiS Against Humanoids": "BiS vs Humanoids",
    "Great / BiS vs Humanoids": "BiS vs Humanoids",
    "Good / BiS vs Humanoids": "BiS vs Humanoids",
    "Optional / BiS vs Humanoids": "BiS vs Humanoids",
    "Amazing (BiS Humanoid)": "BiS vs Humanoids",
    "Great (BiS 2-set Humanoid)": "2-set BiS vs Humanoids",
    "Good (Great humanoid)": "Great vs Humanoids",
    "BiS against Elementals": "BiS vs Elementals",
    "Great / BiS against Elementals": "BiS vs Elementals",
    "Great / BiS vs Elementals": "BiS vs Elementals",
    "Optional / BiS vs Elementals": "BiS vs Elementals",
    "Situational / BiS vs Elementals": "BiS vs Elementals",
    "Great (BiS Elemental)": "BiS vs Elementals",
    "Fine (Great Elementals)": "Great vs Elementals",
    "Fine (Great Elemental)": "Great vs Elementals",
    "BiS against Beasts": "BiS vs Beasts",
    "Situational (BiS Beast)": "BiS vs Beasts",
    "Fine (Great Beasts)": "Great vs Beasts",
    "Great / BiS against Undead": "BiS vs Undead",
    "Great / BiS vs Undead": "BiS vs Undead",
    "Optional / BiS vs Undead": "BiS vs Undead",
    "Situational (BiS Undead)": "BiS vs Undead",
    "Amazing (BiS Undead)": "BiS vs Undead",
    "Decent (Great Demon, Amazing Undead)": "Amazing vs Undead",
    "Against Undead": "Good vs Undead",
    "Amazing (BiS Undead & Plant)": "BiS vs Undead, Plants",
    "Great / BiS vs Demons": "BiS vs Demons",
    "Optional / BiS vs Demons": "BiS vs Demons",
    "Situational / BiS vs Demons": "BiS vs Demons",
    "Great (Amazing Demon)": "Amazing vs Demons",
    "Optional / BiS vs Dragonkin": "BiS vs Dragonkin",
    "Situational / BiS vs Dragonkin": "BiS vs Dragonkin",
    "Great (Amazing Dragonkin)": "Amazing vs Dragonkin",
    "Great / BiS vs Elves": "BiS vs Elves",
    "Good / BiS vs Elves": "BiS vs Elves",
    "BiS/Situational / (vs Elves)": "BiS vs Elves",
    "Great against Naga & Satyrs": "Great vs Naga, Satyrs",
    "Good against Furbolgs": "Good vs Furbolgs",
    "Amazing (BiS Orcs & Ogres)": "BiS vs Orcs, Ogres",
    "Amazing (BiS Aquatic)": "BiS vs Aquatic",
    "Great (BiS Water)": "BiS in water",
    "Great (Amazing Haunted)": "Amazing, haunted areas",
    "Great / BiS in Marsh and Swamp areas": "BiS in swamps",
    "BiS / Shadow Raid BiS": "Raid BiS, shadow",
    "BiS / Shadow Raid BiS / BiS vs Undead": "Raid BiS, shadow",
    "BiS / Fire Raid BiS": "Raid BiS, fire",
    "BiS / Fire Raid BiS (set)": "Raid BiS, fire",
    "BiS / Fire Raid BiS / Pre-raid Technical": "Raid BiS, fire",
    "Pre-raid / Pre-raid Technical": "Pre-raid, technical",
    "Pre-raid / Fire Pre-raid Technical": "Pre-raid, fire",
    "Pre-raid / Fire Pre-raid Realistic": "Pre-raid, fire",
    "Optional / Fire Pre-raid Technical": "Pre-raid, fire",
    "Optional / Fire Pre-raid Realistic": "Pre-raid, fire",
    "Great / Fire Pre-raid Technical": "Pre-raid, fire",
    "Great / Fire Pre-raid BiS": "Pre-raid, fire",
    "Great / Fire Pre-raid BiS / BiS vs Demons": "Pre-raid, fire",
    "Pre-raid / Shadow Pre-raid BiS": "Pre-raid, shadow",
    "Pre-raid / Shadow Pre-raid Realistic": "Pre-raid, shadow",
    "Optional / Shadow Pre-raid Technical": "Pre-raid, shadow",
    "Optional / Shadow Pre-raid Realistic": "Pre-raid, shadow",
    "Great / Shadow Pre-raid BiS": "Pre-raid, shadow",
    "Great / Shadow Pre-raid Technical / Pre-raid Realistic": "Pre-raid, shadow",
    # The guides of 2026-12-26.
    "Alternative": "Option",
    "Far option": "Option",
    "Great+": "Great",
    "Great++": "Great",
    "Almost BiS": "Near BiS",
    "Pre-BiS/Almost BiS": "Pre-raid BiS",
    "Alternative / Pre-Raid BiS": "Pre-raid BiS",
    "Good / Shadow Pre-raid BiS": "Pre-raid, shadow",
    "Near BiS - Type": "Near BiS",
    "Near BiS - Hyjal": "Near BiS, Hyjal",
    "BiS OH": "BiS, off hand",
    "BiS Shield": "BiS, shield",
    "BiS / Dwarf": "BiS for Dwarves",
    "BiS for non-Tailors": "BiS for non-tailors",
    "BiS (when Feign Death swap)": "BiS, Feign Death swap",
    "BiS (single-target only)": "BiS, single target",
    "Great (Solo play)": "Great, solo",
    "Okay / Hit": "Okay, hit",
    "BIS / Swap": "BiS, swap",
    "BiS Set": "BiS, set bonus",
    "BIS Non-Set": "BiS, no set",
    "BiS Balanced": "BiS, balanced",
    "BIS / Balanced": "BiS, balanced",
    "Great / Balanced, On-Use": "Great, balanced",
    "BiS Defensive": "BiS, defensive",
    "BIS / Defensive, Passive": "BiS, defensive",
    "BiS Defensive Set": "BiS, defensive set",
    "Good / Defensive": "Good, defensive",
    "Good / Defensive, On-Use": "Good, defensive",
    "Good / Defensive, Proc": "Good, defensive",
    "BiS Offensive Set": "BiS, offensive set",
    "Offensive BiS Non-Set": "BiS, offensive",
    "Great / Offensive, Utility": "Great, offensive",
    "Good / Offensive, Passive": "Good, offensive",
    "BiS vs Humanoids": "BiS vs Humanoids",
    "Good or / BiS Against Humanoids": "BiS vs Humanoids",
    "Optional (Humanoid)": "Option vs Humanoids",
    "BiS vs Elementals": "BiS vs Elementals",
    "Good / BiS vs Elementals": "BiS vs Elementals",
    "Optional (Elemental)": "Option vs Elementals",
    "BiS vs Beasts": "BiS vs Beasts",
    "Great / BiS vs Beasts": "BiS vs Beasts",
    "Good / BiS vs Beasts": "BiS vs Beasts",
    "Optional / BiS vs Beasts": "BiS vs Beasts",
    "Optional (Beast)": "Option vs Beasts",
    "Optional (Dinosaur)": "Option vs Dinosaurs",
    "BiS vs Undead": "BiS vs Undead",
    "BIS / Offensive, Undead": "BiS vs Undead",
    "Optional (Undead)": "Option vs Undead",
    "Optional (Undead/AoE)": "Option, AoE vs Undead",
    "Optional (Troll/AoE(": "Option, AoE vs Trolls",
    "Optional (Plant/AoE)": "Option, AoE vs Plants",
    "Great and BiS vs Demons": "BiS vs Demons",
    "Good / BiS vs Demons": "BiS vs Demons",
    "Situational-BIS / Offensive, Demons": "BiS vs Demons",
    "BiS vs Dragonkin": "BiS vs Dragonkin",
    "BiS vs Elves": "BiS vs Elves",
    "BiS vs Naga & Satyrs": "BiS vs Naga, Satyrs",
    "Great (Naga/Satyr)": "Great vs Naga, Satyrs",
    "good against Furbolgs": "Good vs Furbolgs",
    "BiS (Orc)": "BiS vs Orcs",
    "Optional (Orc/Ogre)": "Option vs Orcs, Ogres",
    "BiS (Aquatic)": "BiS vs Aquatic",
    "Good (Dwarves)": "Good vs Dwarves",
    "Optional (Mechanical)": "Option vs Mechanicals",
    "Situational / BiS in Forest and Grassland areas": "BiS in forests",
    "Optional (Forest/Grass)": "Option in forests",
}
UNRANKED = {"", "xxx"}  # an author's blank or placeholder: the item shows without a rank

# Item cells holding two IDs that aren't one item's two faction versions: the IDs to list, in order.
CELLS = {
    "{278395} and {275982}": [278395, 275982],
    "{272438} and {278304}": [272438, 278304],
    "{272438} and {13968}": [272438, 13968],
    "{12543} (Alliance) or {12545} (Horde), and {22339}": [12543, 22339],
    "{19587} / {19595}": [19587, 19595],
    "{22268} / {278476}": [22268, 278476],
    "{279494}/{278499}": [279494, 278499],
    "{278921}/{280212}": [278921, 280212],
    "{22321}/{278304}": [22321, 278304],
    "{278981} and {278395}": [278981, 278395],
    "{278981} and {275982}": [278981, 275982],
}

# Classic's IDs of dungeon set upgrades that some guides give, and the ones WoW: Forever's quests reward, which
# are what a player wears: the same names, but for the boots (theirs have an unused copy under the old name).
FOREVER_IDS = {
    22002: 226832,  # Darkmantle Belt
    22003: 226831,  # Darkmantle Boots: Darkmantle Footpads
    22005: 226829,  # Darkmantle Cap
    22008: 226826,  # Darkmantle Spaulders
    22011: 226885,  # Beastmaster's Bindings
    22013: 226887,  # Beastmaster's Cap
    22060: 226886,  # Beastmaster's Tunic
    22061: 226881,  # Beastmaster's Boots: Beastmaster's Treads
    22069: 226932,  # Sorcerer's Robes
    22077: 226911,  # Deathmist Wraps
    22088: 226970,  # Soulforge Bracers
    22089: 226973,  # Soulforge Breastplate
}

# Pairs a guide has wrong: a leather item and a mail one.
NOT_TWINS = {(271955, 272106)}

# AllTheThings' instances -> the client's instance maps (an ID it made up, or the retail journal's).
INSTANCES = {
    63: 36,
    64: 33,
    226: 389,
    227: 48,
    228: 230,
    229: 229,
    230: 429,
    231: 90,
    232: 349,
    233: 129,
    234: 47,
    236: 329,
    237: 109,
    238: 34,
    239: 70,
    240: 43,
    241: 209,
    246: 289,
    316: 189,
    760: 249,
    78790: 3052,
}
# Names the client's table has in a form players don't use.
PLACE_NAMES = {
    34: "The Stockade",
    36: "The Deadmines",
    2998: "Excavation Site",
    3052: "The Barrow Deeps",
}
# AllTheThings' headers for an instance's parts that go by a name of their own.
WINGS = {
    -353: "Lower Blackrock Spire",
    -354: "Upper Blackrock Spire",
    -355: "Dire Maul East",
    -356: "Dire Maul North",
    -357: "Dire Maul West",
    -361: "Scarlet Monastery Graveyard",
    -362: "Scarlet Monastery Library",
    -363: "Scarlet Monastery Armory",
    -364: "Scarlet Monastery Cathedral",
    -365: "Stratholme Live",
    -366: "Stratholme Undead",
}
# Holidays and world events, which are in no one place.
EVENTS = {
    -37: "Darkmoon Faire",
    -574: "Winter Veil",
    -576: "Hallow's End",
    -579: "Love is in the Air",
    -580: "Lunar Festival",
    -582: "Midsummer Fire Festival",
    -583: "Noblegarden",
    -588: "Fishing Extravaganza",
    -723: "Elemental Invasion",
}
TIER_HALF = -318  # the quests for the dungeon sets' upgrades
TRASH, ANY_BOSS = -63, -19
COMMON_VENDORS, PVP_GEAR, WORLD_DROPS, STARTING = -22, -821, -698, -796
PVP_FACTION = {-210: "A", -211: "H"}
PROFESSIONS = {
    164: "Blacksmithing",
    165: "Leatherworking",
    171: "Alchemy",
    185: "Cooking",
    197: "Tailoring",
    202: "Engineering",
    333: "Enchanting",
}
STANDINGS = [(42000, "Exalted"), (21000, "Revered"), (9000, "Honored"), (3000, "Friendly")]
RANKS = {4: "Friendly", 5: "Honored", 6: "Revered", 7: "Exalted"}  # the client's numbers for them (ItemSparse)
# Quartermasters whose items need a standing that AllTheThings leaves out: the NPC -> its faction.
QUARTERMASTERS = {13216: 730, 13217: 730, 13218: 729, 13219: 729, 14753: 890, 14754: 889}
# Alterac Valley's items don't have it in the client's tables either: from Wowhead's tooltips.
ALTERAC = {
    **{item: "Honored" for item in range(19083, 19099)},
    **{item: "Revered" for item in range(19099, 19105)},
    **{item: "Exalted" for item in (*range(19308, 19313), 19315, 19321, 19323, 19324, 19325, 21563)},
}

# Objects items come out of, by their names on Wowhead: chests, and a few things out in the world.
OBJECTS = {
    113768: "Brightly Colored Egg",
    142184: "Captain's Chest",
    144064: "Gordunni Dirt Mound",
    160836: "Relic Coffer",
    161495: "Secret Safe",
    169243: "Chest of The Seven",
    179564: "Gordok Tribute",
    179697: "Arena Treasure Chest",
    180248: "School of Tastyfish",
    618822: "Ancient Sword",
}
# Chests that hold a boss's loot once it is beaten: they show as the boss. The guides and the DungeonJournal
# addon's raid loot agree with items seen looted right after each one's death.
BOSS_CHESTS = {
    651023: 259912,  # Cache of the Warden: Sonya Darkhallow
    665113: 259911,  # Del'lynar's Effects: Del'lynar Songwood
}
# And a fight whose loot is in a chest: AllTheThings' encounter -> the object.
FIGHT_CHESTS = {385: 169243}  # The Seven, Blackrock Depths

# The maps of Forever's own instances are numbered from here. AllTheThings numbers their fights as the client does;
# an old instance's go by the retail journal's IDs, which are other fights' in the client's table.
FOREVER_MAPS = 2900

# Bosses players call by the fight's name, not the NPC's AllTheThings lists it under.
NPC_NAMES = {
    250079: "The Wild King",
    250080: "Council of Thorns",
    250081: "Time-Lost Battalion",
    5719: "The four dragonkin",  # Morphaz, Hazzas, Weaver and Dreamscythe, Sunken Temple
}
# Where NPCs are that AllTheThings gives no place.
NPC_PLACES = {227853: "Stranglethorn Vale", 8924: "Blackrock Mountain"}
HYJAL, BARROW, STRATHOLME, TERRACE, ZULFARRAK = 2981, 3052, 329, 3001, 209
BLASTED_LANDS, MOUNT_HYJAL = 1419, 2482  # zones' UiMaps
WATCHERS = 2819
SONYA, UMBRINOTH, TEREMUS, BALZAPHON = 259912, 259913, 7846, 14684
# What AllTheThings lacks or has no place for: item -> a source. From the guides, Wowhead's item pages and tooltips
# ("Dropped by", "Reward from"), the DungeonJournal addon's raid loot, wowtbc.gg's loot tables and items seen
# dropping in raids (2026-12-15 to 12-26).
CORRECTIONS = {
    # The Barrow Deeps' last two bosses. Two or more of those agree on each item, but for Umbrinoth's 278655 (the
    # DungeonJournal only) and 278974 (wowtbc.gg only).
    **{item: ("drop", BARROW, SONYA) for item in (278944, 278978, 279503)},
    **{item: ("drop", BARROW, UMBRINOTH) for item in (278608, 278613, 278655, 278678, 278685, 278913, 278915, 278917)},
    **{item: ("drop", BARROW, UMBRINOTH) for item in (278922, 278923, 278924, 278925, 278946, 278948, 278956, 278972)},
    **{item: ("drop", BARROW, UMBRINOTH) for item in (278974, 278985, 278989, 278990, 280573)},
    278987: ("in", BARROW),  # one of the two: they differ on which
    276786: ("quest", 97273, MOUNT_HYJAL),  # The Darkened Glaive, for Sonya's sword
    279518: ("trash", HYJAL),
    266152: ("questline", HYJAL),  # the druids' staff's legendary questline
    266153: ("questline", HYJAL),
    282027: ("npc", BLASTED_LANDS, TEREMUS),
    23125: ("drop", STRATHOLME, BALZAPHON),
    287040: ("trash", TERRACE),
    9372: ("text", "Jang'thraze and Sang'thraze (Zul'Farrak)"),  # the two combined
    # Anything in Zul'Farrak drops these, not only the rare one AllTheThings has them under (the classic database).
    **{item: ("trash", ZULFARRAK) for item in (862, 2040, 5616, 6440, *range(9480, 9485), 9511, 9512)},
    276632: ("text", "Scroll of Wit on a Witchblade"),
    **{item: ("pvp",) for item in (16481, 16482, 16579)},
    # The Watchers' signets, by name: Initiate's, Tracker's, Watcher's, Warden's (the Initiate's: AllTheThings).
    **{item: ("rep", WATCHERS, "Honored") for item in range(275972, 275976)},
    **{item: ("rep", WATCHERS, "Revered") for item in (275976, 275977, 275979, 275980)},
    **{item: ("rep", WATCHERS, "Exalted") for item in range(275981, 275985)},
}

# Sources AllTheThings has that aren't so: item -> their kind.
WRONG = {272403: "drop"}  # Pix Xizzix's; Wowhead has it 0 times in 2,453 of the boss's kills

# The guides' items that this build of the client doesn't know, so can't name.
ITEM_NAMES = {
    266151: "Twisted Bough of the World Tree",
    266152: "Bough of the World Tree",
    266153: "Taldramir, the Whispering Wood",
}

# AllTheThings' filters ("f") of things you wear, for items the client's tables don't hold.
WORN_FILTERS = {1, *range(3, 9), *range(20, 30), 31, 32, 33, 34, 36, 51, 52, 53, 54, 57}
WORN_TYPES = {1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 20, 21, 22, 23, 25, 26, 28}
MIN_QUALITY = 2  # Uncommon: nothing below it is worth a list

# The kinds of source, the best first (an item's first one shows in the list), and the code each has in
# Data.lua (TimmyUI/Bis/Sources.lua reads them).
KINDS = ["token", "drop", "bosses", "trash", "chest", "in", "quest", "questline", "tierhalf", "vendor", "rep"]
KINDS += ["craft", "pvp", "npc", "zone", "event", "world", "text"]
CODES = {
    "token": "k",
    "drop": "d",
    "bosses": "b",
    "trash": "t",
    "chest": "o",
    "in": "i",
    "quest": "q",
    "questline": "l",
    "tierhalf": "h",
    "vendor": "v",
    "rep": "r",
    "craft": "c",
    "pvp": "p",
    "npc": "n",
    "zone": "z",
    "event": "e",
    "world": "w",
    "text": "x",
}


class Places:
    """The places sources are in, numbered as they come up: { name, instance map or None }."""

    def __init__(self):
        self.maps = {int(row["ID"]): row["MapName_lang"] for row in db2.load("Map", FLAVOR)}
        self.zones = {int(row["ID"]): row["Name_lang"] for row in db2.load("UiMap", FLAVOR)}
        self.list, self.index = [], {}

    def add(self, name, instance=None):
        key = (name, instance)
        if key not in self.index:
            self.list.append(key)
            self.index[key] = len(self.list)
        return self.index[key]

    def instance(self, map_id, wing=None):
        return self.add(wing or PLACE_NAMES.get(map_id) or self.maps[map_id], map_id)

    def zone(self, ui_map):
        name = self.zones.get(ui_map)
        return self.add(name) if name else None


class Sources:
    """Where each item comes from, out of AllTheThings' tree and CORRECTIONS."""

    def __init__(self, places, guide_items):
        self.places = places
        self.tier = {int(token): entry for token, entry in json.loads(TIER.read_text(encoding="utf-8")).items()}
        self.guide_items = guide_items | set(self.tier)
        self.items = {int(row["ID"]): int(row["InventoryType"]) for row in db2.load("Item", FLAVOR)}
        sparse = db2.load("ItemSparse", FLAVOR)
        self.quality = {int(row["ID"]): int(row["OverallQualityID"]) for row in sparse}
        self.standing = {int(row["ID"]): RANKS.get(int(row["MinReputation"])) for row in sparse} | ALTERAC
        self.encounters = {
            int(row["ID"]): (row["Name_lang"], int(row["MapID"])) for row in db2.load("DungeonEncounter", FLAVOR)
        }
        self.npc_names = dict(NPC_NAMES)  # names that win over the NPC's own
        self.by_item = collections.defaultdict(dict)  # [item] = { source: True }, in the order found
        self.unseen = collections.defaultdict(dict)  # the same, of places AllTheThings marks
        self.unplaced = collections.Counter()

    def worn(self, item, filters):
        if item in self.guide_items:
            return True
        if item in self.items:
            if self.items[item] not in WORN_TYPES:
                return False
        elif not filters & WORN_FILTERS:
            return False
        return self.quality.get(item, MIN_QUALITY) >= MIN_QUALITY

    def read(self, nodes):
        tree = att.Tree(nodes)
        found = collections.defaultdict(list)
        for node in tree.nodes.values():
            item = item_of(node)
            if item:
                found[item].append(node)
        for item, of in found.items():
            if not self.worn(item, {node["f"].get("f") for node in of}):
                continue
            for node in of:
                self.take(tree, item, node)
        raids = {index + 1 for index, (_, map_id) in enumerate(self.places.list) if map_id in (HYJAL, BARROW)}
        for item, marked in self.unseen.items():
            new = [source for source in marked if source[0] == "drop" and source[1] in raids]
            if not self.by_item.get(item) and (new or item in self.guide_items):
                self.by_item[item] = {source: True for source in new or marked}

    def take(self, tree, item, node):
        source = self.classify(tree, node)
        if source:
            # AllTheThings marks what is gone, or that no one has reported yet (some of the new raids' drops).
            found = self.unseen if tree.removed(node) else self.by_item
            side = None if source[0] == "tierhalf" else tree.faction(node)  # both sides have those quests
            found[item][(*source, side)] = True

    def classify(self, tree, node):
        """(kind, ...) of where `node`, an item in AllTheThings' tree, comes from; None: nowhere to show."""
        chain = list(tree.ancestors(node))
        headers = {ancestor["id"][0] for ancestor in chain if ancestor["k"] == "CreateCustomHeader" and ancestor["id"]}
        category = chain[-1]["id"][0] if chain else None
        if headers & {STARTING, COMMON_VENDORS} or category in ("Promotions", "Unsorted", "NeverImplemented"):
            return None
        instance = next((a for a in chain if a["k"] == "CreateInstance"), None)
        place, in_instance = None, instance is not None
        if instance:
            wing = next((WINGS[header] for header in headers if header in WINGS), None)
            place = self.places.instance(INSTANCES.get(instance["id"][0], instance["id"][0]), wing)
        else:
            event = next((EVENTS[header] for header in headers if header in EVENTS), None)
            zone = next((a for a in chain if a["k"] == "CreateMap"), None)
            if event:
                place = self.places.add(event)
            elif zone:
                place = self.places.zone(zone["id"][0])
        vendor = bool(headers & att.VENDOR_HEADERS) or node["f"].get("cost") is not None
        for ancestor in chain:
            kind, ids = ancestor["k"], ancestor["id"]
            if kind == "CreateQuest":
                if TIER_HALF in headers:
                    return ("tierhalf",)
                return ("quest", ids[0], place or 0)
            if kind == "CreateProfession":
                top = [a["id"][0] for a in chain if a["k"] == "CreateProfession"][-1]
                return ("craft", PROFESSIONS[top]) if top in PROFESSIONS else None
            if kind == "CreateNPC":
                if not place and ids[0] in NPC_PLACES:
                    place = self.places.add(NPC_PLACES[ids[0]])
                if vendor:
                    return self.vendor(node, ids[0], place)
                return ("drop" if in_instance else "npc", place or 0, ids[0])
            if kind == "CreateEncounter" and in_instance and ids[0] in FIGHT_CHESTS:
                return ("chest", place, FIGHT_CHESTS[ids[0]])
            if kind == "CreateEncounter" and in_instance:
                name, map_id = self.encounters.get(ids[0], (None, None))
                npc = ancestor["f"].get("npcID") or (ancestor["f"].get("crs") or [None])[0]
                if npc is None:
                    return ("bosses", place)
                if name and map_id == self.places.list[place - 1][1] and map_id >= FOREVER_MAPS:
                    self.npc_names.setdefault(npc, name)
                return ("drop", place, npc)
            if kind == "CreateObject":
                if in_instance and ids[0] in BOSS_CHESTS:
                    return ("drop", place, BOSS_CHESTS[ids[0]])
                return ("chest" if in_instance else "zone", place, ids[0]) if place else None
            if kind == "CreateCustomHeader" and ids:
                if ids[0] == TRASH and place:
                    return ("trash" if in_instance else "zone", place)
                if in_instance and (ids[0] == ANY_BOSS or len(ancestor["f"].get("crs") or []) > 1):
                    return ("bosses", place)  # some of its bosses, such as Sunken Temple's on the balcony
                if ids[0] in PVP_FACTION or ids[0] == PVP_GEAR:
                    return ("pvp",)
                if ids[0] == WORLD_DROPS:
                    return ("world",)
        if in_instance:
            return ("in", place)
        if place:
            return ("event" if headers & set(EVENTS) else "zone", place)
        self.unplaced[" < ".join(a["k"].replace("Create", "") for a in chain)] += 1
        return None

    def vendor(self, node, npc, place):
        wanted = node["f"].get("minReputation")
        if isinstance(wanted, list) and len(wanted) == 2:
            for least, standing in STANDINGS:
                if wanted[1] >= least:
                    return ("vendor", npc, place or 0, wanted[0], standing)
        standing = self.standing.get(item_of(node))
        if standing and npc in QUARTERMASTERS:
            return ("vendor", npc, place or 0, QUARTERMASTERS[npc], standing)
        return ("vendor", npc, place or 0)

    def correct(self):
        """CORRECTIONS and WRONG, and the raid sets' pieces: each comes from its token."""
        for item, kind in WRONG.items():
            self.by_item[item] = {source: True for source in self.by_item[item] if source[0] != kind}
        for item, source in CORRECTIONS.items():
            if source[0] in ("in", "trash", "questline"):
                source = (source[0], self.places.instance(source[1]))
            elif source[0] == "drop":
                source = ("drop", self.places.instance(source[1]), source[2])
            elif source[0] == "npc":
                source = ("npc", self.places.zone(source[1]), source[2])
            elif source[0] == "quest":
                source = ("quest", source[1], self.places.zone(source[2]))
            self.by_item[item] = {(*source, None): True}
        for token, entry in self.tier.items():
            for item in entry["pieces"]:
                self.by_item[item] = {("token", token, None): True}

    def ordered(self, item):
        """An item's sources, the best first: each (kind, ..., faction or None)."""
        return sorted(self.by_item.get(item, {}), key=rank)

    def objects(self):
        """The chests and the like the sources name, by ID."""
        found = (source for sources in self.by_item.values() for source in sources)
        return {source[2] for source in found if source[0] in ("chest", "zone") and len(source) > 3}


def rank(source):
    """Where a source goes among an item's, the best first: by its kind, and a fight's chest before any other."""
    return KINDS.index(source[0]), source[0] == "chest" and source[2] not in FIGHT_CHESTS.values()


def item_of(node):
    ids = node["id"]
    if node["k"] == "CreateItem" and ids:
        return ids[0]
    if node["k"] == "CreateItemSource" and len(ids) > 1:
        return ids[1]
    return None


def cell_items(cell):
    """The item IDs of a ranking's item cell, and the twins among them: ([ID, ...], [(a, b), ...])."""
    if re.fullmatch(r"\d+", cell):
        return [int(cell)], []
    if cell in CELLS:
        items = list(CELLS[cell])
        return items, [(12543, 12545)] if "{12545}" in cell else []
    ids = [int(each) for each in re.findall(r"\{(\d+)\}", cell)]
    if len(ids) < 2:
        return ids, []
    if re.fullmatch(r"\{\d+\} \(\{\d+\}\)", cell):  # a set's piece, and the token that buys it
        return ids[:1], []
    return ids[:1], [(ids[0], ids[1])]


def cell_note(cell):
    """The random suffix a cell asks for ("of Magic"), or None."""
    cell = re.sub(r" \(Champion, Monkey.*\)", " of the Champion, Monkey or Bear", cell)
    match = re.match(r"\{\d+\}(?: /)? \(?(of [^/()]+?)\)?(?: / (of [^/]+?))?(?: / (?:Random suffix|random suffix|or).*)?$", cell)
    if not match:
        return None
    note = match.group(1).strip()
    if match.group(2):
        note += " or " + match.group(2).strip()[3:]
    return note


class Guides:
    """tools/bis/guides.txt: per guide its sets, its rankings, its notes; and every item in them."""

    def __init__(self, text):
        self.read = {}  # [guide] = { author, changed, sets = { tab: { slot: item } }, ranks = [...] }
        self.labels = []
        self.problems = []
        current = None
        for line in text.splitlines():
            kind, _, rest = line.partition("|")
            if kind == "P":
                guide, author, changed = rest.split("|")
                current = {"author": author, "changed": changed, "sets": {}, "ranks": []}
                self.read[guide] = current
            elif kind == "G":
                tab, items = rest.rsplit("|", 1)
                current["sets"]["~" if tab.startswith("~") else tab] = {
                    int(slot): FOREVER_IDS.get(int(item), int(item))
                    for slot, item in (pair.split("=") for pair in items.split(";"))
                }
            elif kind == "R":
                heading, tab, rows = rest.split("|", 2)
                current["ranks"].append((heading, tab, [row.split(".", 1) for row in rows.split(";")]))
            elif kind == "Q":
                self.labels = rest.split("|")

    def options(self, guide):
        """[slot] = [(item, tag or None), ...] in the guide's order (an item once, at its first rank), the twins
        among the items, and the notes: [item] = the random suffix to look for."""
        slots, twins, notes = collections.defaultdict(list), [], {}
        for heading, _, rows in self.read[guide]["ranks"]:
            slot = next((each for pattern, each in HEADINGS if re.search(pattern, heading, re.I)), None)
            if not slot:
                self.problems.append(f"{guide}: no slot for the heading {heading!r}")
                continue
            for rank, cell in rows:
                items, pair = cell_items(cell)
                items = [FOREVER_IDS.get(item, item) for item in items]
                twins += pair
                label = self.labels[int(rank)].strip()
                tag = TAGS.get(label)
                if not tag and label not in UNRANKED:
                    self.problems.append(f"{guide}: no tag for the rank {label!r}")
                    continue
                for item in items:
                    if all(item != each for each, _ in slots[slot]):
                        slots[slot].append((item, tag))
                note = cell_note(cell)
                if note and items:
                    notes.setdefault(items[0], note)
        return dict(slots), twins, notes

    def items(self):
        found = set()
        for guide in self.read:
            for gear in self.read[guide]["sets"].values():
                found.update(item for slot, item in gear.items() if slot in SLOTS)
            slots, twins, _ = self.options(guide)
            for rows in slots.values():
                found.update(item for item, _ in rows)
            for pair in twins:
                found.update(pair)
        return found


def npc_names(sources, wanted):
    """{npc: name} for `wanted`; and the NPCs without a name."""
    classic = {
        row["Entry"]: row["Name"] for row in cmangos.load(CMANGOS, ROOT / ".cache" / "parsed")["creature_template"]
    }
    mine = {int(npc): name for npc, name in json.loads(NPCS.read_text(encoding="utf-8")).items()} if NPCS.exists() else {}
    names, missing = {}, []
    for npc in sorted(wanted):
        name = sources.npc_names.get(npc) or mine.get(npc) or classic.get(npc)
        if name:
            names[npc] = name
        else:
            missing.append(npc)
    return names, missing


def fetch_names(missing):
    """Asks Wowhead's public tooltips for the NPCs' names and adds them to npcs.json."""
    mine = json.loads(NPCS.read_text(encoding="utf-8")) if NPCS.exists() else {}
    for npc in missing:
        request = urllib.request.Request(
            f"https://nether.wowhead.com/forever/tooltip/npc/{npc}", headers={"User-Agent": "Mozilla/5.0"}
        )
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                name = json.loads(response.read()).get("name")
        except OSError as error:
            print(f"npc {npc}: {error}")
            continue
        if name:
            mine[str(npc)] = name
        time.sleep(0.2)
    ordered = {npc: mine[npc] for npc in sorted(mine, key=int)}
    NPCS.write_text(json.dumps(ordered, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")


def twin_table(guides, sources):
    """{Alliance's item: Horde's} of the items with a version for each side, from AllTheThings' sides."""
    pairs, table, problems = set(), {}, []
    for guide in guides.read:
        pairs.update(tuple(sorted(pair)) for pair in guides.options(guide)[1])
    for a, b in sorted(pairs - NOT_TWINS):
        sides = []
        for item in (a, b):
            found = {source[-1] for source in sources.by_item.get(item, {})}
            sides.append(found.pop() if len(found) == 1 else None)
        if sides in (["H", "A"], ["H", None], [None, "A"]):
            a, b = b, a
        elif sides not in (["A", "H"], ["A", None], [None, "H"]):
            problems.append(f"{a} and {b}: which side's is which? ({sides})")
            continue
        if a in table or b in table.values():
            problems.append(f"{a} and {b}: one of them is paired already")
        table[a] = b
    return table, problems


def lua_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def render(guides, sources, places, names, twins):
    tags, out = [], []

    def tag_number(tag):
        if tag is None:
            return 0
        if tag not in tags:
            tags.append(tag)
        return tags.index(tag) + 1

    specs = []
    for class_name, guide, name in SPECS:
        read = guides.read[guide]
        options, _, notes = guides.options(guide)
        rows = [f'\t{{ key = "{guide.replace("/", "-")}", class = "{class_name}", name = {lua_string(name)},']
        rows.append("\t\tsets = {")
        for raid_first in (True, False):
            for tab, (key, shown) in SETS[guide].items():
                if key.startswith("raid") != raid_first:
                    continue
                gear = read["sets"][tab]
                items = " ".join(f"{slot}={item}" for slot, item in sorted(gear.items()) if slot in SLOTS)
                rows.append(f"\t\t\t{{ key = {lua_string(key)}, name = {lua_string(shown)}, items = {lua_string(items)} }},")
        rows.append("\t\t},")
        rows.append("\t\toptions = {")
        for slot, ranked in sorted(options.items()):
            packed = " ".join(f"{item}:{tag_number(tag)}" for item, tag in ranked)
            rows.append(f"\t\t\t[{slot}] = {lua_string(packed)},")
        rows.append("\t\t},")
        if notes:
            packed = ", ".join(f"[{item}] = {lua_string(note)}" for item, note in sorted(notes.items()))
            rows.append(f"\t\tnotes = {{ {packed} }},")
        rows.append("\t},")
        specs += rows

    # Where items come from: a line per source, the kinds in KINDS' order, each with its items.
    lines = collections.defaultdict(list)
    for item in sources.by_item:
        for source in sources.ordered(item):
            lines[source].append(item)

    def head(source):
        kind, fields, side = source[0], source[1:-1], source[-1]
        return CODES[kind] + (side or "") + "".join(f" {field}" for field in fields)

    ordered = sorted(lines.items(), key=lambda entry: (rank(entry[0]), head(entry[0])))
    packed = [f"{head(source)},{','.join(str(item) for item in sorted(items))}," for source, items in ordered]

    factions = {int(row["ID"]): row["Name_lang"] for row in db2.load("Faction", FLAVOR)}
    used = {source[3] for source in lines if source[0] == "vendor" and len(source) > 4}
    used |= {source[1] for source in lines if source[0] == "rep"}

    changed = sorted(read["changed"] for read in guides.read.values())
    read_on = re.search(r"read (\d{4}-\d{2}-\d{2})", GUIDES.read_text(encoding="utf-8")).group(1)
    out += [
        "-- Generated by tools/bis.py --write. Do not edit.",
        "-- The BiS Tracker's lists and where items come from.",
        "--",
        "-- The lists are the gear sets and rankings of Wowhead's WoW: Forever \"Best in Slot\" guides",
        f"-- (read {read_on}; last changed {changed[0]} to {changed[-1]}).",
        "-- Where items come from is AllTheThings' WoW: Forever database (MIT; see THIRD_PARTY_NOTICES.txt),",
        "-- for every item of at least Uncommon quality that you can wear and that has a known place.",
        "-- Game data (c) Blizzard Entertainment.",
        "local _, ns = ...",
        "",
        "local Data = {}",
        "ns.BisData = Data",
        "",
        '-- Each spec\'s guide: sets (items: "inventory slot=item ID ...") and options, its ranking of a slot\'s',
        "-- items, the best first (item ID:rank, a number into TAGS, 0: none; rings are under 11, trinkets under 13).",
        "-- notes: the random suffix an item should have.",
        "Data.SPECS = {",
        *specs,
        "}",
        "",
        "Data.TAGS = {",
        *[f"\t{lua_string(tag)}," for tag in tags],
        "}",
        "",
        "-- Items with a version for each side: [the Alliance's] = the Horde's.",
        "Data.TWINS = {",
        *[f"\t[{a}] = {b}," for a, b in sorted(twins.items())],
        "}",
        "",
        "-- Items the client doesn't know yet.",
        "Data.NAMES = {",
        *[f"\t[{item}] = {lua_string(name)}," for item, name in sorted(ITEM_NAMES.items())],
        "}",
        "",
        "-- Places: name, and the map of one that is an instance.",
        "Data.PLACES = {",
        *[
            f"\t{{ {lua_string(name)}, {map_id} }}," if map_id else f"\t{{ {lua_string(name)} }},"
            for name, map_id in places.list
        ],
        "}",
        "",
        "Data.FACTIONS = {",
        *[f"\t[{faction}] = {lua_string(factions[faction])}," for faction in sorted(used)],
        "}",
        "",
        "-- Chests and other objects items come out of.",
        "Data.OBJECTS = {",
        *[f"\t[{each}] = {lua_string(OBJECTS[each])}," for each in sorted(sources.objects() & set(OBJECTS))],
        "}",
        "",
        "-- NPCs, a line each: ID=name.",
        "Data.NPCS = [==[",
        "",
        *[f"{npc}={name}" for npc, name in sorted(names.items())],
        "]==]",
        "",
        "-- A line per source: what it is (Bis/Sources.lua has the codes) and its items' IDs.",
        "Data.SOURCES = {",
        *[f"\t{lua_string(line)}," for line in packed],
        "}",
    ]
    return "\n".join(out) + "\n"


def build():
    """(Data.lua's text, problems, a few numbers about it)."""
    guides = Guides(GUIDES.read_text(encoding="utf-8"))
    guide_items = guides.items()
    places = Places()
    sources = Sources(places, guide_items)
    sources.read(att.dump(CATEGORIES))
    sources.correct()
    problems = list(dict.fromkeys(guides.problems))
    for _, guide, _ in SPECS:
        if set(guides.read[guide]["sets"]) != set(SETS[guide]):
            problems.append(f"{guide}: its sets are {sorted(guides.read[guide]['sets'])}, not {sorted(SETS[guide])}")
    twins, undecided = twin_table(guides, sources)
    problems += undecided
    wanted = {source[2] for found in sources.by_item.values() for source in found if source[0] in ("drop", "npc")}
    wanted |= {source[1] for found in sources.by_item.values() for source in found if source[0] == "vendor"}
    names, missing = npc_names(sources, wanted)
    problems += [f"npc {npc}: no name" for npc in missing]
    problems += [f"object {each}: no name (add it to OBJECTS)" for each in sorted(sources.objects() - set(OBJECTS))]
    unnamed = {item for item in guide_items if item not in sources.items}
    problems += [f"item {item}: the client doesn't know it" for item in sorted(unnamed - set(ITEM_NAMES))]
    unknown = sorted(item for item in guide_items if not sources.by_item.get(item))
    facts = {
        "guides": len(SPECS),
        "sets": sum(len(read["sets"]) for read in guides.read.values()),
        "guide items": len(guide_items),
        "guide items without a source": unknown,
        "items with a source": sum(1 for found in sources.by_item.values() if found),
        "unplaced": dict(sources.unplaced),
        "missing names": missing,
    }
    return render(guides, sources, places, names, twins), problems, facts


def main():
    arguments = sys.argv[1:]
    text, problems, facts = build()
    if "--names" in arguments and facts["missing names"]:
        fetch_names(facts["missing names"])
        text, problems, facts = build()
    facts.pop("missing names")
    for name, value in facts.items():
        print(f"{name}: {value}")
    for problem in problems:
        print(f"PROBLEM: {problem}")
    if "--write" in arguments:
        OUTPUT.parent.mkdir(exist_ok=True)
        OUTPUT.write_text(text, encoding="utf-8", newline="\n")
        print(f"wrote {OUTPUT.relative_to(ROOT)}: {len(text)} bytes")
        return 1 if problems else 0
    current = OUTPUT.read_text(encoding="utf-8") if OUTPUT.exists() else ""
    if current != text:
        print(f"PROBLEM: {OUTPUT.relative_to(ROOT)} is out of date: run tools/bis.py --write")
        return 1
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
