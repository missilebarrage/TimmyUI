"""Checks TimmyUI's built-in buff presets against WoW Forever's own game tables, and writes the
table of what weapon enhancements put on a weapon.

The presets (TimmyUI/Buffs/Templates.lua, read through buff_templates_dump.lua) come from
Wowhead's class guides. This checks every one against the client's tables (wago.tools, the
pinned "buffs" build in inputs.json): each item exists and does what its entry expects (an item
entry's use spell puts a buff on you, or is food, which gives Well Fed; a weapon entry's item
enchants a weapon), each buff's spell exists, each potion (which only has to be in your bags) is an
item you can use, and names, kinds and limits are what the addon accepts.

It also checks Data.STAND_INS, the scrolls a class buff makes needless (a scroll of a stat
doesn't stack with the class buff of that stat): each listed item is a scroll whose only effect
raises that stat, and every such scroll is listed.

Forever has two kinds of weapon enhancement: oils and stones (Effect 54, a temporary enchant)
and imbues (Effect 360: poisons, Spellstones, Firestones, mage scrolls), which sit beside an oil
or a stone; a shaman's weapon spells (Windfury Weapon...) are imbues too. TimmyUI/Buffs/
WeaponItems.lua lists the enchant every such item and spell puts on a weapon, so a preset can tell
an oil from a poison on the same hand, and the weapon types an item takes
(SpellEquippedItems: a mage's imbue scroll only a staff, a weightstone only a blunt weapon);
--write regenerates it.

Usage: python3 -I tools/buff_templates.py [--write]
  (lists every preset's entries, then any problems; --write first rewrites WeaponItems.lua)
"""

import json
import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))  # -I leaves the script's own folder off the path

import db2  # noqa: E402

ROOT = TOOLS.parent
LUA = ROOT / ".tools" / "bin" / "lua"
DUMP = TOOLS / "buff_templates_dump.lua"
FLAVOR = "buffs"

CLASSES = {"WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"}
KINDS = {"item", "weapon", "spell"}
SLOTS = {"main", "off"}
FOOD_SPELLS = {"Nutritious Food", "Nutritious Drink"}  # each food's own spell gives Well Fed
EATING = "Food"  # older foods: eating, which may trigger a Well Fed buff
WELL_FED = "Well Fed"
APPLY_AURA = 6
APPLY_AREA_AURA_PARTY = 35
ENCHANT_ITEM_TEMPORARY = 54  # oils, stones
ENCHANT_ITEM_IMBUE = 360  # Forever's imbues: poisons, Spellstones, Firestones, mage scrolls
ON_USE = 0  # ItemEffect.TriggerType
WEAPON_CLASS = 2  # item class of weapons
CONSUMABLE, SCROLL = 0, 4  # item class and subclass of scrolls
MOD_STAT = 29  # EffectAura: a stat (EffectMiscValue_0: 2 Stamina, 3 Intellect, 4 Spirit)
STAND_IN_STATS = {"fortitude": 2, "intellect": 3, "spirit": 4}  # the stat each class buff raises
WEAPON_ITEMS = ROOT / "TimmyUI" / "Buffs" / "WeaponItems.lua"
WEAPON_SPELL_NAMES = {"Windfury Weapon", "Rockbiter Weapon", "Flametongue Weapon", "Frostbrand Weapon"}  # shaman
MAX_NAME_LETTERS = 32
MAX_ENTRIES = 40
MAX_POTIONS = 20
MAX_IDS = 20


def dump(lua=LUA):
    """The templates as Lua has them: { templates, partyKeys, blessings, itemBuffs }."""
    output = subprocess.run([str(lua), str(DUMP), str(ROOT)], check=True, capture_output=True, text=True).stdout
    return json.loads(output)


