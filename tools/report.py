"""Writes docs/professions/DATA_REPORT.md (what the build decided and how the sources agree) and
docs/data_summary.json (numbers compared with the previous build)."""

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPORT = ROOT / "docs" / "professions" / "DATA_REPORT.md"
SUMMARY = ROOT / "docs" / "data_summary.json"

SOURCE_NAMES = {"c": "cMaNGOS", "a": "ATT", "r": "override"}


def table(headers, rows):
    lines = ["| " + " | ".join(headers) + " |", "|" + "---|" * len(headers)]
    for row in rows:
        lines.append("| " + " | ".join(str(cell) for cell in row) + " |")
    return lines


def write(model, checks, output, inputs_label):
    previous = json.loads(SUMMARY.read_text(encoding="utf-8")) if SUMMARY.exists() else {}
    lines = ["# Grey Tools professions data report", "", f"Inputs: {inputs_label}.", ""]
    names = ", ".join(model.profession_name(profession) for profession in model.professions)
    lines += [f"Professions: {names}.", ""]

    lines += ["## Gates", ""]
    lines += table(
        ["Check", "Value", "Threshold", "Result"],
        [(g["name"], g["value"], g["threshold"], "PASS" if g["passed"] else "FAIL") for g in checks["gates"]],
    )
    for g in checks["gates"]:
        if not g["passed"] and g["detail"]:
            lines += ["", f"Details for **{g['name']}**: {g['detail']}"]
    lines.append("")

    lines += ["## Vendor-sold reagents", ""]
    lines += [
        f"{len(model.reagents)} reagents in the covered professions' recipes; "
        f"{len(model.vendor_items)} are sold by vendors without a stock limit, for gold.",
        "",
    ]
    rows = []
    for item, record in sorted(model.vendor_items.items()):
        listings = model.vendors.get(item, {})
        counts = {source: 0 for source in SOURCE_NAMES}
        for listing in listings.values():
            counts[listing["source"]] += 1
        rows.append(
            (
                item,
                model.item_name(item),
                f"{record['price']:g}",
                record["factions"],
                ", ".join(SOURCE_NAMES[source] for source in record["sources"]),
                counts["c"],
                counts["a"],
            )
        )
    lines += table(["Item", "Name", "Copper", "Factions", "Decided by", "cMaNGOS vendors", "ATT vendors"], rows)
    lines.append("")
    if model.unpriced:
        lines += [f"Vendor-sold but priced 0 in DB2 (not shipped): {model.unpriced}", ""]

    lines += ["## Cross-checks", ""]
    questie = checks["questie"]

    def why_not(item):
        rows = [row for row in model.cm["npc_vendor"] + model.cm["npc_vendor_template"] if row["item"] == item]
        if rows and all((row["maxcount"] or 0) > 0 for row in rows):
            return " (limited stock in cMaNGOS)"
        listed = [npc for npc in model.vendors.get(item, {})]
        if not listed and rows:
            return " (holiday vendors only in cMaNGOS)"
        return ""

    lines += [
        f"QuestieDB (Forever item data) agrees on {questie['agree']} vendor-sold reagents.",
        "",
        f"Vendor-sold per QuestieDB only ({len(questie['only_questie'])}; QuestieDB doesn't mark limited stock): "
        + (", ".join(f"{item} {model.item_name(item)}{why_not(item)}" for item in questie["only_questie"]) or "none"),
        "",
        f"Vendor-sold per our sources only ({len(questie['only_ours'])}): "
        + (", ".join(f"{item} {model.item_name(item)}" for item in questie["only_ours"]) or "none"),
        "",
    ]
    differences = checks["att_prices"]
    lines += [
        f"ATT prices more than 25% away from DB2's ({len(differences)}): "
        + (", ".join(f"{item} at {npc}: {price} vs {unit:g}" for item, npc, price, unit in differences) or "none"),
        "",
    ]

    lines += ["## Overrides", ""]
    rules = sorted(model.rules.items())
    if rules:
        lines += table(
            ["Item", "Vendor-sold", "Reason", "Evidence"],
            [(item, rule.get("vendorSold"), rule.get("reason", ""), rule.get("evidence", "")) for item, rule in rules],
        )
    else:
        lines.append("None.")
    lines.append("")

    size = output.stat().st_size
    summary = {"reagents": len(model.reagents), "vendor_items": len(model.vendor_items), "bytes": size}
    lines += ["## Output", "", f"`{output.relative_to(ROOT).as_posix()}`: {size} bytes.", ""]
    changes = [
        f"- {key}: {previous[key]} -> {value}" for key, value in summary.items() if key in previous and previous[key] != value
    ]
    if changes:
        lines += ["## Changes since the previous report", ""] + changes + [""]

    REPORT.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    SUMMARY.write_text(json.dumps(summary, indent=2, sort_keys=True) + "\n", encoding="utf-8", newline="\n")
