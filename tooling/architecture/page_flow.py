"""Validate the curated screen inventory and derive progress, blockers and next steps.

This is a documentation model, not a Dart route parser or an effort estimate.

Two kinds of problem are kept apart:

* A fault in the inventory itself (a missing field, an unknown id, a screen no
  path reaches, credit the inventory cannot justify from its own contents)
  always fails the build.
* Drift is the repository moving under the inventory: a quoted line was
  reworded, a file was renamed, a work-board row was closed. With
  ``strict=True`` drift fails too. With ``strict=False`` the affected item
  loses its credit, is marked stale and is listed under ``attention``; the
  build passes. Drift can only lower a number.

Whatever another record already says is read from that record at build time:
a contract's status and verified tests from its frontmatter, a task's state
from the work board, whether a question is still open from its decision
record. Coverage of the prototype, the contracts, the work board, the parity
page and the open decision records is reported, never enforced.

A built item is tested only when it names a test of its own: a file in a
linked contract's verified_tests record and a quoted line of that file. A
screen having tests earns its items nothing.

Prototype pictures come from the recipe file the inventory names
(``prototypeRecipes``). A recipe that names a screen or a state the inventory
does not have is a fault. A picture or golden image file that is missing or
renamed is drift: the picture is left out and listed under ``attention``.
"""
from __future__ import annotations

import copy
import json
import re
import runpy
from pathlib import Path, PurePosixPath

SCHEMA = 2
AVAILABILITY = ("implemented", "placeholder", "planned")
EDGE_STATES = ("implemented", "planned", "undecided")
ITEM_STATES = ("built", "remaining")
WAITING = {
    "maintainer-decision": "You: a decision",
    "maintainer-approval": "You: an approval",
    "maintainer-device": "You: a run on a real phone",
    "maintainer-licence": "You: a licence or permission",
    "agent-build": "An agent: build",
    "review": "A review by the other tool",
}
BLOCKER_TYPES = {"contract", "decision", "permission", "pull-request"}
PROMPT_KINDS = {"original", "implement", "verify", "decide", "review", "blocked"}
PART_KINDS = {"page", "widget", "view-model", "rules", "store", "content", "alerts"}
RUN_KINDS = {"emulator", "simulator", "phone"}
PLATFORMS = ("android", "ios")
RELEASE_STATES = {"open", "blocked", "closed"}
IDENTIFIER = re.compile(r"[a-z][a-z0-9-]*\Z")
CONTRACT_PATH = re.compile(r"docs/features/[^/]+/(?:requirements|feature)\.md\Z")
DECISION_PATH = re.compile(r"docs/decisions/\d{4}-\d{2}-\d{2}-[^/]+\.md\Z")
PROTOTYPE_VIEW = re.compile(r"function ((?:draw|open)[A-Z][A-Za-z0-9]*)\s*\(")
PROTOTYPE = "index.html"
# The shape of the recipe file is checked by the module the capture script and the preview use.
RECIPES = runpy.run_path(str(Path(__file__).resolve().parents[1] / "prototype" / "recipes.py"))
PARITY = "docs/knowledge/PROTOTYPE-PARITY.md"
WORK = "docs/knowledge/WORK.md"


def plain_file(root: Path, path: str) -> bool:
    """True when `path` is a real file inside the repository, reached through real folders.

    Copying follows symbolic links, so a picture that is a link, or that sits
    under a linked folder, is not a picture the Atlas shows or copies.
    """
    walked = root
    for part in PurePosixPath(path).parts:
        walked = walked / part
        if walked.is_symlink():
            return False
    return walked.is_file() and walked.resolve().is_relative_to(root.resolve())