class Tables:
    """What the check needs from the game tables."""

    def __init__(self, flavor=FLAVOR, directory=None):
        self.items = {int(row["ID"]): row for row in db2.load("Item", flavor, directory)}
        self.item_names = {int(row["ID"]): row["Display_lang"] for row in db2.load("ItemSparse", flavor, directory)}
        effects = {int(row["ID"]): row for row in db2.load("ItemEffect", flavor, directory)}
        self.item_spells = {}
        for link in db2.load("ItemXItemEffect", flavor, directory):
            effect = effects.get(int(link["ItemEffectID"]))
            if effect and db2.num(effect["TriggerType"]) == ON_USE and db2.num(effect["SpellID"]) > 0:
                self.item_spells.setdefault(int(link["ItemID"]), []).append(db2.num(effect["SpellID"]))
        self.spell_names = {int(row["ID"]): row["Name_lang"] for row in db2.load("SpellName", flavor, directory)}
        self.weapon_types = {}  # spell -> the weapon subclasses it takes (a bit mask)
        for row in db2.load("SpellEquippedItems", flavor, directory):
            if db2.num(row["EquippedItemClass"]) == WEAPON_CLASS and db2.num(row["EquippedItemSubclass"]) > 0:
                self.weapon_types[int(row["SpellID"])] = db2.num(row["EquippedItemSubclass"])
        self.spell_effects = {}
        self.effect_rows = {}  # spell -> [(effect, aura, misc value)], one per effect
        self.triggers = {}  # spell -> spells its effects trigger
        self.enchants = {}  # spell -> { effect: enchantment ID } for weapon enchants
        for row in db2.load("SpellEffect", flavor, directory):
            spell, effect = int(row["SpellID"]), db2.num(row["Effect"])
            self.spell_effects.setdefault(spell, set()).add(effect)
            self.effect_rows.setdefault(spell, []).append(
                (effect, db2.num(row["EffectAura"]), db2.num(row["EffectMiscValue_0"]))
            )
            if db2.num(row["EffectTriggerSpell"]) > 0:
                self.triggers.setdefault(spell, set()).add(db2.num(row["EffectTriggerSpell"]))
            if effect in (ENCHANT_ITEM_TEMPORARY, ENCHANT_ITEM_IMBUE) and db2.num(row["EffectMiscValue_0"]) > 0:
                self.enchants.setdefault(spell, {})[effect] = db2.num(row["EffectMiscValue_0"])


def _gives_well_fed(tables, spell):
    return any(tables.spell_names.get(each) == WELL_FED for each in tables.triggers.get(spell, set()))


def item_role(tables, item, item_buffs):
    """What item `item` does when used: "food", "aura", "enchant" (an oil or stone), "imbue" (a
    poison, Spellstone...), "listed" (Data.ITEM_BUFFS) or None (no such item, or no use spell
    that does one of those)."""
    if item not in tables.items:
        return None
    if item in item_buffs:
        return "listed"
    roles = set()
    for spell in tables.item_spells.get(item, []):
        effects = tables.spell_effects.get(spell, set())
        name = tables.spell_names.get(spell)
        if name in FOOD_SPELLS or (name == EATING and _gives_well_fed(tables, spell)):
            roles.add("food")
        elif ENCHANT_ITEM_IMBUE in effects:
            roles.add("imbue")
        elif ENCHANT_ITEM_TEMPORARY in effects:
            roles.add("enchant")
        elif name != EATING and (APPLY_AURA in effects or APPLY_AREA_AURA_PARTY in effects):
            roles.add("aura")
    for role in ("food", "imbue", "enchant", "aura"):
        if role in roles:
            return role
    return None


def weapon_items(tables):
    """What every weapon enhancement puts on a weapon: ({ item: enchant } for oils and stones,
    { item: enchant } for imbues, { item: weapon subclass mask } for those that take only some
    weapons)."""
    temporary, imbues, types = {}, {}, {}
    for item, spells in tables.item_spells.items():
        for spell in spells:
            found = tables.enchants.get(spell, {})
            if ENCHANT_ITEM_IMBUE in found:
                imbues[item] = found[ENCHANT_ITEM_IMBUE]
            elif ENCHANT_ITEM_TEMPORARY in found:
                temporary[item] = found[ENCHANT_ITEM_TEMPORARY]
            else:
                continue
            if spell in tables.weapon_types:
                types[item] = tables.weapon_types[spell]
    return temporary, imbues, types


def weapon_spells(tables):
    """The imbue each rank of a shaman's weapon spells puts on a weapon: { spell: enchant }."""
    return {
        spell: tables.enchants[spell][ENCHANT_ITEM_IMBUE]
        for spell, name in tables.spell_names.items()
        if name in WEAPON_SPELL_NAMES and ENCHANT_ITEM_IMBUE in tables.enchants.get(spell, {})
    }


