"""Builds TimmyUI/Professions/Data/Vendors.lua from the pinned inputs and writes docs/professions/DATA_REPORT.md.

Usage: python3 -I tools/build.py [--professions 197,171] [--refresh] [--no-gates]
(every profession with recipes by default)

Steps: fetch (verify hashes), model (which reagents vendors sell, at what price), emit (Lua),
crosscheck (consistency and an independent source; gates fail the build), report.
"""

import json
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))  # -I leaves the script's own folder off the path

import crosscheck  # noqa: E402
import emit  # noqa: E402
import fetch  # noqa: E402
import model  # noqa: E402
import report  # noqa: E402

def parse_args(argv):
    options = {"professions": None, "refresh": False, "gates": True}
    index = 0
    while index < len(argv):
        argument = argv[index]
        if argument == "--professions":
            index += 1
            options["professions"] = [int(value) for value in argv[index].split(",") if value]
        elif argument == "--refresh":
            options["refresh"] = True
        elif argument == "--no-gates":
            options["gates"] = False
        else:
            raise SystemExit(f"unknown argument: {argument}")
        index += 1
    return options


def inputs_label():
    inputs = json.loads((TOOLS / "inputs.json").read_text(encoding="utf-8"))
    builds = inputs["wago"]["builds"]
    github = inputs["github"]
    return (
        f"DB2 {builds['forever']['build']}, "
        f"AllTheThings {github['att']['commit'][:8]}, cMaNGOS {github['cmangos']['commit'][:8]}"
    )


def main(argv):
    options = parse_args(argv)
    fetch.fetch(refresh=options["refresh"], log=lambda message: print(message, file=sys.stderr))
    built = model.Model(options["professions"] or model.all_professions()).build()
    output = emit.write(built, inputs_label())
    checks = crosscheck.run(built)
    report.write(built, checks, output, inputs_label())
    failed = [gate for gate in checks["gates"] if not gate["passed"]]
    for gate in checks["gates"]:
        status = "PASS" if gate["passed"] else "FAIL"
        print(f"{status}  {gate['name']}: {gate['value']} (threshold {gate['threshold']})")
    if failed and options["gates"]:
        raise SystemExit(f"{len(failed)} gate(s) failed; see docs/professions/DATA_REPORT.md")


if __name__ == "__main__":
    main(sys.argv[1:])