def build_page_flow(root: Path, known: set[str], model: dict, raw: dict, strict: bool = True) -> dict:
    data = copy.deepcopy(raw)
    drifted: list[dict] = []

    def fail(message):
        raise ValueError("Page flow: " + message)

    def drift(where, message, path=None):
        if strict:
            fail(message)
        drifted.append({"where": where, "message": message, "path": path})

    def required(item, context, **fields):
        if not isinstance(item, dict):
            fail(f"{context}: expected an object")
        for key, kind in fields.items():
            if key not in item:
                fail(f"{context}: missing {key}")
            if type(item[key]) is not kind or (kind is str and not item[key].strip()):
                fail(f"{context}: {key} must be a nonempty string" if kind is str
                     else f"{context}: {key} must be {kind.__name__}")

    def strings(items, label):
        if not isinstance(items, list) or any(not isinstance(s, str) or not s.strip() for s in items):
            fail(f"{label}: expected a list of nonempty strings")
        return items

    def one_of(value, allowed, label):
        if value not in allowed:
            fail(f"{label}: {value!r} is not one of {', '.join(sorted(allowed))}")

    required(data, "inventory", schema=int, methodology=str, groups=list, screens=list, connections=list,
             prompts=list, blockers=list, deviceRuns=list, release=list)
    if data["schema"] != SCHEMA:
        fail("unsupported schema")
    for key in ("archived", "proposals", "decisions"):
        if not isinstance(data.setdefault(key, []), list):
            fail(f"{key} must be list")
    strings(data.setdefault("tooling", []), "tooling")
    strings(data.setdefault("prototypeHelpers", []), "prototypeHelpers")

    # ---- sources ---------------------------------------------------------
    def inside(path):
        # A path that could leave the repository is a fault in the inventory, never drift.
        if not isinstance(path, str):
            fail(f"untracked source {path!r}")
        if path.startswith("/") or "\\" in path or ".." in PurePosixPath(path).parts:
            fail(f"source outside repository {path}")
        target = (root / path).resolve()
        if not target.is_relative_to(root.resolve()):
            fail(f"source outside repository {path}")
        return target

    def source(path):
        """Text of a file the inventory itself is built from. A missing one is a fault."""
        target = inside(path)
        if path not in known:
            fail(f"untracked source {path!r}")
        return target.read_text(encoding="utf-8")

    def cited(path, where):
        """Text of a file the inventory points at, or None when it is no longer tracked."""
        target = inside(path)
        if path not in known or not target.is_file():
            drift(where, f"untracked source {path!r}", path)
            return None
        return target.read_text(encoding="utf-8")

    def references(refs, where, quoted=False, optional=False):
        """Resolve evidence to source lines. Returns True when any of it is stale."""
        if optional and refs in (None, []):
            return False
        if not isinstance(refs, list) or not refs:
            fail(f"{where}: evidence must contain at least one source")
        stale = False
        for ref in refs:
            required(ref, "evidence", path=str)
            if quoted or "contains" in ref:
                required(ref, f"evidence {ref['path']}", contains=str)
            if "occurrence" in ref:
                # Counting matches retargets silently when a line is added above.
                fail(f"evidence occurrence is not supported; anchor the quote with after: {ref['path']}")
            if "after" in ref:
                required(ref, f"evidence {ref['path']}", after=str)
                if "contains" not in ref:
                    fail("evidence after requires a contains quote")
            ref["line"] = 1
            text = cited(ref["path"], where)
            if text is None:
                ref["stale"], ref["missing"] = "This file is no longer tracked.", True
                stale = True
                continue
            quote = ref.get("contains")
            if not quote:
                continue
            start, anchor = 0, ref.get("after")
            if anchor:
                anchors = [match.start() for match in re.finditer(re.escape(anchor), text)]
                if len(anchors) != 1:
                    drift(where, f"evidence changed: {ref['path']}: anchor {anchor}", ref["path"])
                    ref["stale"] = "The anchor is missing or no longer unique."
                    stale = True
                    continue
                start = anchors[0]
            matches = [match.start() for match in re.finditer(re.escape(quote), text) if match.start() >= start]
            if not matches:
                drift(where, f"evidence changed: {ref['path']}: {quote}", ref["path"])
                ref["stale"] = "The quoted text is no longer in this file."
                stale = True
            elif len(matches) > 1 and not anchor:
                drift(where, f"ambiguous evidence: {ref['path']}: {quote}", ref["path"])
                ref["stale"] = "The quoted text now appears more than once; anchor it with after."
                stale = True
            else:
                ref["line"] = text[:matches[0]].count("\n") + 1
        return stale

    def indexed(items, label, allow_empty=False):
        if not isinstance(items, list) or (not items and not allow_empty):
            fail(f"empty {label}")
        result = {}
        for item in items:
            required(item, label, id=str)
            ident = item.get("id", "")
            if not IDENTIFIER.fullmatch(ident) or ident in result:
                fail(f"invalid or duplicate {label} id: {ident}")
            result[ident] = item
        return result

    # ---- records read from the repository --------------------------------
    def frontmatter(text):
        lines = text.splitlines()
        if not lines or lines[0] != "---" or "---" not in lines[1:]:
            return {}, 0
        end = lines.index("---", 1)
        fields = {}
        for number, line in enumerate(lines[1:end], start=2):
            key, colon, value = line.partition(":")
            if colon and re.fullmatch(r"[a-z_]+", key):
                fields[key] = (value.strip(), number)
        return fields, end

    def listed(fields, key):
        value = fields.get(key, ("", 0))[0]
        return [] if value in ("", "none") else [entry.strip() for entry in value.split(",")]

    contracts = {}
    for path in sorted(p for p in known if CONTRACT_PATH.fullmatch(p)):
        target = root / path
        if not target.is_file():
            continue
        text = target.read_text(encoding="utf-8")
        fields, _ = frontmatter(text)
        if "feature_id" not in fields:
            continue
        ident, line = fields["feature_id"]
        title = next((row.lstrip("# ").strip() for row in text.splitlines() if row.startswith("# ")), ident)
        contracts[ident] = {
            "id": ident, "path": path, "line": line, "title": title,
            "status": fields.get("status", ("unknown", 0))[0], "risk": fields.get("risk", ("", 0))[0],
            "approvedBy": fields.get("approved_by", ("none", 0))[0],
            "verifiedTests": [t for t in listed(fields, "verified_tests") if t in known],
            "implementationPaths": listed(fields, "implementation_paths")}
    data["contracts"] = contracts

    # Decision records: one question each; "open" until the maintainer's answer is merged.
    # A quoted value is unquoted as the shared record reader does, so both agree on a name.
    unquote = runpy.run_path(str(Path(__file__).parents[1] / "decide/records.py"))["unquote"]
    records = {}
    for path in sorted(p for p in known if DECISION_PATH.fullmatch(p)):
        target = root / path
        if not target.is_file():
            continue
        fields, _ = frontmatter(target.read_text(encoding="utf-8"))
        if fields.get("kind", ("", 0))[0] != "decision" or "status" not in fields:
            continue
        records[path] = {"path": path, "line": fields["status"][1], "status": fields["status"][0],
                         "title": fields.get("title", (path, 0))[0].strip('"'),
                         "atlasItem": unquote(fields.get("atlas_item", ("", 0))[0]),
                         "id": unquote(fields.get("decision_id", ("", 0))[0]),
                         "supersedes": [name.strip() for name in unquote(fields.get("supersedes", ("", 0))[0]).split(",")
                                        if name.strip() and name.strip() != "none"]}
    records_used: set[str] = set()

    def replaces(record, other_path):
        """Whether the record says it supersedes the other one, itself or through the records between."""
        by_id = {found["id"]: found for found in records.values() if found["id"]}
        target, seen, queue = records.get(other_path, {}).get("id"), set(), list(record["supersedes"])
        while target and queue:
            name = queue.pop()
            if name == target:
                return True
            if name not in seen and name in by_id:
                seen.add(name)
                queue.extend(by_id[name]["supersedes"])
        return False

    parse_work = runpy.run_path(str(Path(__file__).parents[1] / "knowledge/work_board.py"))["parse_work"]
    try:
        cards = {c.plain_title: c for c in parse_work(source(WORK))}
    except ValueError as exc:
        fail(f"work board: {exc}")
    work_used: set[str] = set()

    def work_item(title, where):
        if not isinstance(title, str) or not title.strip():
            fail("work-board title must be a nonempty string")
        work_used.add(title)
        if title not in cards:
            # Done rows are removed from the board once they are old news.
            drift(where, f"work-board item missing: {title}", WORK)
            return {"title": title, "state": "No longer on the work board", "lane": None,
                    "path": WORK, "line": 1, "nextAction": "", "missing": True}
        card = cards[title]
        # The board words the next step differently by lane: a waiting row gives its reason, a later row its prompt.
        return {"title": card.plain_title, "state": card.state, "lane": card.lane, "path": WORK, "line": card.line,
                "nextAction": card.next_action or card.reason or card.unblock or card.prompt}

    # ---- vocabulary --------------------------------------------------------
    groups = indexed(data["groups"], "group")
    for group in groups.values():
        required(group, group["id"], label=str)

    proposals = indexed(data["proposals"], "proposal", allow_empty=True)
    for proposal in proposals.values():
        required(proposal, proposal["id"], label=str, pr=int, contracts=list)
        strings(proposal["contracts"], f"{proposal['id']}: contracts")
        proposal["url"] = f"pull/{proposal['pr']}"
        landed = [c for c in proposal["contracts"] if c in contracts]
        if landed:
            proposal["landed"] = landed
            drift(f"Proposal: {proposal['label']}",
                  f"proposal has landed: {', '.join(landed)} is on this branch; link the contract and drop {proposal['id']}",
                  contracts[landed[0]]["path"])
    proposed_contracts = {c: p["id"] for p in proposals.values() for c in p["contracts"]}

    for decision in data["decisions"]:
        required(decision, "decision", id=str, date=str, text=str)

    prompts = indexed(data["prompts"], "prompt")
    for prompt in prompts.values():
        required(prompt, prompt["id"], label=str, path=str, kind=str, note=str)
        source(prompt["path"])
        one_of(prompt["kind"], PROMPT_KINDS, f"{prompt['id']}: prompt kind")
        prompt["completion"] = None
        if prompt.get("workItem"):
            prompt["work"] = work_item(prompt["workItem"], f"Prompt: {prompt['label']}")
            if not prompt["work"].get("missing"):
                done = prompt["work"]["lane"] == "Done"
                prompt["completion"] = {"done": int(done), "total": 1, "percent": 100 if done else 0,
                                        "basis": "Original work-board task, not the whole feature"}

    def prompt_ids(item, where):
        ids = strings(item.setdefault("prompts", []), f"{where}: prompts")
        if not set(ids) <= set(prompts):
            fail(f"{where}: missing prompt reference")
        return ids

    blockers = indexed(data["blockers"], "blocker", allow_empty=True)
    # A record written for a question that had none names the item in its optional atlas_item
    # field, and that ties the two with no edit here. A name that matches nothing is ignored.
    # One live record holds an item. A superseded record keeps its field and holds nothing, and
    # the live one has to say it supersedes it: a record that merely names the same item is not
    # the one that replaced it, and must not close the question with another answer.
    claims: dict[str, list[str]] = {}
    for path, record in records.items():
        claimed = blockers.get(record["atlasItem"])
        if claimed and claimed.get("type") == "decision":
            claims.setdefault(record["atlasItem"], []).append(path)
    for item, paths in claims.items():
        claimed = blockers[item]
        holder = claimed.get("record")
        # Whether the inventory names a record or the record named the item itself.
        everyone = ([holder] if holder else []) + [path for path in paths if path != holder]
        live = [path for path in everyone if records.get(path, {}).get("status") != "superseded"]
        if len(live) > 1:
            fail(f"{live[1]}: atlas_item: {item} is already claimed by {live[0]}; "
                 "one of the two records must name another item or supersede the other")
        if not live:
            continue
        for old in everyone:
            if old != live[0] and not replaces(records[live[0]], old):
                fail(f"{live[0]}: atlas_item: {item} is already claimed by {old}, which is superseded; "
                     f"{live[0]} must name it in its supersedes field, or name another item")
        if holder != live[0]:
            claimed["record"], claimed["recordFromItem"] = live[0], True
    for blocker in blockers.values():
        ident = blocker["id"]
        required(blocker, ident, type=str, label=str, waitingOn=str, detail=str)
        one_of(blocker["type"], BLOCKER_TYPES, f"{ident}: blocker type")
        one_of(blocker["waitingOn"], WAITING, f"{ident}: waitingOn")
        where = f"Blocker: {blocker['label']}"
        references(blocker.get("evidence"), where, optional=True)
        blocker["open"], blocker["closes"] = True, "Stays open until this entry is removed from the inventory."
        if "pr" in blocker and type(blocker["pr"]) is not int:
            fail(f"{ident}: pr must be int")
        if blocker["type"] == "contract":
            required(blocker, ident, contract=str)
            contract = contracts.get(blocker["contract"])
            if contract:
                # Approving the contract closes the blocker with no edit here.
                blocker["open"] = contract["status"] != "approved"
                blocker["contractPath"], blocker["contractLine"] = contract["path"], contract["line"]
                blocker["status"] = contract["status"]
                blocker["closes"] = f"Closes by itself when {blocker['contract']} reads status: approved."
            elif blocker["contract"] in proposed_contracts:
                blocker["status"] = "proposed in an open pull request"
                blocker["closes"] = f"Closes by itself once {blocker['contract']} is on this branch and approved."
            else:
                drift(where, f"blocker names an unknown contract: {blocker['contract']}")
        if "record" in blocker:
            required(blocker, ident, record=str)
            if blocker["type"] != "decision":
                fail(f"{ident}: only a decision blocker names a decision record")
            inside(blocker["record"])
            records_used.add(blocker["record"])
            record = records.get(blocker["record"])
            if record:
                # Answering the question in its record closes the blocker with no edit here.
                blocker["open"] = record["status"] == "open"
                blocker["recordLine"], blocker["status"] = record["line"], record["status"]
                blocker["closes"] = "Closes by itself when its decision record no longer reads status: open."
            else:
                drift(where, f"blocker names a decision record that is not there: {blocker['record']}", blocker["record"])
                blocker["recordMissing"] = True
        if blocker.get("work"):
            blocker["workItem"] = work_item(blocker["work"], where)
            if blocker["type"] != "contract" and "record" not in blocker and not blocker["workItem"].get("missing"):
                blocker["open"] = blocker["workItem"]["lane"] != "Done"
                blocker["closes"] = "Closes by itself when its work-board row is Done."
        prompt_ids(blocker, ident)

    # ---- screens -------------------------------------------------------------
    screens = indexed(data["screens"], "screen")
    components = {n["id"] for n in model["systems"]}
    entries = [s["id"] for s in screens.values() if s.get("kind") == "entry"]
    if len(entries) != 1:
        fail("exactly one screen must be the entry (kind: entry)")

    def blocker_ids(item, where):
        ids = strings(item.setdefault("blockedBy", []), f"{where}: blockedBy")
        if not set(ids) <= set(blockers):
            fail(f"{where}: unknown blocker")
        return [b for b in ids if blockers[b]["open"]]

    def advance(entry, declared, still_open, default):
        """Once everything an entry waited on has closed, its request to the maintainer is spent."""
        if "then" in entry:
            required(entry, f"{entry['id']}: then", then=str)
        if declared and not still_open and entry["waitingOn"].startswith("maintainer"):
            entry["declaredNextAction"], entry["advanced"] = entry["nextAction"], True
            entry["nextAction"], entry["waitingOn"] = entry.get("then", default), "agent-build"

    for screen in screens.values():
        ident = screen["id"]
        seen = len(drifted)
        required(screen, ident, label=str, group=str, availability=str, outcome=str, gap=str,
                 nextAction=str, waitingOn=str, items=list, components=list, evidence=list)
        where = screen["label"]
        for key in ("percent", "completion", "built", "verified"):
            if key in screen:
                fail(f"{ident}: progress must be computed from items")
        if screen["group"] not in groups:
            fail(f"{ident}: unknown group")
        one_of(screen["availability"], AVAILABILITY, f"{ident}: availability")
        one_of(screen["waitingOn"], WAITING, f"{ident}: waitingOn")
        if not set(strings(screen["components"], f"{ident}: components")) <= components:
            fail(f"{ident}: unknown component")
        implemented = screen["availability"] == "implemented"
        routes, parts = screen.setdefault("routes", []), screen.setdefault("parts", [])
        if not isinstance(routes, list) or not isinstance(parts, list):
            fail(f"{ident}: routes and parts must be list")
        one_of(screen.setdefault("kind", "screen"), ("entry", "shell", "screen"), f"{ident}: kind")
        # App start and the tab shell are not pages with a route of their own.
        if screen["availability"] != "planned" and (not parts or (not routes and screen["kind"] == "screen")):
            fail(f"{ident}: existing screen needs route and part evidence")
        if screen["availability"] == "planned" and routes:
            fail(f"{ident}: planned screens cannot claim implemented routes")
        references(screen["evidence"], where)

        for route in routes:
            required(route, f"{ident} route", path=str, evidence=list)
            if not route["path"].startswith("/") or any(c in route["path"] for c in "\n\r<>\\"):
                fail(f"{ident}: invalid route")
            if references(route["evidence"], f"{where}: route {route['path']}", quoted=True):
                route["stale"] = True
            # A nested path can be assembled from parent and child literals.
            # This validates the cited tokens, not Dart's router semantics.
            segments = route["path"].strip("/").split("/")
            literals = [token.strip("/").split("/") for ref in route["evidence"]
                        for token in re.findall(r"['\"]([^'\"\r\n]+)['\"]", ref["contains"])]
            covered = {0}
            for start in range(len(segments)):
                if start in covered:
                    for token in literals:
                        if segments[start:start + len(token)] == token:
                            covered.add(start + len(token))
            if len(segments) not in covered:
                fail(f"{ident}: route path is not covered by quoted literals: {route['path']}")
        if "proposedRoute" in screen:
            proposed = screen["proposedRoute"]
            required(proposed, f"{ident} proposedRoute", path=str, evidence=list)
            if implemented or not proposed["path"].startswith("/"):
                fail(f"{ident}: a proposed route belongs to a screen that is not built, and starts with /")
            references(proposed["evidence"], f"{where}: proposed route")

        kept = []
        for part in parts:
            required(part, f"{ident} part", kind=str, label=str, path=str)
            one_of(part["kind"], PART_KINDS, f"{ident}: part kind")
            # A renamed or deleted file is dropped from the list the view opens.
            if cited(part["path"], f"{where}: {part['label']}") is not None:
                kept.append(part)
        screen["parts"] = kept
        # A built item rests on its own file, or on the screen's first part when it names none.
        page_source = parts[0]["path"] if parts else None
        kept_paths = {part["path"] for part in kept}

        state_ids = set()
        for state in screen.setdefault("states", []):
            required(state, f"{ident} state", label=str, availability=str)
            # A state has an id only when something points at it: a prototype recipe, a link.
            if "id" in state:
                if not isinstance(state["id"], str) or not IDENTIFIER.fullmatch(state["id"]) or state["id"] in state_ids:
                    fail(f"{ident}: invalid or duplicate state id: {state['id']}")
                state_ids.add(state["id"])
            one_of(state["availability"], ("implemented", "planned"), f"{ident}: state availability")
            if state["availability"] == "implemented" and not implemented:
                fail(f"{ident}: an unbuilt screen cannot have a built state")
            # A state may quote the line that shows it; a quote that moved marks the state, nothing more.
            if "evidence" in state and references(state["evidence"], f"{where}: {state['label']}", quoted=True):
                state["stale"] = True

        # Requirements: what the contract says is read from the contract.
        resolved = []
        for ref in strings(screen.setdefault("requirements", []), f"{ident}: requirements"):
            if ref in contracts:
                resolved.append({**contracts[ref], "known": True})
            elif ref in proposed_contracts:
                proposal = proposals[proposed_contracts[ref]]
                resolved.append({"id": ref, "known": False, "status": "proposed in an open pull request",
                                 "title": proposal["label"], "pr": proposal["pr"]})
            else:
                drift(where, f"unknown contract: {ref}")
                resolved.append({"id": ref, "known": False, "status": "not found", "title": ref, "stale": True})
        screen["contracts"] = resolved
        for criterion in screen.setdefault("acceptance", []):
            required(criterion, f"{ident} acceptance", text=str, evidence=list)
            references(criterion["evidence"], f"{where}: acceptance")

        # Tests: recorded in a contract's verified_tests, or they earn nothing. The screen's own
        # list is what the screen shows; credit is given per item, further down.
        verified = {test for contract in resolved if contract["known"] for test in contract["verifiedTests"]}
        tests = []
        for path in strings(screen.setdefault("tests", []), f"{ident}: tests"):
            inside(path)
            if path not in known:
                drift(where, f"untracked source {path!r}", path)
            elif path not in verified:
                drift(where, f"{ident}: {path} is not in a linked contract's verified_tests record", path)
            else:
                tests.append(path)
        screen["tests"] = tests

        open_blockers = blocker_ids(screen, ident)
        screen["openBlockers"] = open_blockers
        depends = strings(screen.setdefault("dependsOn", []), f"{ident}: dependsOn")
        if not set(depends) <= set(screens) or ident in depends:
            fail(f"{ident}: unknown dependency")

        if not screen["items"]:
            fail(f"{ident}: a screen needs at least one scope item")
        for number, item in enumerate(screen["items"], start=1):
            required(item, f"{ident} item {number}", label=str, state=str)
            one_of(item["state"], ITEM_STATES, f"{ident}: item state")
            item["id"] = f"{ident}-{number}"
            label = f"{where}: {item['label']}"
            if item["state"] == "built" and not implemented:
                fail(f"{ident}: an unbuilt screen cannot have a built item")
            item_blockers = blocker_ids(item, f"{ident} item {number}")
            if item["state"] == "built" and item["blockedBy"] and not item.get("note"):
                fail(f"{ident}: a built item with a blocker needs a note saying what is still owed")
            item["openBlockers"] = item_blockers
            item["work"] = [work_item(title, label) for title in strings(item.setdefault("work", []), f"{label}: work")]
            item["contracts"] = strings(item.setdefault("requirements", []), f"{label}: requirements")
            for ref in item["contracts"]:
                if ref not in contracts and ref not in proposed_contracts:
                    drift(label, f"unknown contract: {ref}")
            if item["state"] == "built":
                if "source" in item:
                    gone = cited(item["source"], label) is None
                else:
                    item["source"], item["sourceFromScreen"] = page_source, True
                    gone = page_source not in kept_paths
                if gone:
                    # The file that showed it built is gone: the claim no longer counts.
                    item["stale"], item["claimed"], item["state"] = True, "built", "remaining"
            elif "source" in item:
                fail(f"{ident}: only a built item names a source")
            item["built"] = item["state"] == "built"
            # Tested: a test of its own, in the record of a contract linked to the screen or the item.
            if "untested" in item:
                fail(f"{ident}: untested is no longer read; an item is tested when it names a test")
            named = item.setdefault("tests", [])
            if not isinstance(named, list):
                fail(f"{label}: tests must be list")
            if named and item.get("claimed", item["state"]) != "built":
                fail(f"{ident}: only a built item names a test")
            allowed = verified | {t for ref in item["contracts"] if ref in contracts for t in contracts[ref]["verifiedTests"]}
            credited = []
            for ref in named:
                required(ref, f"{label}: test", path=str, contains=str)
                inside(ref["path"])
                if ref["path"] in known and ref["path"] not in allowed:
                    drift(label, f"{ident}: {ref['path']} is not in a linked contract's verified_tests record", ref["path"])
                    ref["line"], ref["stale"] = 1, "This file is not in a linked contract's verified_tests record."
                elif not references([ref], label, quoted=True):
                    credited.append(ref["path"])
            item["tested"] = item["built"] and bool(credited)
            tests.extend(path for path in credited if path not in tests)
        if implemented and not any(i["built"] for i in screen["items"]) and not any(i.get("stale") for i in screen["items"]):
            fail(f"{ident}: an implemented screen needs at least one built item")

        screen["work"] = [work_item(title, where) for title in strings(screen.setdefault("work", []), f"{ident}: work")]
        prompt_ids(screen, ident)
        advance(screen, set(screen["blockedBy"]) | {b for i in screen["items"] if not i["built"] for b in i["blockedBy"]},
                # It moves on when the screen itself is clear and at least one item can be built;
                # items that still wait stay listed under their own blockers.
                screen["openBlockers"] or not any(not i["built"] and not i["openBlockers"] for i in screen["items"]),
                "Everything this waited on is settled. Prepare the first bounded task from its contract.")
        strings(screen.setdefault("prototype", []), f"{ident}: prototype")
        strings(screen.setdefault("parity", []), f"{ident}: parity")
        screen["attention"] = len(drifted) - seen

    # ---- prototype: a picture per recipe, or the reason there is none -----------
    for screen in screens.values():
        screen["prototypeViews"], screen["prototypeWithout"] = [], None
    data["prototypeSource"], assets = None, []
    if "prototypeRecipes" in data:
        if not isinstance(data["prototypeRecipes"], str):
            fail("prototypeRecipes must name the recipe file")
        text = source(data["prototypeRecipes"])
        try:
            listed_recipes = json.loads(text)
            RECIPES["check"](listed_recipes)
        except ValueError as exc:
            fail(str(exc))

        def picture(path, where, what):
            """The path when the file is there to show; otherwise drift, and no picture."""
            # A path that names a way out of the repository is a fault. A file that
            # is gone, untracked or a symbolic link is drift: it is not shown.
            if not isinstance(path, str) or path.startswith("/") or "\\" in path or ".." in PurePosixPath(path).parts:
                fail(f"source outside repository {path}")
            if path not in known or not plain_file(root, path):
                drift(where, f"{what} is missing: {path}", path)
                return None
            assets.append(path)
            return path

        for recipe in listed_recipes["recipes"]:
            screen = screens.get(recipe["screen"])
            if screen is None:
                fail(f"prototype recipe {recipe['id']}: unknown screen {recipe['screen']}")
            state = None
            if "state" in recipe:
                state = next((s for s in screen["states"] if s.get("id") == recipe["state"]), None)
                if state is None:
                    fail(f"prototype recipe {recipe['id']}: unknown state {recipe['state']} on {screen['id']}")
            where, seen = f"{screen['label']}: prototype picture", len(drifted)
            shots = {theme: path for theme, path in recipe["pictures"].items()
                     if picture(path, where, "prototype picture")}
            golden = {theme: path for theme, path in recipe.get("golden", {}).items()
                      if picture(path, f"{screen['label']}: golden image", "golden image")}
            screen["attention"] += len(drifted) - seen
            screen["prototypeViews"].append({
                "id": recipe["id"], "label": recipe["label"], "state": recipe.get("state"), "view": recipe.get("view"),
                "shown": recipe["shown"], "differs": recipe.get("differs"), "pictures": shots, "golden": golden,
                "address": RECIPES["address"](recipe), "stale": len(drifted) > seen})
            if state is not None:
                state["prototypeView"] = recipe["id"]
        for entry in listed_recipes.get("without", []):
            screen = screens.get(entry["screen"])
            if screen is None:
                fail(f"prototype recipes: a reason is given for an unknown screen: {entry['screen']}")
            screen["prototypeWithout"] = {"why": entry["why"], "whyLabel": RECIPES["WITHOUT"][entry["why"]],
                                          "reason": entry["reason"]}
        data["prototypeSource"] = {**{key: listed_recipes["source"].get(key) for key in ("version", "commit", "path", "branch")},
                                   "recipes": data["prototypeRecipes"]}
    pictured = [s["id"] for s in screens.values() if any(view["pictures"] for view in s["prototypeViews"])]
    # A screen with no picture and no reason is reported, like the rest of coverage. It fails nothing.
    data["prototypeCoverage"] = {
        "total": len(screens), "pictured": len(pictured),
        "without": [{"id": s["id"], "label": s["label"], **s["prototypeWithout"]} for s in screens.values()
                    if s["id"] not in pictured and s["prototypeWithout"]],
        "unexplained": [{"id": s["id"], "label": s["label"]} for s in screens.values()
                        if s["id"] not in pictured and not s["prototypeWithout"]]}
    # Every file the Atlas shows as a picture. The build copies these and nothing else.
    data["assets"] = sorted(set(assets))

    archived = indexed(data["archived"], "archived item", allow_empty=True)
    for item in archived.values():
        required(item, item["id"], label=str, reason=str)
        references(item.get("evidence"), f"Archived: {item['label']}", optional=True)
        strings(item.setdefault("prototype", []), f"{item['id']}: prototype")
        strings(item.setdefault("parity", []), f"{item['id']}: parity")
        if item["id"] in screens:
            fail(f"{item['id']}: archived and listed as a screen")

    # ---- device runs ---------------------------------------------------------
    cases = {}
    for screen in screens.values():
        for item in screen["items"]:
            if "caseId" in item:
                key = item["caseId"]
                if not isinstance(key, str) or not re.fullmatch(r"[a-z][a-z0-9-]*", key) or key in cases:
                    fail(f"Invalid or duplicate caseId: {key}")
                cases[key] = screen["id"]

    runs = indexed(data["deviceRuns"], "device run", allow_empty=True)
    for run in runs.values():
        required(run, run["id"], date=str, platform=str, kind=str, device=str, result=str, covers=list, evidence=list)
        one_of(run["platform"], PLATFORMS, f"{run['id']}: platform")
        one_of(run["kind"], RUN_KINDS, f"{run['id']}: kind")
        one_of(run["result"], ("pass", "fail"), f"{run['id']}: result")
        if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", run["date"]):
            fail(f"{run['id']}: date must be YYYY-MM-DD")
        if not run["covers"] or not set(strings(run["covers"], f"{run['id']}: covers")) <= set(screens):
            fail(f"{run['id']}: covers must name screens")
        if any(screens[s]["availability"] != "implemented" for s in run["covers"]):
            fail(f"{run['id']}: a device run cannot cover an unbuilt screen")
        if run["kind"] == "phone":
            required(run, run["id"], revision=str, cases=list, osVersion=str)
            if not re.fullmatch(r"[0-9a-f]{40}", run["revision"]):
                fail(f"{run['id']}: phone revision must be a full source SHA")
            keys = strings(run["cases"], "phone cases")
            if not keys or set(cases.get(k) for k in keys) != set(run["covers"]):
                fail(f"{run['id']}: cases must identify the exact items on covered screens")
            if re.search(r"emulat|simulat|virtual|\bAVD\b", run["device"], re.I):
                fail(f"{run['id']}: virtual device marked as a phone")
            # A structured line in the source record ties the platform, outcome,
            # revision and exact cases together. A screen citation alone is insufficient.
            receipt = " | ".join([run["date"], "phone", run["platform"], run["device"],
                                  run["osVersion"], run["revision"], run["result"], ",".join(keys)])
            if not any(isinstance(ref, dict) and ref.get("contains") == receipt for ref in run["evidence"]):
                fail(f"{run['id']}: missing quoted phone result: {receipt}")
        # A run whose record went stale is shown and earns nothing.
        run["stale"] = references(run["evidence"], f"Device run: {run['date']} {run['device']}")

    def ran(screen_id, platform, kinds):
        return [r["id"] for r in runs.values() if screen_id in r["covers"] and r["platform"] == platform
                and r["kind"] in kinds and r["result"] == "pass" and not r["stale"]]

    def count(items, key):
        return sum(1 for item in items if item[key])

    def tally(items):
        total = len(items)
        return {key: {"done": count(items, key), "total": total,
                      "percent": round(100 * count(items, key) / total) if total else 0}
                for key in ("built", "tested", "verified")}

    for screen in screens.values():
        phones = {p: ran(screen["id"], p, ("phone",)) for p in PLATFORMS}
        screen["devices"] = {p: {"phone": phones[p], "virtual": ran(screen["id"], p, ("emulator", "simulator"))}
                             for p in PLATFORMS}
        for item in screen["items"]:
            # Never pair different builds or transfer an old screen run to a new item.
            revisions = []
            for platform in PLATFORMS:
                outcomes = {}
                for run in runs.values():
                    if (run["kind"] == "phone" and run["platform"] == platform and
                            item.get("caseId") in run["cases"]):
                        outcomes.setdefault(run["revision"], []).append(run)
                # A newer failure supersedes a pass. A same-day tie fails closed.
                passed = set()
                for revision, attempts in outcomes.items():
                    latest = max(r["date"] for r in attempts)
                    if all(r["result"] == "pass" and not r["stale"] for r in attempts if r["date"] == latest):
                        passed.add(revision)
                revisions.append(passed)
            item["verifiedRevisions"] = sorted(set.intersection(*revisions)) if item["tested"] else []
            item["verified"] = bool(item["verifiedRevisions"])
        screen["progress"] = tally(screen["items"])

    # ---- connections and reachability -----------------------------------------
    edges = set()
    for edge in data["connections"]:
        required(edge, "connection", **{"from": str, "to": str, "label": str, "state": str})
        pair = (edge["from"], edge["to"])
        if pair in edges or edge["from"] not in screens or edge["to"] not in screens or edge["from"] == edge["to"]:
            fail(f"duplicate or dangling screen connection: {edge['from']} to {edge['to']}")
        edges.add(pair)
        one_of(edge["state"], EDGE_STATES, "connection state")
        where = f"{screens[edge['from']]['label']} → {screens[edge['to']]['label']}"
        if edge["state"] == "implemented":
            if any(screens[k]["availability"] == "planned" for k in pair):
                fail("implemented connection points to a planned screen")
            required(edge, "connection", evidence=list)
            if references(edge["evidence"], where, quoted=True):
                edge["stale"] = True
        elif edge["state"] == "planned":
            # A planned path is one a record describes: a file here, or an open proposal.
            if edge.get("proposal") is not None:
                if edge["proposal"] not in proposals:
                    fail("planned connection names an unknown proposal")
                edge["pr"] = proposals[edge["proposal"]]["pr"]
            if edge.get("proposal") is None or edge.get("evidence"):
                required(edge, "connection", evidence=list)
                if references(edge["evidence"], where):
                    edge["stale"] = True
        else:
            # Nothing on record says how he gets here. Say so; do not invent it.
            required(edge, "connection", note=str)
            if edge.get("evidence"):
                fail("an undecided connection has no evidence; make it planned")
    reached, frontier = {entries[0]}, [entries[0]]
    while frontier:
        here = frontier.pop()
        for start, end in edges:
            if start == here and end not in reached:
                reached.add(end)
                frontier.append(end)
    unreached = [s for s in screens if s not in reached]
    if unreached:
        fail(f"no path from the entry reaches: {', '.join(unreached)}")
    depth = {entries[0]: 0}
    frontier = [entries[0]]
    while frontier:
        here = frontier.pop(0)
        for start, end in sorted(edges):
            if start == here and end not in depth:
                depth[end] = depth[here] + 1
                frontier.append(end)
    for screen in screens.values():
        screen["depth"] = depth[screen["id"]]
        screen["unmet"] = [d for d in screen["dependsOn"] if screens[d]["availability"] != "implemented"]

    # ---- release checklist ---------------------------------------------------
    release_groups = indexed(data["release"], "release group")
    release_items = []
    for group in release_groups.values():
        required(group, group["id"], label=str, items=list)
        for item in indexed(group["items"], f"{group['id']} release item").values():
            ident = f"{group['id']}/{item['id']}"
            required(item, ident, label=str, state=str, scope=str, basis=str, waitingOn=str, nextAction=str)
            one_of(item["state"], RELEASE_STATES, f"{ident}: state")
            one_of(item["scope"], ("pilot", "public"), f"{ident}: scope")
            one_of(item["basis"], ("recorded", "proposed"), f"{ident}: basis")
            one_of(item["waitingOn"], WAITING, f"{ident}: waitingOn")
            where = f"Release: {item['label']}"
            evidence = item.get("evidence")
            if item["basis"] == "recorded" or item["state"] == "closed":
                # A recorded requirement names its record; a closed one names its proof.
                if not evidence and not item.get("work"):
                    fail(f"{ident}: a recorded or closed release item needs evidence or a work-board row")
            if references(evidence, where, optional=True):
                item["stale"] = True
                if item["state"] == "closed":
                    item["claimed"], item["state"] = "closed", "open"
            item["workItems"] = [work_item(t, where) for t in strings(item.setdefault("work", []), f"{ident}: work")]
            if item["state"] == "closed" and any(w.get("missing") for w in item["workItems"]):
                # A work-board row that was its proof is gone: closed no longer stands.
                item["stale"], item["claimed"], item["state"] = True, "closed", "open"
            item["openBlockers"] = blocker_ids(item, ident)
            if item["state"] == "closed":
                if item["openBlockers"] or any(w["lane"] != "Done" for w in item["workItems"]):
                    fail(f"{ident}: cannot close with an open blocker or unfinished work")
                required(item, ident, revision=str)
                if not re.fullmatch(r"[0-9a-f]{40}", item["revision"]):
                    fail(f"{ident}: closure requires a full source SHA")
                proof = f"PASS | {ident} | {item['revision']}"
                if item["basis"] != "recorded" or not any(r.get("contains") == proof for r in evidence or []):
                    fail(f"{ident}: closure requires a recorded requirement and quoted result: {proof}")
            if item["blockedBy"] and not item["openBlockers"] and item["state"] == "blocked":
                item["state"] = "open"
            advance(item, set(item["blockedBy"]), item["openBlockers"], "What this waited on is settled. Build it and record the evidence.")
            prompt_ids(item, ident)
            item["group"], item["groupLabel"] = group["id"], group["label"]
            release_items.append(item)

    def closed(items):
        done = sum(1 for i in items if i["state"] == "closed")
        return {"done": done, "total": len(items), "percent": round(100 * done / len(items)) if items else 0}

    # ---- totals --------------------------------------------------------------
    everything = [item for screen in screens.values() for item in screen["items"]]
    data["totals"] = {**tally(everything),
                      "releasePilot": closed([i for i in release_items if i["scope"] == "pilot"]),
                      "releasePublic": closed(release_items)}
    for group in groups.values():
        members = [s for s in screens.values() if s["group"] == group["id"]]
        group["progress"] = tally([item for screen in members for item in screen["items"]])
        group["screens"] = len(members)

    # ---- what happens next ---------------------------------------------------
    waiting: dict[str, dict] = {}

    def wait(blocker_id, label, kind):
        blocker = blockers[blocker_id]
        entry = waiting.setdefault(blocker_id, {
            "id": blocker_id, "label": blocker["label"], "detail": blocker["detail"], "type": blocker["type"],
            "waitingOn": blocker["waitingOn"], "closes": blocker["closes"], "pr": blocker.get("pr"),
            "prompts": blocker["prompts"], "screens": [], "items": [], "release": []})
        if label not in entry[kind]:
            entry[kind].append(label)

    next_up, held, direct = [], [], []
    for screen in screens.values():
        remaining = [i for i in screen["items"] if not i["built"]]
        for blocker_id in screen["openBlockers"]:
            wait(blocker_id, screen["id"], "screens")
        for item in screen["items"]:
            for blocker_id in item["openBlockers"]:
                wait(blocker_id, f"{screen['label']}: {item['label']}", "items")
        free = [i for i in remaining if not i["openBlockers"]]
        screen["remaining"] = len(remaining)
        screen["buildable"] = 0
        if not remaining:
            continue
        if screen["openBlockers"]:
            continue
        if screen["unmet"]:
            held.append({"screen": screen["id"], "after": screen["unmet"]})
            continue
        if free and screen["waitingOn"] in ("agent-build", "review"):
            screen["buildable"] = len(free)
            next_up.append({"kind": "screen", "screen": screen["id"], "label": screen["label"],
                            "action": screen["nextAction"], "waitingOn": screen["waitingOn"],
                            "items": len(free), "prompts": screen["prompts"], "depth": screen["depth"]})
        elif free:
            # Nothing blocks it and the next step is the maintainer's: say so, by screen.
            direct.append({"id": f"screen-{screen['id']}", "label": screen["label"], "detail": screen["nextAction"],
                           "type": "screen", "waitingOn": screen["waitingOn"],
                           "closes": "Closes when this screen's next action is done and the inventory is updated.",
                           "pr": None, "prompts": screen["prompts"], "screens": [screen["id"]], "items": [], "release": []})
    for item in release_items:
        if item["state"] == "closed":
            continue
        for blocker_id in item["openBlockers"]:
            wait(blocker_id, item["label"], "release")
        if not item["openBlockers"] and item["waitingOn"] in ("agent-build", "review"):
            next_up.append({"kind": "release", "release": f"{item['group']}/{item['id']}", "label": item["label"],
                            "action": item["nextAction"], "waitingOn": item["waitingOn"], "items": 1,
                            "prompts": item["prompts"], "depth": 99})
    # Built screens first, in journey order: finishing what exists comes before starting what does not.
    order = {s: n for n, s in enumerate(screens)}
    next_up.sort(key=lambda e: (e["kind"] != "screen",
                                screens[e["screen"]]["availability"] != "implemented" if e["kind"] == "screen" else False,
                                order.get(e.get("screen"), 0)))
    yours = [{"id": f"{i['group']}-{i['id']}", "label": i["label"], "detail": i["nextAction"], "type": "release",
              "waitingOn": i["waitingOn"], "closes": "Closes when its release item is marked closed with evidence.",
              "pr": None, "prompts": i["prompts"], "screens": [], "items": [], "release": [i["label"]]}
             for i in release_items if i["state"] != "closed" and not i["openBlockers"]
             and i["waitingOn"].startswith("maintainer")]
    data["queue"] = {"next": next_up, "waiting": list(waiting.values()) + direct + yours, "held": held}

    # ---- open questions, decided answers and the files a decision still has to reach ----
    # Derived in tooling/decide/effects.py. A file still to update is listed and never fails,
    # in either mode; a record that names a file or id that does not exist always fails.
    runpy.run_path(str(Path(__file__).parents[1] / "decide/effects.py"))["decision_effects"](root, known, data, fail)
    practice = {q["path"] for q in data["questions"] if q["practice"]}

    # ---- coverage: reported, never enforced ------------------------------------
    def coverage(label, names, mapped, note):
        names = list(dict.fromkeys(names))
        missing = [n for n in names if n not in mapped]
        return {"label": label, "total": len(names), "mapped": len(names) - len(missing), "unmapped": missing, "note": note}

    everything_listed = list(screens.values()) + list(archived.values())
    report = []
    if PROTOTYPE in known and (root / PROTOTYPE).is_file():
        views = PROTOTYPE_VIEW.findall((root / PROTOTYPE).read_text(encoding="utf-8", errors="replace"))
        named = {n for entry in everything_listed for n in entry["prototype"]} | set(data["prototypeHelpers"])
        for name in sorted(named - set(views)):
            drift("Coverage: prototype views", f"prototype function is no longer in {PROTOTYPE}: {name}", PROTOTYPE)
        report.append(coverage("Prototype views and dialogs", views, named,
                               f"Functions named draw… or open… in {PROTOTYPE}, matched by name. "
                               "A lexical list, not a trace of behavior."))
    if PARITY in known and (root / PARITY).is_file():
        rows = []
        for line in (root / PARITY).read_text(encoding="utf-8").splitlines():
            if line.startswith("### "):
                break
            cells = [c.strip() for c in line.strip().strip("|").split("|")]
            if line.startswith("|") and len(cells) >= 4 and not set(cells[0]) <= set("-: ") and cells[0] != "Prototype view":
                rows.append(cells[0])
        named = {n for entry in everything_listed for n in entry["parity"]}
        for name in sorted(named - set(rows)):
            drift("Coverage: parity rows", f"parity row is no longer on the parity page: {name}", PARITY)
        report.append(coverage("Parity page rows", rows, named, "Rows of the screen table on the parity page."))
    linked = {c["id"] for s in screens.values() for c in s["contracts"]} | \
             {c for s in screens.values() for i in s["items"] for c in i["contracts"]}
    report.append(coverage("Feature contracts", sorted(contracts), linked,
                           "Contracts on this branch. Contracts in open pull requests are listed as proposals."))
    work_used |= set(data["tooling"])
    for title in data["tooling"]:
        if title not in cards:
            drift("Coverage: work board", f"work-board item missing: {title}", WORK)
    report.append(coverage("Work-board rows", list(cards), work_used,
                           "Every row on the board: tied to a screen, a release item or a blocker, or listed as tooling."))
    waiting_records = [path for path, record in records.items() if record["status"] == "open" and path not in practice]
    report.append(coverage("Open decision records", [PurePosixPath(p).stem for p in waiting_records],
                           {PurePosixPath(p).stem for p in records_used},
                           "Questions under docs/decisions that still read status: open. Each should hold up something here."))
    data["coverage"] = report

    # ---- attention: one entry per distinct problem, with every place it shows --
    attention: dict[str, dict] = {}
    for item in drifted:
        entry = attention.setdefault(item["message"], {"message": item["message"], "path": item["path"],
                                                       "tracked": item["path"] in known, "where": []})
        if item["where"] not in entry["where"]:
            entry["where"].append(item["where"])
    data["attention"] = list(attention.values())
    data["waitingLabels"] = WAITING
    data["summary"] = {
        "screens": len(screens), "entry": entries[0],
        **{state: sum(s["availability"] == state for s in screens.values()) for state in AVAILABILITY},
        "items": len(everything), "archived": len(archived), "attention": len(attention),
        "undecidedPaths": sum(e["state"] == "undecided" for e in data["connections"]),
        "nextUp": len(next_up), "waiting": len(data["queue"]["waiting"]),
        "questions": sum(not q["practice"] for q in data["questions"]), "needsUpdate": len(data["needsUpdate"])}
    return data
