"""Short codes for open questions: "S4a-W2", "Profile-Q1". A code never changes once shown.

A record keeps its code in the optional front-matter field ``code``. This
script fills that field for every open record that lacks one:

    python tooling/decide/codes.py --write     # fill `code` in the open records of this checkout
    python tooling/decide/codes.py             # list the open records that have no code yet

Until a record has one, the site shows the code this script would give it, and
lists the record under "Needs attention". A missing code never fails a check.

How a code is made:

* A record whose id already carries a build and a lettered number keeps it:
  ``2026-11-30-s4a-w2-...`` is ``S4a-W2``.
* Every other record is ``<contract short name>-Q<n>``. The contract is the
  first feature contract its ``affects`` names; the short name is the one in
  ``SHORT_NAMES``, or for a contract not listed there the first word of its
  folder. A record that names no contract is ``Process-Q<n>``, or the ADR it
  names. ``n`` is one more than the highest number that short name has ever
  been given, so adding a record renumbers nothing.
* A code is unique. If two records come to carry the same one (two pull
  requests filling codes at the same time), the older record keeps it, the
  other is shown with a new code, and both are listed under "Needs attention".
* Only a stored code is fixed. Until a record stores its code, the site shows
  the code it would be given marked "(provisional)": a record that lands
  later with an earlier date can still take that number.

Python 3.11+, stdlib only.
"""
from __future__ import annotations

import argparse
import re
import runpy
from pathlib import Path, PurePosixPath

_records = runpy.run_path(str(Path(__file__).with_name("records.py")))
split, read_record = _records["split"], _records["read"]

ROOT = Path(__file__).resolve().parents[2]
DECISIONS = "docs/decisions"
NOT_RECORDS = {"README.md", "TEMPLATE.md"}
FIELD = "code"
CODE = re.compile(r"[A-Z][A-Za-z0-9]*(?:-[A-Za-z0-9]+)*-[A-Z][0-9]{1,4}\Z")
LETTERED = re.compile(r"\d{4}-\d{2}-\d{2}-(s\d+[a-z]?)-([a-z])(\d{1,3})-")
NUMBERED = re.compile(r"(?P<prefix>.+)-Q(?P<n>[0-9]{1,4})\Z")
# Codes were first shown on this day. A record closed before it never showed one, so it keeps no place.
CODES_FROM = "2026-12-07"
# The name a code gives each contract: one word a man would say for that part of the app.
# A contract not listed here is named by the first word of its folder.
SHORT_NAMES = {
    "FNS-002": "Today", "FNS-003": "Journal", "FNS-004": "Workout", "FNS-005": "S4a", "FNS-006": "S4b",
    "FNS-007": "Plan", "FNS-008": "Check-in", "FNS-009": "Timer", "FNS-010": "Help", "FNS-011": "Fuel",
    "FNS-012": "Rally", "FNS-013": "Challenges", "FNS-014": "Profile", "FNS-015": "Settings",
    "FNS-020": "Exercise", "FNS-021": "Steps",
}


def short_name(contract: str, contracts: dict[str, str]) -> str:
    """The short name of a contract id, from SHORT_NAMES or its folder (FNS-030 in docs/features/rest-day -> Rest)."""
    if contract in SHORT_NAMES:
        return SHORT_NAMES[contract]
    folder = PurePosixPath(contracts.get(contract, "")).parent.name
    word = re.split(r"[^A-Za-z0-9]+", folder)[0] if folder else ""
    return word[:1].upper() + word[1:] if word else contract


def prefix(record: dict, contracts: dict[str, str]) -> str:
    """What a numbered code starts with, for this record."""
    for name in record["affects"]:
        if re.fullmatch(r"FNS-\d{3,}", name):
            return short_name(name, contracts)
    for name in record["affects"]:
        if re.fullmatch(r"ADR-\d{4}", name):
            return name
    return "Process"


