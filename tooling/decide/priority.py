"""How soon each open question's answer is needed: Needed now, Next or Later.

Worked out from the Atlas at build time, never typed into a record. Called by
``effects.py`` once the questions are known, so the Decide page, the Atlas and
the notice workflow all show the same tier.

The builds are the contracts the Atlas puts on the way to the Board: the open
contract blockers of the Board screen and of every screen it depends on,
dependencies first. Today that is S4a (FNS-005, which the sign-in screen waits
on) and then S4b (FNS-006, which the Board itself waits on). A build is
finished when its contract blocker is closed and every screen on that way that
it gates is built; the next build is then the following one.

* Needed now: the question holds up the next build, or a row the work board
  marks as a pilot blocker.
* Next: it holds up the build after that, a screen on the way to the Board, or
  an item of an approved contract.
* Later: everything else. An Atlas item that has no record and no choices yet
  is always Later: it is an area note, not a question yet.

Within a tier, what holds up the most screens comes first (``weight``).

Python 3.11+, stdlib only.
"""
from __future__ import annotations

import re

BOARD = "board"
TIERS = ("now", "next", "later")
LABELS = {"now": "Needed now", "next": "Next", "later": "Later"}
PILOT_MARK = re.compile(r"\bpilot blocker\b", re.IGNORECASE)
START_HERE = 10


def _name(build: dict) -> str:
    return f"{build['label']}, {build['contract']}" if build.get("contract") and build["contract"] != build["label"] else build["label"]


def rule(next_build: dict | None, after_build: dict | None) -> str:
    """The rule in one sentence, with today's builds named."""
    now = f" (now {_name(next_build)})" if next_build else ""
    after = f" ({_name(after_build)})" if after_build else ""
    return (f"A question is Needed now when its answer holds up the next build{now} or a row the work board "
            f"marks as a pilot blocker; Next when it holds up the build after{after}, a screen on the Atlas's way "
            f"to the Board, or an item of an approved contract; and Later otherwise.")


def board_path(screens: dict[str, dict]) -> list[str]:
    """The Board screen and every screen it depends on, dependencies first."""
    order: list[str] = []

    def visit(ident: str, seen: tuple[str, ...]) -> None:
        if ident in order or ident in seen or ident not in screens:
            return
        for dependency in screens[ident].get("dependsOn", []):
            visit(dependency, seen + (ident,))
        order.append(ident)

    visit(BOARD, ())
    return order


def builds(data: dict) -> list[dict]:
    """The contract blockers on the way to the Board, in order, each marked finished or not.

    A build is finished when its blocker is closed and the screens on the way that are its
    own are built: those it gates and no later build also gates (the Board waits on S4b too,
    so S4a is finished once sign-in is built).
    """
    screens = {s["id"]: s for s in data["screens"]}
    blockers = {b["id"]: b for b in data["blockers"]}
    path = board_path(screens)
    order: list[str] = []
    for ident in path:
        for blocker_id in screens[ident].get("blockedBy", []):
            blocker = blockers.get(blocker_id)
            if blocker and blocker["type"] == "contract" and blocker_id not in order:
                order.append(blocker_id)
    found = []
    for n, blocker_id in enumerate(order):
        later = set(order[n + 1:])
        own = [s for s in path if blocker_id in screens[s].get("blockedBy", [])
               and not later & set(screens[s].get("blockedBy", []))]
        blocker = blockers[blocker_id]
        finished = not blocker.get("open", True) and all(screens[s].get("availability") == "implemented" for s in own)
        found.append({"id": blocker_id, "contract": blocker.get("contract") or "", "label": short_label(blocker),
                      "gates": sorted({s["id"] for s in data["screens"] if blocker_id in s.get("blockedBy", [])}),
                      "own": own, "finished": finished})
    return found


def short_label(blocker: dict) -> str:
    """S4a, S4b: the build's name as its work-board row or its label starts."""
    for text in (blocker.get("work") or "", blocker.get("label") or ""):
        match = re.match(r"(S\d+[a-z]?)\b", text)
        if match:
            return match.group(1)
    return blocker.get("contract") or blocker["id"]


def pilot_rows(work_text: str) -> set[str]:
    """Titles of the work-board rows that say they are a pilot blocker."""
    titles = set()
    for line in work_text.replace("\r\n", "\n").split("\n"):
        if not line.lstrip().startswith("|") or not PILOT_MARK.search(line):
            continue
        cells = [c.strip() for c in re.split(r"(?<!\\)\|", line.strip())[1:-1]]
        if cells:
            title = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", cells[0])
            titles.add(re.sub(r"[*_`]", "", title).strip())
    return titles


def _primary_contract(question: dict, contracts: dict) -> str:
    return next((name for name in question.get("affects", []) if name in contracts), "")


