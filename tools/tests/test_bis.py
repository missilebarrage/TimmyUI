import re
import unittest
from unittest import mock

import bis

# The client's tables, as far as these tests need them.
TABLES = {
    "Item": [{"ID": str(item), "InventoryType": str(kind)} for item, kind in ((100, 1), (101, 13), (102, 0), (103, 5))],
    "ItemSparse": [{"ID": str(item), "OverallQualityID": str(q)} for item, q in ((100, 3), (101, 4), (102, 3), (103, 1))],
    "Map": [{"ID": "2981", "MapName_lang": "Hyjal Summit"}, {"ID": "229", "MapName_lang": "Blackrock Spire"}]
    + [{"ID": "36", "MapName_lang": "Deadmines"}, {"ID": "3052", "MapName_lang": "Barrow"}]
    + [{"ID": str(each), "MapName_lang": f"Map {each}"} for each in (249, 329, 3001)],
    "UiMap": [{"ID": "1423", "Name_lang": "Eastern Plaguelands"}, {"ID": "1419", "Name_lang": "Blasted Lands"}],
    "Faction": [{"ID": "2819", "Name_lang": "The Watchers"}],
    "DungeonEncounter": [{"ID": "3499", "Name_lang": "Ravasaur Hunters", "MapID": "3001"}],
}


def tables():
    return mock.patch.object(bis.db2, "load", lambda table, flavor=None, directory=None: TABLES[table])


class Tree:
    """Nodes as att_dump.lua prints them: add(kind, id, parent=, **fields) -> its index."""

    def __init__(self):
        self.nodes = []

    def add(self, kind, ids, parent=0, **fields):
        ids = list(ids) if isinstance(ids, (list, tuple)) else [ids]
        self.nodes.append({"i": len(self.nodes) + 1, "p": parent, "k": kind, "id": ids, "f": fields})
        return len(self.nodes)


def read(tree, guide_items=()):
    with tables():
        places = bis.Places()
        sources = bis.Sources(places, set(guide_items))
        sources.read(tree.nodes)
    return sources, places


class CellsTest(unittest.TestCase):
    def test_an_items_two_versions_are_one_entry_and_a_pair(self):
        self.assertEqual(bis.cell_items("22267"), ([22267], []))
        self.assertEqual(bis.cell_items("{20220} / {20069}"), ([20220], [(20220, 20069)]))
        self.assertEqual(bis.cell_items("{20047} (Alliance) or {20163} (Horde)"), ([20047], [(20047, 20163)]))
        self.assertEqual(bis.cell_items("-"), ([], []))

    def test_a_set_piece_stands_without_its_token(self):
        self.assertEqual(bis.cell_items("{280977} ({279031})"), ([280977], []))

    def test_two_different_items_in_a_cell_are_both_listed(self):
        self.assertEqual(bis.cell_items("{278395} and {275982}"), ([278395, 275982], []))
        self.assertEqual(
            bis.cell_items("{12543} (Alliance) or {12545} (Horde), and {22339}"), ([12543, 22339], [(12543, 12545)])
        )

    def test_random_suffixes(self):
        for cell, note in (
            ("{10248} of Fiery Wrath", "of Fiery Wrath"),
            ("{15684} of Magic / or similar", "of Magic"),
            ("{10250} of Shadow Wrath / Random suffix: +40 Shadow Spell Power", "of Shadow Wrath"),
            ("{10250} / of Magic / of Shadow Wrath / random suffix", "of Magic or Shadow Wrath"),
            ("{15283} (of Healing)", "of Healing"),
            ("{10783} / (Champion, Monkey, Bear, Beast, Bandit, Stamina)", "of the Champion, Monkey or Bear"),
            ("{14153} / Bind on Pickup: crafter only", None),
            ("{278229} / Proc deals 3 times the damage vs Undead", None),
            ("22267", None),
        ):
            self.assertEqual(bis.cell_note(cell), note, cell)