def render_weapon_items(tables, build):
    temporary, imbues, types = weapon_items(tables)
    lines = [
        f"-- Generated by tools/buff_templates.py --write from the game's tables (build {build}). Do not",
        "-- edit. What each weapon enhancement puts on a weapon (its SpellItemEnchantment ID): oils and",
        "-- stones a temporary enchant, imbues (poisons, Spellstones, Firestones, mage scrolls) one of",
        "-- their own beside it; for those that take only some weapons, which (a bit per weapon",
        "-- subclass: 1024 a staff); and the imbue of each rank of a shaman's weapon spells.",
        "-- Game data (c) Blizzard Entertainment.",
        "local _, ns = ...",
        "local Data = ns.BuffData",
        "",
        "Data.WEAPON_ENCHANTS = {",
    ]
    lines += [f"\t[{item}] = {enchant}," for item, enchant in sorted(temporary.items())]
    lines += ["}", "", "Data.WEAPON_IMBUES = {"]
    lines += [f"\t[{item}] = {enchant}," for item, enchant in sorted(imbues.items())]
    lines += ["}", "", "Data.WEAPON_TYPES = {"]
    lines += [f"\t[{item}] = {mask}," for item, mask in sorted(types.items())]
    lines += ["}", "", "Data.WEAPON_SPELLS = {"]
    lines += [f"\t[{spell}] = {enchant}," for spell, enchant in sorted(weapon_spells(tables).items())]
    lines.append("}")
    return "\n".join(lines) + "\n"


def stand_ins(tables):
    """The scrolls whose only effect raises a stat a class buff raises: { item: class buff key }."""
    keys = {stat: key for key, stat in STAND_IN_STATS.items()}
    out = {}
    for item, row in tables.items.items():
        if (db2.num(row.get("ClassID")), db2.num(row.get("SubclassID"))) != (CONSUMABLE, SCROLL):
            continue
        spells = tables.item_spells.get(item, [])
        effects = tables.effect_rows.get(spells[0], []) if len(spells) == 1 else []
        if len(effects) == 1 and effects[0][:2] == (APPLY_AURA, MOD_STAT) and effects[0][2] in keys:
            out[item] = keys[effects[0][2]]
    return out


def stand_in_problems(data, tables):
    """Differences between Data.STAND_INS and the scrolls the game's tables have."""
    have = {int(item): key for item, key in data.get("standIns", {}).items()}
    want = stand_ins(tables)
    out = []
    for item in sorted(set(have) | set(want)):
        name = tables.item_names.get(item, "?")
        if item not in want:
            out.append(f"Data.STAND_INS: item {item} ({name}) isn't a scroll that only raises a class buff's stat")
        elif item not in have:
            out.append(f"Data.STAND_INS lacks item {item} ({name}), a scroll of the stat {want[item]!r} raises")
        elif have[item] != want[item]:
            out.append(f"Data.STAND_INS: item {item} ({name}) stands in for {want[item]!r}, not {have[item]!r}")
    return out


def build_label():
    inputs = json.loads((TOOLS / "inputs.json").read_text(encoding="utf-8"))
    return inputs["wago"]["builds"][FLAVOR]["build"]


