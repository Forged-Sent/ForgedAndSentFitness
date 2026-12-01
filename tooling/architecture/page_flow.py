"""Validate the curated screen inventory and derive evidence-backed progress.

This is a documentation model, not a Dart route parser or an effort estimate.

Two kinds of problem are kept apart:

* A fault in the model itself (a missing field, an unknown id, credit the model
  cannot justify from its own contents) always fails the build.
* Drift is the repository moving under the model: a quoted line was reworded, a
  file was renamed, a work-board row was closed. With ``strict=True`` drift
  fails too. With ``strict=False`` the affected item loses its credit, is marked
  stale and is listed under ``attention``; the build passes. Drift can only
  lower a number, so the published view stays honest while unrelated pull
  requests keep a green gate.
"""
from __future__ import annotations

import copy
import re
import runpy
from pathlib import Path, PurePosixPath

CHECK_IDS = ("screen", "behavior", "scope", "tests", "devices", "release")
STATES = {"complete", "remaining", "blocked", "unverified"}
IDENTIFIER = re.compile(r"[a-z][a-z0-9-]*\Z")
STALE_NOTE = "Its evidence went stale, so this check earns no credit until it is re-verified. "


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

    required(data, "inventory", schema=int, methodology=str, groups=list, criteria=list,
             screens=list, prompts=list, releaseGates=list, connections=list)
    if data["schema"] != 1:
        fail("unsupported schema")

    def inside(path):
        # A path that could leave the repository is a fault in the model, never drift.
        if not isinstance(path, str):
            fail(f"untracked source {path!r}")
        if path.startswith("/") or "\\" in path or ".." in PurePosixPath(path).parts:
            fail(f"source outside repository {path}")
        target = (root / path).resolve()
        if not target.is_relative_to(root.resolve()):
            fail(f"source outside repository {path}")
        return target

    def source(path):
        """Text of a file the model itself is built from. A missing one is a fault."""
        target = inside(path)
        if path not in known:
            fail(f"untracked source {path!r}")
        return target.read_text(encoding="utf-8")

    def cited(path, where):
        """Text of a file the model points at, or None when it is no longer tracked."""
        target = inside(path)
        if path not in known or not target.is_file():
            drift(where, f"untracked source {path!r}", path)
            return None
        return target.read_text(encoding="utf-8")

    def references(refs, where, quoted=False):
        """Resolve evidence to source lines. Returns True when any of it is stale."""
        if not isinstance(refs, list) or not refs:
            fail("evidence must contain at least one source")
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

    def indexed(items, label):
        if not isinstance(items, list) or not items:
            fail(f"empty {label}")
        result = {}
        for item in items:
            required(item, label, id=str)
            ident = item.get("id", "")
            if not IDENTIFIER.fullmatch(ident) or ident in result:
                fail(f"invalid or duplicate {label} id: {ident}")
            result[ident] = item
        return result

    def withdraw(item):
        """Stale evidence cannot hold credit: a completed item becomes unverified."""
        item["stale"] = True
        if item["status"] == "complete":
            item["claimed"], item["status"] = "complete", "unverified"
            if "note" in item:
                item["note"] = STALE_NOTE + item["note"]

    groups = indexed(data["groups"], "group")
    for group in groups.values():
        required(group, group["id"], label=str)
    criteria = indexed(data["criteria"], "criterion")
    if set(criteria) != set(CHECK_IDS):
        fail("all six delivery criteria are required")
    for criterion in criteria.values():
        required(criterion, criterion["id"], label=str, status=str, note=str, evidence=list)
        if criterion["status"] not in STATES:
            fail(f"{criterion['id']}: invalid check state")
        if references(criterion["evidence"], f"Every screen: {criterion['label']}"):
            criterion["stale"] = True
    screens = indexed(data["screens"], "screen")
    components = {n["id"] for n in model["systems"]}
    parse_work = runpy.run_path(str(Path(__file__).parents[1] / "knowledge/work_board.py"))["parse_work"]
    work_path = "docs/knowledge/WORK.md"
    try:
        cards = {c.plain_title: c for c in parse_work(source(work_path))}
    except ValueError as exc:
        fail(f"work board: {exc}")

    def work_item(title, where):
        if not isinstance(title, str):
            fail("work-board title must be a string")
        if title not in cards:
            # Done rows are removed from the board once they are old news.
            drift(where, f"work-board item missing: {title}", work_path)
            return {"title": title, "state": "No longer on the work board", "lane": None,
                    "path": work_path, "line": 1, "nextAction": "", "missing": True}
        card = cards[title]
        return {"title": card.plain_title, "state": card.state, "lane": card.lane,
                "path": work_path, "line": card.line, "nextAction": card.next_action}

    prompts = indexed(data["prompts"], "prompt")
    for prompt in prompts.values():
        required(prompt, prompt["id"], label=str, path=str, kind=str, note=str)
        source(prompt["path"])
        if prompt["kind"] not in {"original", "next", "blocked", "review"}:
            fail("unknown prompt kind")
        prompt["completion"] = None
        if prompt.get("workItem"):
            prompt["work"] = work_item(prompt["workItem"], f"Prompt: {prompt['label']}")
            if not prompt["work"].get("missing"):
                done = prompt["work"]["lane"] == "Done"
                prompt["completion"] = {"done": int(done), "total": 1, "percent": 100 if done else 0,
                                        "basis": "Original work-board task, not the whole feature"}

    gates = indexed(data["releaseGates"], "release gate")
    for gate in gates.values():
        required(gate, gate["id"], label=str, status=str, owner=str, nextAction=str, evidence=list)
        if gate["status"] not in STATES:
            fail("invalid release gate status")
    # What the inventory claims, before drift is applied: a gate it leaves open is
    # a fault in any screen that takes release credit; a gate that only drift
    # reopened costs that credit and nothing more.
    release_claimed = all(g["status"] == "complete" for g in gates.values())
    for gate in gates.values():
        if references(gate["evidence"], f"Release gate: {gate['label']}"):
            withdraw(gate)
    release_ready = all(g["status"] == "complete" for g in gates.values())

    def verified_test(ref):
        # Contracts distinguish executed tests from test_plan and prose mentions.
        test = ref.get("contains")
        if ref.get("stale") or not ref["path"].endswith(".md") or test not in known:
            return False
        lines = source(ref["path"]).splitlines()
        line = ref["line"] - 1
        if not lines or lines[0] != "---" or "---" not in lines[1:]:
            return False
        if not 0 < line < lines.index("---", 1):
            return False
        record = re.fullmatch(r"verified_tests:\s*(.+)", lines[line])
        return bool(record and test in [entry.strip() for entry in record[1].split(",")])

    for screen in screens.values():
        ident = screen["id"]
        seen = len(drifted)
        required(screen, ident, label=str, group=str, availability=str, outcome=str,
                 nextAction=str, owner=str, remaining=list, components=list, sources=list,
                 evidence=list, routes=list, checks=list, prompts=list)
        where = screen["label"]
        for key in ("remaining", "components", "sources", "prompts", "workItems"):
            strings(screen.get(key, []), f"{ident}: {key}")
        if "percent" in screen or "completion" in screen:
            fail(f"{ident}: progress must be computed from checks")
        if screen["group"] not in groups:
            fail(f"{ident}: unknown group")
        if screen["availability"] not in {"implemented", "placeholder", "planned"}:
            fail(f"{ident}: unknown implementation state")
        if not set(screen["components"]) <= components:
            fail(f"{ident}: unknown component")
        if screen["availability"] != "planned" and (not screen["routes"] or not screen["sources"]):
            fail(f"{ident}: existing screen needs route and source evidence")
        if screen["availability"] == "planned" and screen["routes"]:
            fail(f"{ident}: planned screens cannot claim implemented routes")
        # A renamed or deleted file is dropped from the list the view opens.
        screen["sources"] = [path for path in screen["sources"] if cited(path, where) is not None]
        references(screen["evidence"], where)
        for route in screen["routes"]:
            required(route, f"{ident} route", path=str, evidence=list)
            if not route["path"].startswith("/") or any(c in route["path"] for c in "\n\r<>\\"):
                fail(f"{ident}: invalid route")
            if references(route["evidence"], f"{where}: route {route['path']}", quoted=True):
                route["stale"] = True
            # A nested path can be assembled from parent and child literals.
            # This validates the cited tokens, not Dart's router semantics.
            parts = route["path"].strip("/").split("/")
            literals = [token.strip("/").split("/") for ref in route["evidence"]
                        for token in re.findall(r"['\"]([^'\"\r\n]+)['\"]", ref["contains"])]
            covered = {0}
            for start in range(len(parts)):
                if start in covered:
                    for token in literals:
                        if parts[start:start + len(token)] == token:
                            covered.add(start + len(token))
            if len(parts) not in covered:
                fail(f"{ident}: route path is not covered by quoted literals: {route['path']}")
        checks = copy.deepcopy(criteria)
        overrides = indexed(screen["checks"], f"{ident} check") if screen["checks"] else {}
        if not set(overrides) <= set(CHECK_IDS):
            fail(f"{ident}: unknown delivery check")
        for key, override in overrides.items():
            required(override, f"{ident} check {key}", status=str, evidence=list)
            checks[key].pop("stale", None)
            checks[key].update(override)
        screen["checks"] = list(checks.values())
        for check in checks.values():
            required(check, f"{ident} check {check['id']}", label=str, status=str, note=str, evidence=list)
            if check["status"] not in STATES:
                fail(f"{ident}: invalid check state")
            # A check the screen does not override was resolved once, with the criteria.
            stale = (references(check["evidence"], f"{where}: {check['label']}")
                     if check["id"] in overrides else bool(check.get("stale")))
            if check["status"] == "complete":
                if screen["availability"] != "implemented":
                    fail(f"{ident}: unimplemented screen cannot receive delivery credit")
                if check["id"] == "release" and not release_ready:
                    if not release_claimed:
                        fail(f"{ident}: shared release gates are still open")
                    drift(f"{where}: {check['label']}", f"{ident}: a shared release gate's evidence went stale")
                    stale = True
                if check["id"] == "scope" and screen["remaining"]:
                    fail(f"{ident}: completed scope cannot have remaining work")
                if check["id"] == "tests" and not stale and not any(verified_test(ref) for ref in check["evidence"]):
                    drift(f"{where}: {check['label']}",
                          f"{ident}: completed tests need a quoted verification record in verified_tests frontmatter",
                          check["evidence"][-1]["path"])
                    stale = True
            if stale:
                withdraw(check)
        done = sum(c["status"] == "complete" for c in checks.values())
        screen["completion"] = {"done": done, "total": len(CHECK_IDS),
                                "percent": round(100 * done / len(CHECK_IDS))}
        screen["work"] = [work_item(title, where) for title in screen.get("workItems", [])]
        if not screen["prompts"] or not set(screen["prompts"]) <= set(prompts):
            fail(f"{ident}: missing prompt reference")
        screen["attention"] = len(drifted) - seen

    edges = set()
    for edge in data["connections"]:
        required(edge, "connection", **{"from": str, "to": str, "label": str, "state": str, "evidence": list})
        pair = (edge["from"], edge["to"])
        if pair in edges or edge["from"] not in screens or edge["to"] not in screens:
            fail("duplicate or dangling screen connection")
        edges.add(pair)
        if edge["state"] not in {"implemented", "planned"}:
            fail("invalid connection state")
        if edge["state"] == "implemented" and any(screens[k]["availability"] == "planned" for k in (edge["from"], edge["to"])):
            fail("implemented connection points to a planned screen")
        if references(edge["evidence"], f"{screens[edge['from']]['label']} → {screens[edge['to']]['label']}"):
            edge["stale"] = True

    # One entry per distinct problem, with every place it shows.
    attention: dict[str, dict] = {}
    for item in drifted:
        entry = attention.setdefault(item["message"], {"message": item["message"], "path": item["path"],
                                                       "tracked": item["path"] in known, "where": []})
        if item["where"] not in entry["where"]:
            entry["where"].append(item["where"])
    data["attention"] = list(attention.values())
    data["summary"] = {"screens": len(screens), "implemented": sum(s["availability"] == "implemented" for s in screens.values()),
                       "placeholder": sum(s["availability"] == "placeholder" for s in screens.values()),
                       "planned": sum(s["availability"] == "planned" for s in screens.values()),
                       "releaseClosed": sum(g["status"] == "complete" for g in gates.values()),
                       "releaseTotal": len(gates), "attention": len(attention)}
    return data