class SourcesTest(unittest.TestCase):
    def test_a_boss_in_an_instances_wing(self):
        tree = Tree()
        top = tree.add("Category", "Instances")
        instance = tree.add("CreateInstance", 229, top)
        wing = tree.add("CreateCustomHeader", -354, instance)
        boss = tree.add("CreateNPC", 10363, wing)
        tree.add("CreateItemSource", (1, 100), boss, f=4)
        trash = tree.add("CreateCustomHeader", bis.TRASH, instance)
        tree.add("CreateItemSource", (1, 101), trash)
        sources, places = read(tree)
        self.assertEqual(list(sources.by_item[100]), [("drop", 1, 10363, None)])
        self.assertEqual(list(sources.by_item[101]), [("trash", 2, None)])
        self.assertEqual(places.list, [("Upper Blackrock Spire", 229), ("Blackrock Spire", 229)])

    def test_encounters_go_by_their_npc_and_the_clients_name_for_the_fight(self):
        tree = Tree()
        instance = tree.add("CreateInstance", 3001, tree.add("Category", "Instances"))
        fight = tree.add("CreateEncounter", 3499, instance, npcID=253214)
        tree.add("CreateItem", 100, fight)
        sources, _ = read(tree)
        self.assertEqual(list(sources.by_item[100]), [("drop", 1, 253214, None)])
        self.assertEqual(sources.npc_names[253214], "Ravasaur Hunters")

    def test_only_worn_items_of_uncommon_quality_unless_a_guide_has_them(self):
        tree = Tree()
        world = tree.add("CreateCustomHeader", bis.WORLD_DROPS, tree.add("Category", "WorldDrops"))
        for item in (100, 102, 103):  # a helmet, something not worn, a white chest
            tree.add("CreateItem", item, world)
        tree.add("CreateItem", 900, world, f=4)  # not in the tables: AllTheThings says cloth
        tree.add("CreateItem", 901, world, f=55)  # a consumable
        sources, _ = read(tree)
        self.assertEqual(sorted(sources.by_item), [100, 900])
        sources, _ = read(tree, {103})
        self.assertEqual(sorted(sources.by_item), [100, 103, 900])

    def test_quests_vendors_and_crafts(self):
        tree = Tree()
        zone = tree.add("CreateMap", 1423, tree.add("Category", "Zones"))
        quest = tree.add("CreateQuest", 5213, zone, r=2)
        tree.add("CreateItem", 101, quest)
        vendors = tree.add("CreateCustomHeader", -58, zone)
        npc = tree.add("CreateNPC", 254000, vendors)
        tree.add("CreateItem", 100, npc, minReputation=[2819, 42000])
        tailoring = tree.add("CreateProfession", 197, tree.add("Category", "Craftables"))
        tree.add("CreateItem", 900, tailoring, f=4)
        sources, _ = read(tree)
        self.assertEqual(list(sources.by_item[101]), [("quest", 5213, 1, "A")])
        self.assertEqual(list(sources.by_item[100]), [("vendor", 254000, 1, 2819, "Exalted", None)])
        self.assertEqual(list(sources.by_item[900]), [("craft", "Tailoring", None)])

    def test_marked_places_count_for_the_new_raids_and_the_guides_items_only(self):
        tree = Tree()
        top = tree.add("Category", "Instances")
        for number, instance in enumerate((2981, 63)):
            boss = tree.add("CreateNPC", 250000 + number, tree.add("CreateInstance", instance, top))
            tree.add("CreateItem", 800 + number, boss, f=4, u=1)
        sources, _ = read(tree)
        self.assertEqual([item for item, found in sources.by_item.items() if found], [800])
        sources, _ = read(tree, {801})
        self.assertEqual(sorted(item for item, found in sources.by_item.items() if found), [800, 801])

    def test_the_best_source_first(self):
        sources, _ = read(Tree())
        sources.by_item[1] = {("world", None): True, ("quest", 5, 1, None): True, ("drop", 1, 2, None): True}
        self.assertEqual([source[0] for source in sources.ordered(1)], ["drop", "quest", "world"])

    def test_a_raid_sets_piece_comes_from_its_token(self):
        with tables():
            sources = bis.Sources(bis.Places(), set())
            sources.correct()
        self.assertEqual(list(sources.by_item[280455]), [("token", 279031, None)])
        self.assertEqual(sources.by_item[279034], {("drop", 1, 259905, None): True})

    def test_corrections_put_a_chest_in_its_instance_and_a_creature_in_its_zone(self):
        with tables():
            places = bis.Places()
            sources = bis.Sources(places, set())
            sources.correct()
        (chest,) = sources.by_item[278408]  # the Dreambound Cache
        self.assertEqual(chest[0], "chest")
        self.assertEqual(places.list[chest[1] - 1][1], bis.HYJAL)
        (npc,) = sources.by_item[282027]  # Teremus the Devourer's
        self.assertEqual((npc[0], npc[2]), ("npc", bis.TEREMUS))
        self.assertEqual(places.list[npc[1] - 1], ("Blasted Lands", None))
        self.assertEqual(sources.by_item[279037], {("text", "Source not known", None): True}, "a token kept")

    def test_pairs_by_side(self):
        guides = mock.Mock(read={"mage/arcane": None}, options=lambda guide: ({}, [(1, 2), (4, 3), (5, 6)], {}))
        sources = mock.Mock(
            by_item={
                1: {("pvp", "H"): True},
                2: {("pvp", "A"): True},
                3: {("pvp", "A"): True},
                4: {("pvp", "H"): True},
            }
        )
        table, problems = bis.twin_table(guides, sources)
        self.assertEqual(table, {2: 1, 3: 4})
        self.assertEqual(len(problems), 1)  # 5 and 6: no one knows


