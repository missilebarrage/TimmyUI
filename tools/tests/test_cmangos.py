import gzip
import tempfile
import unittest
from pathlib import Path

import cmangos

DUMP = """-- MySQL dump
CREATE TABLE `npc_vendor` (
  `entry` mediumint(8) unsigned NOT NULL DEFAULT '0',
  `item` mediumint(8) unsigned NOT NULL DEFAULT '0',
  `maxcount` tinyint(3) unsigned NOT NULL DEFAULT '0',
  `incrtime` int(10) unsigned NOT NULL DEFAULT '0',
  `slot` tinyint(3) NOT NULL DEFAULT '0',
  `condition_id` mediumint(8) unsigned NOT NULL DEFAULT '0',
  `comments` text,
  PRIMARY KEY (`entry`,`item`)
) ENGINE=MyISAM;
INSERT INTO `npc_vendor` VALUES (843,5771,1,9000,0,0,'Pattern: Red Linen Bag'),(843,2320,0,0,1,0,NULL);
CREATE TABLE `creature_template` (
  `Entry` mediumint(8) unsigned NOT NULL,
  `Name` char(100) NOT NULL DEFAULT '',
  `SubName` char(100) DEFAULT NULL,
  PRIMARY KEY (`Entry`)
) ENGINE=MyISAM;
INSERT INTO `creature_template` VALUES (843,'Gina MacGregor','Trade Supplies'),(1,'O\\'Reilly \\\\ Sons','It''s fine');
"""


class ParseValuesTest(unittest.TestCase):
    def test_numbers_strings_and_null(self):
        rows = list(cmangos.parse_values("(1,-2,3.5,'a,b',NULL),(4,0,0,'x)',NULL);", 0))
        self.assertEqual(rows, [[1, -2, 3.5, "a,b", None], [4, 0, 0, "x)", None]])

    def test_escapes(self):
        rows = list(cmangos.parse_values("('it\\'s','a''b','c\\\\d','e\\nf');", 0))
        self.assertEqual(rows, [["it's", "a'b", "c\\d", "e\nf"]])


class ParseDumpTest(unittest.TestCase):
    def test_selected_columns_by_name(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "dump.sql.gz"
            with gzip.open(path, "wt", encoding="utf-8") as handle:
                handle.write(DUMP)
            tables = cmangos.parse_dump(
                path, {"npc_vendor": ["entry", "item", "maxcount"], "creature_template": ["Entry", "Name", "SubName"]}
            )
        self.assertEqual(
            tables["npc_vendor"],
            [{"entry": 843, "item": 5771, "maxcount": 1}, {"entry": 843, "item": 2320, "maxcount": 0}],
        )
        self.assertEqual(tables["creature_template"][1], {"Entry": 1, "Name": "O'Reilly \\ Sons", "SubName": "It's fine"})

    def test_missing_column_is_an_error(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "dump.sql.gz"
            with gzip.open(path, "wt", encoding="utf-8") as handle:
                handle.write(DUMP)
            with self.assertRaises(ValueError):
                cmangos.parse_dump(path, {"npc_vendor": ["entry", "nonexistent"]})


if __name__ == "__main__":
    unittest.main()
