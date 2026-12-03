"""The open questions of one checkout, as the Atlas derives them. Read-only.

Python 3.11+, stdlib only. Used by the site builder and by the answer scripts,
so the page a colleague answers from and the check his answer gets agree.
"""
from __future__ import annotations

import json
import runpy
from pathlib import Path

TOOLING = Path(__file__).resolve().parents[1]
MODEL = "docs/architecture/explorer/model.json"
EMPTY = {"questions": [], "decided": [], "needsUpdate": {}, "screens": [], "contracts": {}}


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
