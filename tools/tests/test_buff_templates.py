import unittest
from types import SimpleNamespace

import buff_templates as bt


def tables():
    """A few game-table rows: an elixir, a food, an oil, a listed food, an item that only summons
    something, a mana potion and an item that does nothing."""
    return SimpleNamespace(
        items={13454: {}, 13931: {}, 20749: {}, 21023: {}, 5000: {}, 13444: {}, 2589: {}},
        item_names={13454: "Greater Arcane Elixir", 13931: "Nightfin Soup", 20749: "Brilliant Wizard Oil"},
        item_spells={
            13454: [17539],
            13931: [1249513],
            20749: [25122],
            21023: [25660],
            5000: [999],
            13444: [17531],
        },
        spell_names={
            17539: "Greater Arcane Elixir",
            1249513: "Nutritious Food",
            25122: "Brilliant Wizard Oil",
            25660: "Food",
            22888: "Rallying Cry of the Dragonslayer",
            999: "Summon Something",
        },
        spell_effects={17539: {6}, 1249513: {6, 64}, 25122: {54}, 25660: {6}, 999: {28}},
    )


DATA = {"partyKeys": ["intellect", "thorns"], "blessings": ["kings", "wisdom", "might"], "itemBuffs": [21023]}


def template(name="Arcane Mage: Raid", cls="MAGE", **preset):
    preset.setdefault("potions", [{"kind": "potion", "ids": [13444]}])
    return {"name": name, "label": "Arcane: Raid", "class": cls, "preset": preset}


def check(*templates):
    return bt.problems(dict(DATA, templates=list(templates)), tables())


class ProblemsTest(unittest.TestCase):
    def test_a_good_template(self):
        good = template(
            party={"thorns": True},
            blessings=["kings"],
            entries=[
                {"kind": "item", "ids": [13454]},
                {"kind": "item", "ids": [13931]},
                {"kind": "item", "ids": [21023]},
                {"kind": "weapon", "slot": "main", "ids": [20749]},
                {"kind": "weapon", "slot": "off", "ids": []},
                {"kind": "spell", "ids": [22888]},
            ],
        )
        self.assertEqual(check(good), [])

    def test_unknown_items_and_spells(self):
        found = check(template(entries=[{"kind": "item", "ids": [9]}, {"kind": "spell", "ids": [1]}]))
        self.assertEqual(len(found), 2)
        self.assertIn("item 9 doesn't exist", found[0])
        self.assertIn("no spell 1", found[1])

    def test_kinds_must_match_what_items_do(self):
        found = check(
            template(
                entries=[
                    {"kind": "item", "ids": [20749]},
                    {"kind": "weapon", "slot": "main", "ids": [13454]},
                    {"kind": "item", "ids": [5000]},
                ]
            )
        )
        self.assertEqual(len(found), 3)
        self.assertIn("use a weapon entry", found[0])
        self.assertIn("doesn't enchant a weapon", found[1])
        self.assertIn("puts no buff on you", found[2])

    def test_potions_are_items_you_can_use(self):
        found = check(
            template(name="Unknown", potions=[{"ids": [9]}, {"ids": [2589]}]),
            template(name="None", potions=[]),
            template(name="Odd", potions=[{"ids": []}, {"ids": [13444, 13444]}]),
        )
        self.assertEqual(len(found), 5, found)
        self.assertIn("potion 1: item 9 doesn't exist or can't be used", found[0])
        self.assertIn("potion 2: item 2589 doesn't exist or can't be used", found[1])
        self.assertIn("0 potions, 1-20 are needed", found[2])
        self.assertIn("potion 1: 1-20 different IDs", found[3])
        self.assertIn("potion 2: 1-20 different IDs", found[4])

    def test_fields_and_limits(self):
        found = check(
            template(name="x" * 33),
            template(cls="DEATHKNIGHT"),
            template(name="Same"),
            template(name="Same"),
            template(name="Bad bits", party={"bogus": True, "thorns": "yes"}, blessings=["salvation"]),
            template(name="Weapon", entries=[{"kind": "weapon", "ids": [20749]}]),
            template(name="Long", entries=[{"kind": "spell", "ids": [22888]}] * 41),
            template(name="Empty", entries=[{"kind": "spell", "ids": []}, {"kind": "nope", "ids": [1]}]),
        )
        text = "\n".join(found)
        for expected in (
            "a name of 1-32 letters",
            "unknown class 'DEATHKNIGHT'",
            "the name is used twice",
            "bad party buff 'bogus'",
            "bad party buff 'thorns'",
            "unknown blessing 'salvation'",
            "needs slot main or off",
            "41 entries",
            "no IDs",
            "unknown kind 'nope'",
        ):
            self.assertIn(expected, text)


