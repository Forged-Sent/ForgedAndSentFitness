"""The open questions of one checkout, as the Atlas derives them. Read-only.

Python 3.11+, stdlib only. Used by the site builder and by the answer scripts,
so the page a colleague answers from and the check his answer gets agree.
"""
from __future__ import annotations

import argparse
import json
import runpy
from pathlib import Path

TOOLING = Path(__file__).resolve().parents[1]
MODEL = "docs/architecture/explorer/model.json"
EMPTY = {"questions": [], "decided": [], "needsUpdate": {}, "screens": [], "contracts": {},
         # Needed now, Next or Later: the builds and the rule (tooling/decide/priority.py).
         "priority": {"builds": [], "next": None, "after": None, "rule": ""}}


def load(root: Path) -> dict:
    """Questions, decided records and files still to update. Empty where there is no Atlas."""
    model_path = root / MODEL
    if not model_path.is_file():
        return dict(EMPTY)
    model = json.loads(model_path.read_text(encoding="utf-8"))
    source = model.get("pageFlowSource")
    if not source or not (root / source).is_file():
        return dict(EMPTY)
    explorer = runpy.run_path(str(TOOLING / "architecture/build_explorer.py"))
    builder = runpy.run_path(str(TOOLING / "architecture/page_flow.py"))["build_page_flow"]
    known = set(explorer["tracked"](root))
    raw = json.loads((root / source).read_text(encoding="utf-8"))
    # Not strict: evidence that drifted elsewhere must not hide the questions.
    flow = builder(root, known, model, raw, strict=False)
    return {key: flow[key] for key in EMPTY}


def by_id(data: dict) -> dict[str, dict]:
    """Each open question under its id, and under the id it had before it had a record."""
    found = {question["id"]: question for question in data["questions"]}
    for question in data["questions"]:
        for alias in question.get("aliases", []):
            found.setdefault(alias, question)
    return found


def decided_ids(data: dict) -> set[str]:
    return {name for record in data["decided"] for name in [record["id"], *record.get("aliases", [])]}


def needs_update(data: dict, only: str = "") -> list[str]:
    """One line per file a decided record has not named yet. Empty when nothing is left."""
    return [f"{record['id']}: {entry['path']} ({entry['label']})"
            for record in data["decided"] if not only or record["id"] == only
            for entry in record["needsUpdate"]]


def main(argv: list[str] | None = None) -> int:
    """A report, for prompt P18. It reads this checkout and never fails for what it finds."""
    parser = argparse.ArgumentParser(description="What the Atlas derives from the decision records of this checkout.")
    parser.add_argument("--needs-update", nargs="?", const="", default=None, metavar="RECORD_ID",
                        help="list the files each decided record has not named in its updated field; with an id, for that record only")
    args = parser.parse_args(argv)
    if args.needs_update is None:
        parser.print_help()
        return 2
    lines = needs_update(load(TOOLING.parent), args.needs_update)
    print("\n".join(lines) if lines else "Nothing is marked Needs update" + (f" for {args.needs_update}." if args.needs_update else "."))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
