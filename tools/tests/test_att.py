import unittest

import att


def node(index, parent, kind, ids, fields=None):
    return {"i": index, "p": parent, "k": kind, "id": ids, "f": fields or {}}


NODES = [
    node(1, 0, "Category", ["Zones"]),
    node(2, 1, "CreateMap", [1436]),
    node(3, 2, "CreateCustomHeader", [-58]),  # Vendors
    node(4, 3, "CreateNPC", [843], {"r": 2}),
    node(5, 4, "CreateItem", [2320], {"cost": 10}),
    node(6, 4, "CreateItem", [2604], {"cost": [["c", 3402, 45]]}),
    node(7, 4, "CreateItem", [5771], {"cost": 500, "isLimited": 1}),
    node(8, 4, "CreateItem", [7001], {"cost": 20, "u": 2}),
    node(9, 2, "CreateCustomHeader", [-63]),  # Zone drops
    node(10, 9, "CreateNPC", [519]),
    node(11, 10, "CreateItem", [1234]),
    node(12, 2, "CreateCustomHeader", [-574]),  # Holidays
    node(13, 12, "CreateNPC", [13445], {"r": 1}),
    node(14, 13, "CreateItem", [17196], {"cost": 50}),
    node(15, 2, "CreateQuest", [999]),
    node(16, 15, "CreateItem", [4321]),
]


class ExtractTest(unittest.TestCase):
    def setUp(self):
        self.facts = att.extract([dict(item, f=dict(item["f"])) for item in NODES])

    def offers(self, item):
        return [(npc, offer) for listed, npc, offer in self.facts["item_vendor"] if listed == item]

    def test_vendor_offers_keep_cost_kind_and_stock(self):
        self.assertEqual(self.offers(2320), [(843, {"limited": False, "cost": "gold:10", "seasonal": False})])
        self.assertEqual(self.offers(2604), [(843, {"limited": False, "cost": "other", "seasonal": False})])
        self.assertEqual(self.offers(5771), [(843, {"limited": True, "cost": "gold:500", "seasonal": False})])

    def test_holiday_vendors_are_seasonal(self):
        self.assertEqual(self.offers(17196), [(13445, {"limited": False, "cost": "gold:50", "seasonal": True})])

    def test_drops_and_quest_rewards_are_not_offers(self):
        self.assertEqual(self.offers(1234), [])
        self.assertEqual(self.offers(4321), [])

    def test_npc_factions(self):
        self.assertEqual(self.facts["npc_faction"], {843: "A", 13445: "H"})

    def test_unobtainable_items_are_marked_removed(self):
        self.assertIn(7001, self.facts["removed"])
        self.assertEqual(self.offers(7001), [])


if __name__ == "__main__":
    unittest.main()
