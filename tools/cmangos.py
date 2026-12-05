"""Reads tables out of the cMaNGOS classic-db MySQL dump (Full_DB/*.sql.gz).

The dump has one CREATE TABLE per table (giving the column order) and extended INSERT
statements ("INSERT INTO `t` VALUES (...),(...);"). parse_dump streams the file and returns
the requested tables as lists of dicts holding the requested columns. Results are cached
as JSON next to the other pipeline caches, keyed by the dump's hash.
"""

import gzip
import hashlib
import json
import re
from pathlib import Path

CREATE = re.compile(r"CREATE TABLE `(\w+)`")
COLUMN = re.compile(r"\s+`(\w+)`\s")
INSERT = re.compile(r"INSERT INTO `(\w+)`(?:\s*\(([^)]*)\))?\s+VALUES\s*")

# The tables and columns the pipeline uses.
WANTED = {
    "creature_template": ["Entry", "Name", "SubName", "Faction", "VendorTemplateId"],
    "creature": ["guid", "id"],
    "creature_spawn_entry": ["guid", "entry"],
    "npc_vendor": ["entry", "item", "maxcount"],
    "npc_vendor_template": ["entry", "item", "maxcount"],
    "game_event_creature": ["guid", "event"],
}


def parse_values(text, start):
    """Parses "(...),(...);" starting at text[start]; yields each tuple as a list.

    Values are int, float, str (with MySQL backslash escapes decoded) or None (NULL).
    """
    length = len(text)
    position = start
    escapes = {"n": "\n", "r": "\r", "t": "\t", "0": "\0", "Z": "\x1a"}
    while position < length:
        char = text[position]
        if char == "(":
            row = []
            position += 1
            while True:
                char = text[position]
                if char == "'":
                    position += 1
                    parts = []
                    while True:
                        char = text[position]
                        if char == "\\":
                            following = text[position + 1]
                            parts.append(escapes.get(following, following))
                            position += 2
                        elif char == "'":
                            if text[position + 1 : position + 2] == "'":
                                parts.append("'")
                                position += 2
                            else:
                                position += 1
                                break
                        else:
                            parts.append(char)
                            position += 1
                    row.append("".join(parts))
                else:
                    end = position
                    while text[end] not in ",)":
                        end += 1
                    token = text[position:end].strip()
                    if token == "NULL":
                        row.append(None)
                    elif re.fullmatch(r"-?\d+", token):
                        row.append(int(token))
                    else:
                        row.append(float(token))
                    position = end
                char = text[position]
                if char == ",":
                    position += 1
                    continue
                if char == ")":
                    position += 1
                    break
                raise ValueError(f"unexpected {char!r} at {position}")
            yield row
        elif char in ",\n\r\t ":
            position += 1
        elif char == ";":
            return
        else:
            raise ValueError(f"unexpected {char!r} at {position}")


def parse_dump(path, wanted=None):
    """Returns {table: [row dict, ...]} for the wanted tables ({table: [columns]})."""
    wanted = wanted or WANTED
    columns = {}
    tables = {name: [] for name in wanted}
    current = None
    opener = gzip.open if str(path).endswith(".gz") else open
    with opener(path, "rt", encoding="utf-8", errors="replace") as handle:
        for line in handle:
            match = CREATE.match(line)
            if match:
                current = match.group(1)
                columns[current] = []
                continue
            if current is not None:
                column = COLUMN.match(line)
                if column:
                    columns[current].append(column.group(1))
                    continue
                if line.startswith(")"):
                    current = None
                continue
            match = INSERT.match(line)
            if not match:
                continue
            table = match.group(1)
            if table not in wanted:
                continue
            names = columns.get(table, [])
            if match.group(2):
                names = [name.strip(" `") for name in match.group(2).split(",")]
            indexes = [(column, names.index(column)) for column in wanted[table] if column in names]
            missing = [column for column in wanted[table] if column not in names]
            if missing:
                raise ValueError(f"{table}: columns missing from the dump: {missing}")
            for row in parse_values(line, match.end()):
                tables[table].append({column: row[index] for column, index in indexes})
    return tables


def load(path, cache_dir):
    """parse_dump with a JSON cache keyed by the dump's sha256 and the wanted columns."""
    digest = hashlib.sha256(Path(path).read_bytes()).hexdigest()
    spec = hashlib.sha256(json.dumps(WANTED, sort_keys=True).encode()).hexdigest()[:12]
    cache = Path(cache_dir) / f"cmangos-{digest[:16]}-{spec}.json"
    if cache.exists():
        return json.loads(cache.read_text(encoding="utf-8"))
    tables = parse_dump(path)
    cache.parent.mkdir(parents=True, exist_ok=True)
    cache.write_text(json.dumps(tables), encoding="utf-8")
    return tables
