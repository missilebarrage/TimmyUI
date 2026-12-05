import re
import unittest

import item_index


def row(item, name, bonding="0"):
    return {"ID": str(item), "Display_lang": name, "Bonding": bonding}


class TradeableTest(unittest.TestCase):
    def test_keeps_items_that_can_be_traded_by_id(self):
        rows = [
            row(14047, "Runecloth"),
            row(2589, "Linen Cloth"),
            row(13468, "Black Lotus", "2"),  # bind on equip still trades until equipped
            row(18608, "Benediction", "1"),  # bind on pickup
            row(5060, "Thieves' Tools", "4"),  # quest
        ]
        self.assertEqual(
            item_index.tradeable(rows), [(2589, "Linen Cloth"), (13468, "Black Lotus"), (14047, "Runecloth")]
        )

    def test_leaves_out_test_deprecated_and_placeholder_items(self):
        rows = [
            row(1, "Deprecated Elemental Resistance Potion"),
            row(2, "Test Bow"),
            row(3, "[PH] Placeholder Sword"),
            row(4, "Monster - Sword, Long"),
            row(5, "OLD Ruby Necklace"),
            row(6, ""),
            row(7, "Contest Winner's Tabard"),  # "Test" only as a word
        ]
        self.assertEqual(item_index.tradeable(rows), [(7, "Contest Winner's Tabard")])

    def test_renders_one_line_per_item_in_a_long_string(self):
        text = item_index.render([(2589, "Linen Cloth"), (2996, "Bolt of Linen Cloth")], "1.60.1.71091")
        lines = "2589\tLinen Cloth\n2996\tBolt of Linen Cloth\n"
        self.assertIn("timmyUI.Craft.ITEM_INDEX = [==[\n" + lines + "]==]\n", text)
        self.assertIn("build 1.60.1.71091", text)


class IndexFileTest(unittest.TestCase):
    @unittest.skipUnless((item_index.ROOT / ".cache/inputs/wago/buffs/ItemSparse.csv").exists(), "no game tables")
    def test_the_addons_index_is_up_to_date(self):
        items = item_index.tradeable(item_index.db2.load("ItemSparse", item_index.FLAVOR))
        expected = item_index.render(items, item_index.build_label())
        self.assertEqual(item_index.OUTPUT.read_text(encoding="utf-8"), expected)

    def test_the_addons_index_holds_well_known_trade_goods(self):
        text = item_index.OUTPUT.read_text(encoding="utf-8")
        known = ((2589, "Linen Cloth"), (14047, "Runecloth"), (13468, "Black Lotus"), (12360, "Arcanite Bar"))
        for item, name in known:
            self.assertIsNotNone(re.search(rf"^{item}\t{re.escape(name)}$", text, re.M), name)


if __name__ == "__main__":
    unittest.main()