def assign(records: list[dict], contracts: dict[str, str]) -> dict[str, dict]:
    """A code for each open record: {id: {"code", "stored", "problem"}}.

    `records` are read records (records.py) carrying "id", "status", "affects" and "code" (the
    stored field, or ""). Codes stored on any record, open or not, are kept and never reused.
    """
    result: dict[str, dict] = {}
    taken: dict[str, str] = {}
    highest: dict[str, int] = {}

    def note(code: str) -> None:
        match = NUMBERED.fullmatch(code)
        if match:
            highest[match["prefix"]] = max(highest.get(match["prefix"], 0), int(match["n"]))

    clashes = []
    for record in sorted(records, key=lambda r: r["id"]):
        code = record.get("code", "")
        if not code:
            continue
        note(code)
        if not CODE.fullmatch(code):
            if record["status"] == "open":
                result[record["id"]] = {"code": "", "stored": False, "problem": f"its code {code!r} is not a code"}
            continue
        if code in taken:
            clashes.append((record, taken[code]))
            continue
        taken[code] = record["id"]
        if record["status"] == "open":
            result[record["id"]] = {"code": code, "stored": True, "problem": ""}
    for record, owner in clashes:
        if record["status"] == "open":
            result[record["id"]] = {"code": "", "stored": False,
                                    "problem": f"its code {record['code']} is also {owner}'s"}
        if owner in result:
            # The older record keeps the code, and is listed too, so both files are looked at.
            result[owner]["problem"] = f"its code {record['code']} is also stored by {record['id']}"
    # Records with no usable code, oldest first, so a new record never moves an older one. A record
    # that closed before its code was stored keeps its place in the count, so closing it moves no
    # other question's code; only open records are given one to show.
    for record in sorted(records, key=lambda r: r["id"]):
        # The practice question is counted nowhere and spends no number.
        if record.get("practice") or result.get(record["id"], {}).get("code") or taken.get(record.get("code")) == record["id"]:
            continue
        if record["status"] != "open" and record.get("decidedOn", "") < CODES_FROM:
            continue
        code = ""
        lettered = LETTERED.match(record["id"])
        if lettered:
            build, letter, number = lettered.groups()
            candidate = f"{build[0].upper()}{build[1:]}-{letter.upper()}{int(number)}"
            if candidate not in taken:
                code = candidate
        if not code:
            start = prefix(record, contracts)
            highest[start] = highest.get(start, 0) + 1
            code = f"{start}-Q{highest[start]}"
            while code in taken:
                highest[start] += 1
                code = f"{start}-Q{highest[start]}"
        taken[code] = record["id"]
        if record["status"] != "open":
            continue
        previous = result.get(record["id"], {})
        result[record["id"]] = {"code": code, "stored": False,
                                "problem": previous.get("problem") or "it has no code yet"}
    return result


def contract_paths(root: Path) -> dict[str, str]:
    """Each feature contract id and the path of its file, from the contracts' front matter."""
    found = {}
    for path in sorted((root / "docs/features").glob("*/*.md")):
        fields, _ = split(path.read_text(encoding="utf-8"))
        ident = fields.get("feature_id", "")
        if re.fullmatch(r"FNS-\d{3,}", ident) and ident not in found:
            found[ident] = path.relative_to(root).as_posix()
    return found


def load(root: Path) -> list[dict]:
    """Every record in the checkout, read, with its stored code."""
    out = []
    folder = root / DECISIONS
    for path in sorted(folder.glob("*.md")) if folder.is_dir() else []:
        if path.name in NOT_RECORDS:
            continue
        text = path.read_text(encoding="utf-8")
        record = read_record(text, f"{DECISIONS}/{path.name}")
        if record:
            fields, _ = split(text)
            out.append({**record, "code": fields.get(FIELD, ""), "file": path})
    return out


def set_code(text: str, code: str) -> str:
    """The record with `code: <code>` as the last line of its front matter. Nothing else changes."""
    newline = "\r\n" if "\r\n" in text else "\n"
    body = text.replace("\r\n", "\n")
    if not body.startswith("---\n") or "\n---\n" not in body[4:]:
        raise ValueError("the record has no front matter")
    end = body.index("\n---\n", 4)
    if re.search(r"(?m)^code:", body[:end]):
        raise ValueError("the record already has a code")
    body = body[:end] + f"\n{FIELD}: {code}" + body[end:]
    return body.replace("\n", newline)


def fill(root: Path) -> list[tuple[str, str]]:
    """Write a code into every open record of this checkout that has none. Returns (path, code)."""
    records = load(root)
    codes = assign(records, contract_paths(root))
    written = []
    for record in records:
        entry = codes.get(record["id"])
        if record["status"] != "open" or not entry or entry["stored"] or not entry["code"] or record["code"]:
            continue
        record["file"].write_bytes(set_code(record["file"].read_bytes().decode("utf-8"), entry["code"]).encode("utf-8"))
        written.append((record["path"], entry["code"]))
    return written


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Short codes for the open decision records.")
    parser.add_argument("--write", action="store_true", help="fill the code field of every open record that lacks one")
    args = parser.parse_args(argv)
    if args.write:
        written = fill(ROOT)
        for path, code in written:
            print(f"{code}  {path}")
        print(f"{len(written)} record{'' if len(written) == 1 else 's'} given a code.")
        return 0
    records = load(ROOT)
    codes = assign(records, contract_paths(ROOT))
    missing = [(r["path"], codes[r["id"]]) for r in records if r["id"] in codes and not codes[r["id"]]["stored"]]
    for path, entry in missing:
        print(f"{entry['code'] or '(none)'}  {path}: {entry['problem']}")
    print(f"{len(missing)} open record{'' if len(missing) == 1 else 's'} without a stored code."
          + (" Run: python tooling/decide/codes.py --write" if missing else ""))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
