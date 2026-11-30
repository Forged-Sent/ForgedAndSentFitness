"""Validate the curated screen inventory and derive evidence-backed progress.

This is a documentation model, not a Dart route parser or an effort estimate.
File, route-token, prompt and work-board references fail closed when they drift.
"""
from __future__ import annotations

import copy
import re
import runpy
from pathlib import Path

CHECK_IDS = ("screen", "behavior", "scope", "tests", "devices", "release")
STATES = {"complete", "remaining", "blocked", "unverified"}
IDENTIFIER = re.compile(r"[a-z][a-z0-9-]*\Z")


def build_page_flow(root: Path, known: set[str], model: dict, raw: dict) -> dict:
    data = copy.deepcopy(raw)
    if data.get("schema") != 1:
        raise ValueError("Page flow: unsupported schema")

    def fail(message):
        raise ValueError("Page flow: " + message)

    def source(path):
        if not isinstance(path, str) or path not in known:
            fail(f"untracked source {path!r}")
        target = (root / path).resolve()
        if not target.is_relative_to(root.resolve()):
            fail(f"source outside repository {path}")
        return target.read_text(encoding="utf-8")

    def references(refs):
        if not isinstance(refs, list) or not refs:
            fail("evidence must contain at least one source")
        for ref in refs:
            text = source(ref["path"])
            quote = ref.get("contains")
            if quote:
                matches = [match.start() for match in re.finditer(re.escape(quote), text)]
                if not matches:
                    fail(f"evidence changed: {ref['path']}: {quote}")
                occurrence = ref.get("occurrence", 1)
                if len(matches) > 1 and "occurrence" not in ref:
                    fail(f"ambiguous evidence: {ref['path']}: {quote}")
                if type(occurrence) is not int or not 1 <= occurrence <= len(matches):
                    fail(f"invalid evidence occurrence: {ref['path']}")
                ref["line"] = text[:matches[occurrence - 1]].count("\n") + 1
            else:
                if "occurrence" in ref:
                    fail("evidence occurrence requires a contains quote")
                ref["line"] = 1

    def indexed(items, label):
        if not isinstance(items, list) or not items:
            fail(f"empty {label}")
        result = {}
        for item in items:
            ident = item.get("id", "")
            if not IDENTIFIER.fullmatch(ident) or ident in result:
                fail(f"invalid or duplicate {label} id: {ident}")
            result[ident] = item
        return result

    groups = indexed(data["groups"], "group")
    criteria = indexed(data["criteria"], "criterion")
    if set(criteria) != set(CHECK_IDS):
        fail("all six delivery criteria are required")
    screens = indexed(data["screens"], "screen")
    components = {n["id"] for n in model["systems"]}
    parse_work = runpy.run_path(str(Path(__file__).parents[1] / "knowledge/work_board.py"))["parse_work"]
    work_path = "docs/knowledge/WORK.md"
    cards = {c.plain_title: c for c in parse_work(source(work_path))}

    def work_item(title):
        if title not in cards:
            fail(f"work-board item missing: {title}")
        card = cards[title]
        return {"title": card.plain_title, "state": card.state, "lane": card.lane,
                "path": work_path, "line": card.line, "nextAction": card.next_action}

    prompts = indexed(data["prompts"], "prompt")
    for prompt in prompts.values():
        source(prompt["path"])
        if prompt["kind"] not in {"original", "next", "blocked", "review"}:
            fail("unknown prompt kind")
        if prompt.get("workItem"):
            prompt["work"] = work_item(prompt["workItem"])
            done = prompt["work"]["lane"] == "Done"
            prompt["completion"] = {"done": int(done), "total": 1, "percent": 100 if done else 0,
                                    "basis": "Original work-board task, not the whole feature"}
        else:
            prompt["completion"] = None

    gates = indexed(data["releaseGates"], "release gate")
    for gate in gates.values():
        if gate["status"] not in STATES:
            fail("invalid release gate status")
        references(gate["evidence"])
    release_ready = all(g["status"] == "complete" for g in gates.values())

    for screen in screens.values():
        ident = screen["id"]
        if "percent" in screen or "completion" in screen:
            fail(f"{ident}: progress must be computed from checks")
        if screen["group"] not in groups:
            fail(f"{ident}: unknown group")
        if screen["availability"] not in {"implemented", "placeholder", "planned"}:
            fail(f"{ident}: unknown implementation state")
        if not screen.get("outcome") or not screen.get("nextAction") or not screen.get("owner") or not isinstance(screen.get("remaining"), list):
            fail(f"{ident}: outcome, remaining scope and next owner are required")
        if not set(screen["components"]) <= components:
            fail(f"{ident}: unknown component")
        for path in screen["sources"]:
            source(path)
        references(screen["evidence"])
        for route in screen["routes"]:
            if not route["path"].startswith("/") or any(c in route["path"] for c in "\n\r<>\\"):
                fail(f"{ident}: invalid route")
            references(route["evidence"])
        if screen["availability"] != "planned" and (not screen["routes"] or not screen["sources"]):
            fail(f"{ident}: existing screen needs route and source evidence")
        if screen["availability"] == "planned" and screen["routes"]:
            fail(f"{ident}: planned screens cannot claim implemented routes")
        checks = copy.deepcopy(criteria)
        overrides = indexed(screen["checks"], f"{ident} check") if screen["checks"] else {}
        if not set(overrides) <= set(CHECK_IDS):
            fail(f"{ident}: unknown delivery check")
        for key, override in overrides.items():
            checks[key].update(override)
        screen["checks"] = list(checks.values())
        for check in checks.values():
            if check["status"] not in STATES:
                fail(f"{ident}: invalid check state")
            references(check["evidence"])
            if check["status"] == "complete":
                if screen["availability"] != "implemented":
                    fail(f"{ident}: unimplemented screen cannot receive delivery credit")
                if check["id"] == "release" and not release_ready:
                    fail(f"{ident}: shared release gates are still open")
                if check["id"] == "tests" and not any(ref["path"].endswith(".md") and ref.get("contains") for ref in check["evidence"]):
                    fail(f"{ident}: completed tests need a quoted verification record, not only test files")
        done = sum(c["status"] == "complete" for c in checks.values())
        screen["completion"] = {"done": done, "total": len(CHECK_IDS),
                                "percent": round(100 * done / len(CHECK_IDS))}
        screen["work"] = [work_item(title) for title in screen.get("workItems", [])]
        if not screen["prompts"] or not set(screen["prompts"]) <= set(prompts):
            fail(f"{ident}: missing prompt reference")

    edges = set()
    for edge in data["connections"]:
        pair = (edge["from"], edge["to"])
        if pair in edges or edge["from"] not in screens or edge["to"] not in screens:
            fail("duplicate or dangling screen connection")
        edges.add(pair)
        if edge["state"] not in {"implemented", "planned"}:
            fail("invalid connection state")
        if edge["state"] == "implemented" and any(screens[k]["availability"] == "planned" for k in (edge["from"], edge["to"])):
            fail("implemented connection points to a planned screen")
        references(edge["evidence"])
    data["summary"] = {"screens": len(screens), "implemented": sum(s["availability"] == "implemented" for s in screens.values()),
                       "placeholder": sum(s["availability"] == "placeholder" for s in screens.values()),
                       "planned": sum(s["availability"] == "planned" for s in screens.values()),
                       "releaseClosed": sum(g["status"] == "complete" for g in gates.values()),
                       "releaseTotal": len(gates)}
    return data
