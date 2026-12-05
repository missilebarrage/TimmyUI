#!/usr/bin/env python3
"""Writes TimmyUI/FlightPath/FlightData.lua from the game's own data: every flight point (its
English name, continent and faction, for the labels and the label editor) and the flight time
of every direct flight path (for departure announcements).

A path's time is its length (the game's waypoints, TaxiPathNode) at 30 yards a second; Mount
Hyjal's routes fly at 49. Against flights flown, that is within a second for almost every path.

Get the three tables as CSV for the game build from wago.tools, for example
  https://wago.tools/db2/TaxiPathNode/csv?build=1.60.1.71037
then run (from the repository root):
  scripts/flight-times.py 1.60.1.71037 TaxiNodes.csv TaxiPath.csv TaxiPathNode.csv \\
    > TimmyUI/FlightPath/FlightData.lua
"""
import collections
import csv
import math
import sys

SPEED = 30.0  # yards a second
FAST = {559, 3242}  # Mount Hyjal (Summit of Eternity, Tainted Foothills)
FAST_SPEED = 49.0
SKIP = ("Transport", "Quest Path", "zzOLD", "Generic")
FACTIONS = {1: "A", 2: "H", 3: "AH"}  # TaxiNodes flag bits: 1 Alliance, 2 Horde


def lua_string(text):
    return '"%s"' % text.replace("\\", "\\\\").replace('"', '\\"')


def main(build, nodes_csv, paths_csv, points_csv):
    nodes = {}
    for row in csv.DictReader(open(nodes_csv, encoding="utf-8")):
        flags = int(row["Flags"]) & 3
        if flags and not row["Name_lang"].startswith(SKIP):
            nodes[int(row["ID"])] = (row["Name_lang"], int(row["ContinentID"]), FACTIONS[flags])
    points = collections.defaultdict(list)
    for row in csv.DictReader(open(points_csv, encoding="utf-8")):
        points[row["PathID"]].append(
            (int(row["NodeIndex"]), int(row["ContinentID"]),
             float(row["Loc_0"]), float(row["Loc_1"]), float(row["Loc_2"])))
    times = {}
    for row in csv.DictReader(open(paths_csv, encoding="utf-8")):
        a, b = int(row["FromTaxiNode"]), int(row["ToTaxiNode"])
        path = sorted(points.get(row["ID"], []))
        if a == b or a not in nodes or b not in nodes or len(path) < 2:
            continue
        if len({p[1] for p in path}) > 1:
            continue  # crosses to another continent: not a flight
        length = sum(math.dist(path[i][2:], path[i - 1][2:]) for i in range(1, len(path)))
        speed = FAST_SPEED if {a, b} & FAST else SPEED
        times[(a, b)] = round(length / speed)
    out = [
        "local _, ns = ...",
        "",
        "-- Made by scripts/flight-times.py from the game data of build %s; do not edit by hand." % build,
        "",
        "-- Flight points by ID: English name, continent (0 Eastern Kingdoms, 1 Kalimdor), faction",
        "-- (A Alliance, H Horde, AH both).",
        "ns.FLIGHT_POINTS = {",
    ]
    for node, (name, continent, faction) in sorted(nodes.items()):
        out.append('\t[%d] = { %s, %d, "%s" },' % (node, lua_string(name), continent, faction))
    out += [
        "}",
        "",
        "-- Flight times (seconds) between neighbouring flight points, by flight point ID",
        '-- ("from:to"): the length of the game\'s own flight path at 30 yards a second (Mount',
        "-- Hyjal's routes: 49).",
        "ns.FLIGHT_TIMES = {",
    ]
    for (a, b), seconds in sorted(times.items()):
        out.append('\t["%d:%d"] = %d,' % (a, b, seconds))
    out.append("}")
    sys.stdout.write("\n".join(out) + "\n")


if __name__ == "__main__":
    if len(sys.argv) != 5:
        sys.exit(__doc__)
    main(*sys.argv[1:])