class GuidesTest(unittest.TestCase):
    def setUp(self):
        self.guides = bis.Guides(bis.GUIDES.read_text(encoding="utf-8"))

    def test_every_guide_is_read_whole(self):
        self.assertEqual(sorted(self.guides.read), sorted(guide for _, guide, _ in bis.SPECS))
        for _, guide, _ in bis.SPECS:
            self.assertEqual(set(self.guides.read[guide]["sets"]), set(bis.SETS[guide]), guide)
            slots, _, _ = self.guides.options(guide)
            self.assertLessEqual({1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 13, 15, 16, 18}, set(slots), guide)
        self.assertEqual(self.guides.problems, [])

    def test_a_ranking_lists_an_item_once_in_the_guides_order(self):
        slots, _, notes = self.guides.options("mage/arcane")
        self.assertEqual(slots[1][:3], [(280455, "BiS"), (278280, "Great"), (278615, "Great")])
        self.assertEqual(len({item for item, _ in slots[13]}), len(slots[13]))
        self.assertIn((19812, "BiS vs Undead"), slots[13])
        self.assertEqual(self.guides.options("mage/fire")[2], {10248: "of Fiery Wrath"})

    def test_classics_ids_of_dungeon_set_upgrades_become_forevers(self):
        items = self.guides.items()
        self.assertEqual(items & set(bis.FOREVER_IDS), set())
        self.assertEqual(self.guides.read["rogue/combat"]["sets"]["~"][1], 226829)
        hunter, _, _ = self.guides.options("hunter/survival")
        self.assertEqual([item for item, _ in hunter[1]].count(226887), 1)

    def test_every_rank_the_guides_use_shows_briefly(self):
        for label in self.guides.labels:
            self.assertIn(label.strip(), bis.TAGS)
        for tag in bis.TAGS.values():
            self.assertLessEqual(len(tag), 22, tag)


class DataFileTest(unittest.TestCase):
    @unittest.skipUnless(bis.CATEGORIES.exists() and bis.CMANGOS.exists(), "no pinned inputs")
    def test_the_addons_data_is_up_to_date(self):
        text, problems, _ = bis.build()
        self.assertEqual(problems, [])
        self.assertEqual(bis.OUTPUT.read_text(encoding="utf-8"), text)

    def test_the_addons_data_holds_known_drops(self):
        text = bis.OUTPUT.read_text(encoding="utf-8")
        places = re.findall(r'^\t\{ "([^"]+)"(?:, (\d+))? \},$', text[text.index("Data.PLACES") :], re.M)
        hyjal = places.index(("Hyjal Summit", "2981")) + 1
        self.assertIsNotNone(re.search(rf'^\t"d {hyjal} 250077,(?:\d+,)*278229,', text, re.M), "Soulrip Staff")
        self.assertIsNotNone(re.search(r"^250077=Kathris the Haunted$", text, re.M))
        self.assertIn("[12543] = 12545,", text)


if __name__ == "__main__":
    unittest.main()