def _item_contracts(data: dict) -> dict[tuple[str, str], list[str]]:
    found = {}
    for screen in data["screens"]:
        screen_contracts = [c["id"] for c in screen.get("contracts", [])]
        for item in screen["items"]:
            found[(screen["id"], item["label"])] = list(item.get("contracts") or screen_contracts)
    return found


def _contracts_held(question: dict, data: dict, items: dict) -> set[str]:
    """The contracts of the screens and items this question holds up."""
    screens = {s["id"]: s for s in data["screens"]}
    found = set()
    for whole in question["holds"]["screens"]:
        found |= {c["id"] for c in screens.get(whole["id"], {}).get("contracts", [])}
    for item in question["holds"]["items"]:
        found |= set(items.get((item["screen"], item["label"]), []))
    return found


def _holds_build(question: dict, build: dict | None, contracts: dict, held: set[str]) -> bool:
    """Whether the build cannot be finished without this answer: the build's own blocker, its
    contract as the question's first, or a screen or item of the build's contract."""
    if not build:
        return False
    if build["id"] in question.get("blockers", []):
        return True
    return bool(build["contract"]) and (_primary_contract(question, contracts) == build["contract"]
                                        or build["contract"] in held)


def placeholder(question: dict) -> bool:
    """An Atlas item with no record and no choices: an area note, not a question yet."""
    return question.get("kind") == "atlas" and not question.get("options")


def unblocks_alone(question: dict, data: dict) -> int:
    """How many Atlas items this answer alone would free: no other open blocker left on them."""
    mine = set(question.get("blockers", []))
    count = 0
    for screen in data["screens"]:
        whole = bool(mine & set(screen.get("openBlockers", [])))
        for item in screen["items"]:
            if item.get("built"):
                continue
            left = (set(item.get("openBlockers", [])) | set(screen.get("openBlockers", []))) - mine
            if (whole or mine & set(item.get("openBlockers", []))) and not left:
                count += 1
    return count


def assign(data: dict, work_text: str = "") -> dict:
    """Give every open question its tier, the reason, and what its answer alone frees.

    Returns the builds and the rule sentence, for the page's heading.
    """
    contracts = data.get("contracts", {})
    approved = {ident for ident, c in contracts.items() if c.get("status") == "approved"}
    order = builds(data)
    waiting = [b for b in order if not b["finished"]]
    next_build = waiting[0] if waiting else None
    after_build = waiting[1] if len(waiting) > 1 else None
    path = set(board_path({s["id"]: s for s in data["screens"]}))
    pilots = pilot_rows(work_text)
    items = _item_contracts(data)
    for question in data["questions"]:
        question["unblocksAlone"] = 0 if placeholder(question) else unblocks_alone(question, data)
        if question.get("practice"):
            question["tier"], question["tierReason"] = "", "The practice question is counted nowhere."
            continue
        if placeholder(question):
            question["tier"], question["tierReason"] = "later", "An area note, not a question yet."
            continue
        holds = question["holds"]
        held_screens = {s["id"] for s in holds["screens"]} | {i["screen"] for i in holds["items"]}
        held = _contracts_held(question, data, items)
        rows = set(holds.get("rows", []))
        if _holds_build(question, next_build, contracts, held):
            tier, why = "now", f"It holds up the next build, {next_build['label']}."
        elif rows & pilots:
            tier, why = "now", "It holds up a row the work board marks as a pilot blocker: " + "; ".join(sorted(rows & pilots)) + "."
        elif _holds_build(question, after_build, contracts, held):
            tier, why = "next", f"It holds up the build after, {after_build['label']}."
        elif held_screens & path:
            tier, why = "next", "It holds up a screen on the way to the Board."
        elif held & approved:
            tier, why = "next", "It holds up an item of an approved contract."
        else:
            tier, why = "later", "Nothing sooner waits on it."
        question["tier"], question["tierReason"] = tier, why
    return {"builds": order, "next": next_build, "after": after_build, "rule": rule(next_build, after_build)}


def ordered(questions: list[dict]) -> list[dict]:
    """Needed now, then Next, then Later; within a tier, what holds up the most first."""
    rank = {tier: n for n, tier in enumerate(TIERS)}
    return sorted(questions, key=lambda q: (q.get("practice", False), rank.get(q.get("tier"), len(TIERS)),
                                            -q.get("weight", 0), q["id"]))


def start_here(questions: list[dict], limit: int = START_HERE) -> list[dict]:
    """At most ten: Needed now, then Next; within those, an answer that alone frees an item first."""
    chosen = [q for q in questions if q.get("tier") in ("now", "next") and not q.get("practice")]
    rank = {"now": 0, "next": 1}
    chosen.sort(key=lambda q: (rank[q["tier"]], q.get("unblocksAlone", 0) == 0, -q.get("weight", 0), q["id"]))
    return chosen[:limit]
