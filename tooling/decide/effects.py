"""What each question holds up, and what a decided answer still has to reach.

Called by ``tooling/architecture/page_flow.py`` once the inventory is validated.
It adds three things to the page-flow data, all derived, none curated:

* ``questions``: every question still open. One per open decision record, and
  one per open decision blocker that has no record yet.
* ``decided``: every decided record, with the contracts, board rows and prompts
  the Atlas ties to it, and which of those the record does not yet name in its
  ``updated`` field.
* ``needsUpdate``: those unnamed files, by path. Only records decided on or
  after ``TRACKED_FROM`` are tracked; a practice record never is.

A file still to update is drift: it is listed and never fails a build, in
either mode. A record whose ``updated`` field names a file or an id that does
not exist is a fault in the record and always fails.

Python 3.11+, stdlib only.
"""
from __future__ import annotations

import hashlib
import json
import re
import runpy
from pathlib import Path, PurePosixPath

_records = runpy.run_path(str(Path(__file__).with_name("records.py")))
read_record, plain, without_quoted = _records["read"], _records["plain"], _records["without_quoted"]
# How soon each answer is needed, and the short code each question is known by.
_priority = runpy.run_path(str(Path(__file__).with_name("priority.py")))
_codes = runpy.run_path(str(Path(__file__).with_name("codes.py")))

DECISIONS = re.compile(r"docs/decisions/\d{4}-\d{2}-\d{2}-[^/]+\.md\Z")
WORK = "docs/knowledge/WORK.md"
ATLAS_PREFIX = "atlas-"
# A prompt file written for one task is hand-written and can go out of date. The general
# templates (prepare a task, verify, record a decision, review) take the decision through
# the brief the Atlas builds for them, so they are never marked.
MARKED_PROMPT_KINDS = {"original", "blocked"}
# The maintainer's answer of 2026-12-03: only a record decided on or after the day of D4
# is tracked. The records decided before the mark existed were written alongside their
# contracts and name nothing in an ``updated`` field, so they are never marked.
TRACKED_FROM = "2026-12-02"
DETAIL_LIMIT = 1500
ANSWER_SHOWN = 600


def said(answer: str) -> str:
    """A record's answer as it is passed on to a page or a task brief.

    A note a person typed, which the record workflow quotes in the record, is not passed on:
    one line says it is there. An agent that applies a decision reads the record for it.
    """
    return plain(without_quoted(answer))


def brief_line(decision: dict, waiting: list[str]) -> str:
    """One decided answer as a task brief states it: the question, the answer, its record."""
    # Said once: a record's Answer usually opens with the letter itself ("A. ...").
    lettered = len(decision["option"]) == 1 and not decision["answer"].startswith(decision["option"] + ". ")
    chosen = f", option {decision['option']}" if lettered else ""
    line = (f"{decision['title']} Decided {decision['decidedOn']}{chosen}: {decision['answer']} "
            f"[record: {decision['path']}]")
    if waiting:
        line += " [not yet brought into line with it: " + "; ".join(waiting) + "]"
    return line


def apply_brief(record: dict) -> str:
    """What prompt P18 is given for one decided record. Plain text, from the repository only."""
    rows = "\n".join(f"- {entry['path']} ({entry['label']})" for entry in record["needsUpdate"])
    return (f"\n\n=== Decision to apply: {record['id']} ===\n"
            f"Record: {record['path']}\nDecided on: {record['decidedOn']}\n"
            f"Question: {record['title']}\nAnswer: {record.get('answerText', record['answer'])}\n"
            f"\nMarked \"Needs update\" for this decision:\n{rows}\n")


def wording(title: str, context: str, options: list[dict]) -> str:
    """A fixed-format mark of everything a question says, to tell whether it changed. Shown nowhere.

    A card shows an excerpt of a long question. The workflow that records an accepted answer
    compares this mark instead, so a change beyond the excerpt is still a change.
    """
    read = {"title": title, "context": context, "options": [[option["key"], option["text"]] for option in options]}
    return hashlib.sha256(json.dumps(read, sort_keys=True, ensure_ascii=True).encode("utf-8")).hexdigest()


def excerpt(text: str, limit: int) -> str:
    """Text for showing, never for acting on: a cut one ends in an ellipsis."""
    return text if len(text) <= limit else text[:limit].rstrip() + " …"


def load_records(root: Path, known: set[str]) -> dict[str, dict]:
    records = {}
    for path in sorted(p for p in known if DECISIONS.fullmatch(p)):
        target = root / path
        if target.is_file():
            record = read_record(target.read_text(encoding="utf-8"), path)
            if record:
                records[path] = record
    return records


