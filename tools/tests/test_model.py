import unittest

import model


class FakeReaction:
    def __init__(self, reactions):
        self.reactions = reactions

    def of(self, template):
        return self.reactions.get(template)


def decide(vendors, items, rules=None, att_faction=None):
    """Runs Model.decide on hand-made sources: vendors {item: {npc: listing}}, items {item: (buy, stack)}."""
    built = model.Model.__new__(model.Model)
    built.professions = [197]
    built.reagents = {item: {197} for item in items}
    built.vendors = vendors
    built.rules = rules or {}
    built.att = {"npc_faction": att_faction or {}}
    built.creatures = {1: {"Faction": 12}, 2: {"Faction": 29}, 3: {"Faction": 35}}
    built.reaction = FakeReaction({12: "A", 29: "H", 35: "AH"})
    built.items = {item: {"BuyPrice": str(buy), "VendorStackCount": str(stack)} for item, (buy, stack) in items.items()}
    built.decide()
    return built


class DecideTest(unittest.TestCase):
    def test_unlimited_gold_vendors_set_the_unit_price_and_factions(self):
        built = decide({2320: {3: model.offer("c")}, 4470: {1: model.offer("c")}}, {2320: (10, 1), 4470: (75, 2)})
        self.assertEqual(built.vendor_items[2320], {"price": 10, "factions": "AH", "sources": "c"})
        self.assertEqual(built.vendor_items[4470], {"price": 37.5, "factions": "A", "sources": "c"})

    def test_limited_currency_and_holiday_listings_dont_count(self):
        vendors = {
            1: {3: model.offer("c", limited=True)},
            2: {3: model.offer("a", gold=False)},
            3: {3: model.offer("a", seasonal=True)},
        }
        built = decide(vendors, {1: (10, 1), 2: (10, 1), 3: (10, 1)})
        self.assertEqual(built.vendor_items, {})

    def test_att_factions_and_hostile_vendors(self):
        vendors = {5: {2: model.offer("c")}, 6: {9: model.offer("a", price=40)}, 7: {8: model.offer("c")}}
        built = decide(vendors, {5: (30, 1), 6: (40, 1), 7: (40, 1)}, att_faction={9: "A"})
        self.assertEqual(built.vendor_items[5]["factions"], "H")
        self.assertEqual(built.vendor_items[6], {"price": 40, "factions": "A", "sources": "a"})
        self.assertNotIn(7, built.vendor_items)  # unknown creature: no reaction, no vendor

    def test_overrides_decide(self):
        rules = {8: {"vendorSold": False}, 9: {"vendorSold": True, "factions": "H"}}
        built = decide({8: {3: model.offer("c")}}, {8: (10, 1), 9: (25, 1)}, rules=rules)
        self.assertNotIn(8, built.vendor_items)
        self.assertEqual(built.vendor_items[9], {"price": 25, "factions": "H", "sources": "r"})

    def test_vendor_items_priced_zero_are_reported_not_shipped(self):
        built = decide({10: {3: model.offer("c")}}, {10: (0, 1)})
        self.assertEqual(built.vendor_items, {})
        self.assertEqual(built.unpriced, [10])


class ProfessionsTest(unittest.TestCase):
    def test_every_profession_with_recipes_but_test_lines(self):
        def line(skill, name, parent=0):
            return {"ID": str(skill), "DisplayName_lang": name, "ParentSkillLineID": str(parent)}

        def ability(skill, child):
            return {"SkillLine": str(skill), "SkillupSkillLineID": str(child)}

        lines = {
            197: line(197, "Tailoring"),
            2948: line(2948, "Tailoring", parent=197),
            356: line(356, "Fishing"),
            2933: line(2933, "Test Profession [DNT]"),
            98: line(98, "Language: Common"),
        }
        abilities = [ability(197, 2948), ability(356, 2943), ability(2933, 2934), ability(98, 0)]
        self.assertEqual(model.all_professions(lines, abilities), [197, 356])


class ReactionTest(unittest.TestCase):
    def test_enemy_groups_and_friends(self):
        def row(template, enemy_group=0, enemies=(), friends=()):
            values = {"ID": str(template), "EnemyGroup": str(enemy_group)}
            for index in range(8):
                values[f"Enemies_{index}"] = str(enemies[index]) if index < len(enemies) else "0"
                values[f"Friend_{index}"] = str(friends[index]) if index < len(friends) else "0"
            return values

        reaction = model.Reaction([row(1), row(2, enemy_group=4), row(3, enemies=[469]), row(4, 6, friends=[469])])
        self.assertEqual(reaction.of(1), "AH")
        self.assertEqual(reaction.of(2), "A")
        self.assertEqual(reaction.of(3), "H")
        self.assertEqual(reaction.of(4), "A")
        self.assertIsNone(reaction.of(99))


if __name__ == "__main__":
    unittest.main()
