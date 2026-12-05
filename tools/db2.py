"""Loads the pinned DB2 CSV exports (wago.tools) from the input cache."""

import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / ".cache" / "inputs" / "wago"

_tables = {}


def load(table, flavor="forever", directory=None):
    """Rows of a DB2 table as a list of dicts (values are strings)."""
    key = (table, flavor, str(directory))
    if key not in _tables:
        path = Path(directory or CACHE / flavor) / f"{table}.csv"
        with open(path, newline="", encoding="utf-8") as handle:
            _tables[key] = list(csv.DictReader(handle))
    return _tables[key]


def by_id(table, flavor="forever", key="ID", directory=None):
    """Rows keyed by an integer column (ID by default)."""
    return {int(row[key]): row for row in load(table, flavor, directory)}


def num(value, default=0):
    """A DB2 cell as int (or float when it has a fraction); empty cells give default."""
    if value is None or value == "":
        return default
    try:
        return int(value)
    except ValueError:
        number = float(value)
        return int(number) if number.is_integer() else number


def clear():
    _tables.clear()