def decision_effects(root: Path, known: set[str], data: dict, fail) -> None:
    records = load_records(root, known)
    contracts = data["contracts"]
    prompts = {p["id"]: p for p in data["prompts"]}
    blockers = {b["id"]: b for b in data["blockers"]}
    release = [item for group in data["release"] for item in group["items"]]
    adrs = {PurePosixPath(p).name[:8]: p for p in known
            if re.fullmatch(r"docs/architecture/ADR-\d{4}-[^/]+\.md", p)}

    def held(ids: set[str]) -> dict:
        """Everything the inventory ties to these blockers, open or closed."""
        whole, parts, gates = [], [], []
        contract_ids, rows, prompt_ids = [], [], []

        def note(target, values):
            for value in values:
                if value not in target:
                    target.append(value)

        for ident in sorted(ids):
            blocker = blockers[ident]
            note(contract_ids, [blocker["contract"]] if blocker.get("contract") else [])
            note(rows, [blocker["work"]] if blocker.get("work") else [])
            note(prompt_ids, blocker.get("prompts", []))
        for screen in data["screens"]:
            screen_contracts = [c["id"] for c in screen.get("contracts", [])]
            if ids & set(screen.get("blockedBy", [])):
                whole.append({"id": screen["id"], "label": screen["label"]})
                note(contract_ids, screen_contracts)
                note(rows, [w["title"] for w in screen.get("work", [])])
                note(prompt_ids, screen.get("prompts", []))
            for item in screen["items"]:
                if ids & set(item.get("blockedBy", [])):
                    parts.append({"screen": screen["id"], "screenLabel": screen["label"], "label": item["label"]})
                    note(contract_ids, item.get("contracts") or screen_contracts)
                    note(rows, [w["title"] for w in item.get("work", [])])
                    note(prompt_ids, screen.get("prompts", []))
        for item in release:
            if ids & set(item.get("blockedBy", [])):
                gates.append(item["label"])
                note(rows, [w["title"] for w in item.get("workItems", [])])
                note(prompt_ids, item.get("prompts", []))
        return {"screens": whole, "items": parts, "release": gates,
                "contracts": contract_ids, "rows": rows, "prompts": prompt_ids}

    def affected(holds: dict, affects: list[str]) -> list[dict]:
        """The hand-written files a decision touches: contracts, the board, prompts."""
        entries, seen = [], set()

        def add(kind, ident, path, label):
            if path in known and (kind, ident) not in seen:
                seen.add((kind, ident))
                entries.append({"kind": kind, "id": ident, "path": path, "label": label})

        for ident in list(affects) + holds["contracts"]:
            if ident in contracts:
                add("contract", ident, contracts[ident]["path"], f"{ident} {contracts[ident]['title']}")
            elif ident in adrs:
                add("contract", ident, adrs[ident], ident)
        if holds["rows"]:
            add("board", "WORK", WORK, "Work board: " + "; ".join(holds["rows"]))
        for ident in holds["prompts"]:
            prompt = prompts.get(ident)
            if prompt and prompt["kind"] in MARKED_PROMPT_KINDS:
                add("prompt", ident, prompt["path"], prompt["label"])
        return entries

    def weight(holds: dict) -> int:
        # The Atlas's own order for "Waiting on you": whole screens first.
        return len(holds["screens"]) * 100 + len(holds["items"]) + len(holds["release"])

    by_record: dict[str, set[str]] = {}
    for blocker in blockers.values():
        if blocker.get("record") in records:
            by_record.setdefault(blocker["record"], set()).add(blocker["id"])

    questions, decided, needs = [], [], {}
    for path, record in records.items():
        where = f"{path}: updated"
        named = set()
        for entry in record["updated"]:
            # A reference that leads nowhere is a fault in the record, never drift.
            if entry in contracts:
                found = contracts[entry]["path"]
            elif entry in adrs:
                found = adrs[entry]
            elif entry.lower() in prompts:
                found = prompts[entry.lower()]["path"]
            elif entry.startswith("/") or "\\" in entry or ".." in PurePosixPath(entry).parts:
                fail(f"{where}: {entry!r} is not a path inside this repository")
                continue
            elif entry in known or "/" in entry:
                # A path, at the top of the repository (AGENTS.md) or below it.
                found = entry
            else:
                fail(f"{where}: names {entry!r}, which is not a file, a contract id or a prompt id")
                continue
            # Tracked and present, whichever way it was named: a file that is not in the checkout
            # cannot be what was brought into line.
            if not found or found not in known or not (root / found).is_file():
                fail(f"{where}: names a file that does not exist: {entry}" + ("" if found in (entry, None) else f" ({found})"))
                continue
            named.add(found)
        ids = by_record.get(path, set())
        holds = held(ids)
        files = affected(holds, record["affects"])
        # An answer posted before the record existed still finds its question.
        aliases = [ATLAS_PREFIX + ident for ident in sorted(ids) if blockers[ident].get("recordFromItem")]
        # `affects` may name a contract that is not on this branch yet (one still proposed, for
        # example), so a name that matches nothing cannot be a fault. It is passed on and shown.
        not_here = [name for name in record["affects"] if name != "process" and name not in contracts and name not in adrs]
        summary = {"id": record["id"], "title": record["title"], "path": path, "practice": record["practice"],
                   "aliases": aliases, "blockers": sorted(ids), "holds": holds, "affected": files,
                   "notHere": not_here, "weight": weight(holds),
                   # Who is asked (tooling/decide/people.py) and since when: the record's own date.
                   "ask": record["ask"], "affects": record["affects"],
                   "areas": sorted(ids | ({record["atlasItem"]} if record["atlasItem"] else set())),
                   "opened": record["id"][:10] if re.fullmatch(r"\d{4}-\d{2}-\d{2}-.+", record["id"]) else ""}
        if record["status"] == "open":
            # What the record says besides its lettered lines: the scenario and the terms a
            # colleague needs to choose. One paragraph per line.
            detail = excerpt("\n".join(record["context"]), DETAIL_LIMIT)
            questions.append({**summary, "kind": "record", "detail": detail, "options": record["options"],
                              "wording": wording(record["title"], "\n".join(record["context"]), record["options"])})
        elif record["status"] == "decided":
            for entry in files:
                entry["updated"] = entry["path"] in named
            tracked = not record["practice"] and record["decidedOn"] >= TRACKED_FROM
            waiting = [e for e in files if not e["updated"]] if tracked else []
            decided.append({**summary, "decidedOn": record["decidedOn"], "option": record["option"], "tracked": tracked,
                            "proposedBy": record["proposedBy"],
                            # The page shows the excerpt; the prompt that applies the decision gets all of it.
                            "answer": excerpt(said(record["answer"]), ANSWER_SHOWN), "answerText": said(record["answer"]),
                            "needsUpdate": waiting})
            if waiting:
                # The words the Decide page hands to prompt P18, for the Atlas's copy button too.
                decided[-1]["applyBrief"] = apply_brief(decided[-1])
            for entry in waiting:
                needs.setdefault(entry["path"], []).append({"id": record["id"], "title": record["title"], "path": path})
        if record["status"] != "open":
            decision = {
                "id": record["id"], "title": record["title"], "path": path, "status": record["status"],
                "decidedOn": record["decidedOn"], "option": record["option"],
                # All of it: a brief must not lose a condition at the end of a long answer.
                "answer": said(record["answer"])}
            if record["status"] == "decided":
                # The line a task brief carries for anything that waited on this. A superseded
                # record carries none: the record that replaced it is the one to follow.
                decision["brief"] = brief_line(decision, [e["path"] for e in files if not e.get("updated", True)]
                                               if record["decidedOn"] >= TRACKED_FROM and not record["practice"] else [])
            for ident in ids:
                blockers[ident]["decision"] = decision

    for blocker in blockers.values():
        if blocker["type"] != "decision" or not blocker["open"] or blocker.get("record") in records:
            continue
        holds = held({blocker["id"]})
        questions.append({"id": ATLAS_PREFIX + blocker["id"], "kind": "atlas", "practice": False, "aliases": [],
                          "title": blocker["label"], "detail": blocker["detail"], "path": None,
                          "blockers": [blocker["id"]], "options": [], "holds": holds,
                          "affected": affected(holds, []), "notHere": [], "weight": weight(holds),
                          # An item with no record has no date of its own, and nobody named for it.
                          "ask": [], "affects": [], "areas": [blocker["id"]], "opened": "",
                          "wording": wording(blocker["label"], blocker["detail"], [])})

    # A short code for each question with a record: the one it stores, or the one it would be given.
    codes = _codes["assign"]([{**r, "code": r.get("code", "")} for r in records.values()],
                             {ident: c["path"] for ident, c in contracts.items()})
    for question in questions:
        entry = codes.get(question["id"]) if question["kind"] == "record" else None
        question["code"] = entry["code"] if entry else ""
        question["codeStored"] = bool(entry and entry["stored"])
        question["codeProblem"] = entry["problem"] if entry and not entry["stored"] else ""
    decided.sort(key=lambda d: (d["decidedOn"], d["id"]), reverse=True)
    data["questions"], data["decided"], data["needsUpdate"] = questions, decided, needs
    # Needed now, Next or Later, from the Atlas's way to the Board (tooling/decide/priority.py).
    work = root / WORK
    data["priority"] = _priority["assign"](data, work.read_text(encoding="utf-8") if work.is_file() else "")
    # Needed now first; within a tier what holds up the most; the practice question is always last.
    data["questions"] = _priority["ordered"](questions)