def scroll_tables():
    """Scrolls and an elixir: one of a class buff's stat, one of a stat no class buff raises, a mage's
    familiar (it also summons a pet) and an elixir of a class buff's stat (elixirs stack with it)."""
    scroll, elixir = {"ClassID": "0", "SubclassID": "4"}, {"ClassID": "0", "SubclassID": "2"}
    return SimpleNamespace(
        items={10306: scroll, 10310: scroll, 277493: scroll, 9179: elixir},
        item_names={10306: "Scroll of Spirit IV", 9179: "Elixir of Greater Intellect"},
        item_spells={10306: [12177], 10310: [12179], 277493: [1302303], 9179: [11396]},
        effect_rows={
            12177: [(6, 29, 4)],
            12179: [(6, 29, 0)],
            1302303: [(28, 0, 272012), (6, 29, 3)],
            11396: [(6, 29, 3)],
        },
    )


class StandInsTest(unittest.TestCase):
    def test_only_scrolls_that_only_raise_a_class_buffs_stat(self):
        self.assertEqual(bt.stand_ins(scroll_tables()), {10306: "spirit"})

    def test_the_addons_list_must_match_the_game(self):
        self.assertEqual(bt.stand_in_problems({"standIns": {"10306": "spirit"}}, scroll_tables()), [])
        found = bt.stand_in_problems({"standIns": {"9179": "intellect"}}, scroll_tables())
        self.assertEqual(len(found), 2)
        self.assertIn("item 9179 (Elixir of Greater Intellect) isn't a scroll", found[0])
        self.assertIn("lacks item 10306 (Scroll of Spirit IV)", found[1])
        found = bt.stand_in_problems({"standIns": {"10306": "intellect"}}, scroll_tables())
        self.assertEqual(
            found, ["Data.STAND_INS: item 10306 (Scroll of Spirit IV) stands in for 'spirit', not 'intellect'"]
        )


class WeaponSpellsTest(unittest.TestCase):
    def test_a_shamans_weapon_spells_and_their_imbues(self):
        tables = SimpleNamespace(
            spell_names={8232: "Windfury Weapon", 8233: "Windfury Weapon", 16316: "Rockbiter Weapon", 25122: "Oil"},
            enchants={8232: {360: 283}, 16316: {360: 1664}, 25122: {54: 2628}},
        )
        self.assertEqual(bt.weapon_spells(tables), {8232: 283, 16316: 1664}, "the proc spell and oils aren't")


@unittest.skipUnless((bt.ROOT / ".cache/inputs/wago/buffs/Item.csv").exists(), "game tables not fetched")
class TemplatesTest(unittest.TestCase):
    def test_every_built_in_preset_checks_out_against_the_game(self):
        self.assertEqual(bt.problems(bt.dump(), bt.Tables()), [])

    def test_the_addons_game_tables_are_up_to_date(self):
        data, tables = bt.dump(), bt.Tables()
        self.assertEqual(bt.stale_weapon_items(data, tables), [])
        self.assertEqual(bt.stand_in_problems(data, tables), [])


if __name__ == "__main__":
    unittest.main()
