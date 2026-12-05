import unittest
from types import SimpleNamespace

import emit


class NumberTest(unittest.TestCase):
    def test_number(self):
        self.assertEqual(emit.number(10), "10")
        self.assertEqual(emit.number(4.0), "4")
        self.assertEqual(emit.number(2.125), "2.12")
        self.assertEqual(emit.number(0.5), "0.5")


class RenderTest(unittest.TestCase):
    def test_sorted_prices_and_single_faction_items(self):
        model = SimpleNamespace(
            vendor_items={
                2604: {"price": 50, "factions": "AH"},
                2320: {"price": 10, "factions": "AH"},
                4470: {"price": 37.5, "factions": "A"},
            }
        )
        text = emit.render(model, "test inputs")
        self.assertIn("from test inputs. Do not edit.", text)
        self.assertIn("ns.VENDOR_PRICES = {\n\t[2320] = 10,\n\t[2604] = 50,\n\t[4470] = 37.5,\n}", text)
        self.assertIn('ns.VENDOR_FACTIONS = {\n\t[4470] = "A",\n}', text)
        self.assertEqual(text, emit.render(model, "test inputs"))


if __name__ == "__main__":
    unittest.main()