def problems(data, tables):
    """Everything wrong with the templates, as readable lines (none: all good)."""
    out = []
    party_keys = set(data["partyKeys"])
    blessings = set(data["blessings"])
    item_buffs = set(data["itemBuffs"])
    names = set()
    for template in data["templates"]:
        name = template.get("name")
        where = f"template {name!r}"
        if not isinstance(name, str) or not name or len(name) > MAX_NAME_LETTERS:
            out.append(f"{where}: a name of 1-{MAX_NAME_LETTERS} letters is needed")
        elif name in names:
            out.append(f"{where}: the name is used twice")
        names.add(name)
        if template.get("class") not in CLASSES:
            out.append(f"{where}: unknown class {template.get('class')!r}")
        if not isinstance(template.get("label"), str) or not template["label"]:
            out.append(f"{where}: no menu label")
        preset = template.get("preset") or {}
        for key, value in (preset.get("party") or {}).items():
            if key not in party_keys or not isinstance(value, bool):
                out.append(f"{where}: bad party buff {key!r} = {value!r}")
        for kind in preset.get("blessings") or []:
            if kind not in blessings:
                out.append(f"{where}: unknown blessing {kind!r}")
        entries = preset.get("entries") or []
        if len(entries) > MAX_ENTRIES:
            out.append(f"{where}: {len(entries)} entries, at most {MAX_ENTRIES}")
        for index, entry in enumerate(entries, 1):
            at = f"{where} entry {index}"
            kind, ids = entry.get("kind"), entry.get("ids") or []
            if kind not in KINDS:
                out.append(f"{at}: unknown kind {kind!r}")
                continue
            if len(ids) > MAX_IDS or len(set(ids)) != len(ids):
                out.append(f"{at}: at most {MAX_IDS} different IDs")
            if not ids and kind != "weapon":
                out.append(f"{at}: no IDs")
            if kind == "weapon" and entry.get("slot") not in SLOTS:
                out.append(f"{at}: a weapon entry needs slot main or off")
            for id_ in ids:
                if kind == "spell":
                    if id_ not in tables.spell_names:
                        out.append(f"{at}: no spell {id_}")
                    continue
                role = item_role(tables, id_, item_buffs)
                if role is None:
                    out.append(f"{at}: item {id_} doesn't exist or puts no buff on you")
                elif kind == "item" and role in ("enchant", "imbue"):
                    out.append(f"{at}: item {id_} enchants a weapon: use a weapon entry")
                elif kind == "weapon" and role not in ("enchant", "imbue"):
                    out.append(f"{at}: item {id_} doesn't enchant a weapon")
        potions = preset.get("potions") or []
        if not 1 <= len(potions) <= MAX_POTIONS:
            out.append(f"{where}: {len(potions)} potions, 1-{MAX_POTIONS} are needed")
        for index, potion in enumerate(potions, 1):
            at = f"{where} potion {index}"
            ids = potion.get("ids") or []
            if not ids or len(ids) > MAX_IDS or len(set(ids)) != len(ids):
                out.append(f"{at}: 1-{MAX_IDS} different IDs are needed")
            for id_ in ids:
                if id_ not in tables.items or not tables.item_spells.get(id_):
                    out.append(f"{at}: item {id_} doesn't exist or can't be used")
    return out


def stale_weapon_items(data, tables):
    """Differences between the weapon enhancement table the addon has and the game's tables."""
    temporary, imbues, types = weapon_items(tables)
    out = []
    for name, want, have in (
        ("WEAPON_ENCHANTS", temporary, data.get("weaponEnchants", {})),
        ("WEAPON_IMBUES", imbues, data.get("weaponImbues", {})),
        ("WEAPON_TYPES", types, data.get("weaponTypes", {})),
        ("WEAPON_SPELLS", weapon_spells(tables), data.get("weaponSpells", {})),
    ):
        have = {int(item): enchant for item, enchant in have.items()}
        if have != want:
            out.append(f"WeaponItems.lua {name} is out of date: run tools/buff_templates.py --write")
    return out


def describe(data, tables):
    """Every template's entries in words, for reviewing them."""
    lines = []
    for template in data["templates"]:
        lines.append(f"{template['name']} ({template['class']})")
        preset = template.get("preset") or {}
        if preset.get("party"):
            lines.append(f"  party: {json.dumps(preset['party'], sort_keys=True)}")
        if preset.get("blessings") is not None:
            lines.append(f"  blessings: {', '.join(preset['blessings']) or 'none'}")
        for entry in preset.get("entries") or []:
            if entry["kind"] == "spell":
                what = [f"{i} {tables.spell_names.get(i, '?')}" for i in entry["ids"]]
            else:
                what = [f"{i} {tables.item_names.get(i, '?')}" for i in entry["ids"]]
            slot = f" ({entry['slot']} hand)" if entry["kind"] == "weapon" else ""
            lines.append(f"  {entry['kind']}{slot}: {'; '.join(what) or 'any'}")
        for potion in preset.get("potions") or []:
            lines.append("  potion: " + "; ".join(f"{i} {tables.item_names.get(i, '?')}" for i in potion["ids"]))
    return lines


def main():
    tables = Tables()
    if "--write" in sys.argv[1:]:
        WEAPON_ITEMS.write_text(render_weapon_items(tables, build_label()), encoding="utf-8", newline="\n")
        print(f"wrote {WEAPON_ITEMS.relative_to(ROOT)}")
    data = dump()
    for line in describe(data, tables):
        print(line)
    found = problems(data, tables) + stale_weapon_items(data, tables) + stand_in_problems(data, tables)
    for line in found:
        print("PROBLEM: " + line)
    print(f"{len(data['templates'])} templates, {len(found)} problems")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
