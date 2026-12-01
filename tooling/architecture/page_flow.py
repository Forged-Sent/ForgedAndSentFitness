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

    def fail(message):
        raise ValueError("Page flow: " + message)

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

    def source(path):
        if not isinstance(path, str) or path not in known:
            fail(f"untracked source {path!r}")
        target = (root / path).resolve()
        if not target.is_relative_to(root.resolve()):
            fail(f"source outside repository {path}")
        return target.read_text(encoding="utf-8")

    def references(refs, quoted=False):
        if not isinstance(refs, list) or not refs:
            fail("evidence must contain at least one source")
        for ref in refs:
            required(ref, "evidence", path=str)
            if quoted or "contains" in ref:
                required(ref, f"evidence {ref['path']}", contains=str)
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
            required(item, label, id=str)
            ident = item.get("id", "")
            if not IDENTIFIER.fullmatch(ident) or ident in result:
                fail(f"invalid or duplicate {label} id: {ident}")
            result[ident] = item
        return result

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
        references(criterion["evidence"])
    screens = indexed(data["screens"], "screen")
    components = {n["id"] for n in model["systems"]}
    parse_work = runpy.run_path(str(Path(__file__).parents[1] / "knowledge/work_board.py"))["parse_work"]
    work_path = "docs/knowledge/WORK.md"
    try:
        cards = {c.plain_title: c for c in parse_work(source(work_path))}
    except ValueError as exc:
        fail(f"work board: {exc}")

    def work_item(title):
        if not isinstance(title, str):
            fail("work-board title must be a string")
        if title not in cards:
            fail(f"work-board item missing: {title}")
        card = cards[title]
        return {"title": card.plain_title, "state": card.state, "lane": card.lane,
                "path": work_path, "line": card.line, "nextAction": card.next_action}

    prompts = indexed(data["prompts"], "prompt")
    for prompt in prompts.values():
        required(prompt, prompt["id"], label=str, path=str, kind=str, note=str)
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
        required(gate, gate["id"], label=str, status=str, owner=str, nextAction=str, evidence=list)
        if gate["status"] not in STATES:
            fail("invalid release gate status")
        references(gate["evidence"])
    release_ready = all(g["status"] == "complete" for g in gates.values())

    def verified_test(ref):
        # Contracts distinguish executed tests from test_plan and prose mentions.
        test = ref.get("contains")
        if not ref["path"].endswith(".md") or test not in known:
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
        required(screen, ident, label=str, group=str, availability=str, outcome=str,
                 nextAction=str, owner=str, remaining=list, components=list, sources=list,
                 evidence=list, routes=list, checks=list, prompts=list)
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
        for path in screen["sources"]:
            source(path)
        references(screen["evidence"])
        for route in screen["routes"]:
            required(route, f"{ident} route", path=str, evidence=list)
            if not route["path"].startswith("/") or any(c in route["path"] for c in "\n\r<>\\"):
                fail(f"{ident}: invalid route")
            references(route["evidence"], quoted=True)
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
        if screen["availability"] != "planned" and (not screen["routes"] or not screen["sources"]):
            fail(f"{ident}: existing screen needs route and source evidence")
        if screen["availability"] == "planned" and screen["routes"]:
            fail(f"{ident}: planned screens cannot claim implemented routes")
        checks = copy.deepcopy(criteria)
        overrides = indexed(screen["checks"], f"{ident} check") if screen["checks"] else {}
        if not set(overrides) <= set(CHECK_IDS):
            fail(f"{ident}: unknown delivery check")
        for key, override in overrides.items():
            required(override, f"{ident} check {key}", status=str, evidence=list)
            checks[key].update(override)
        screen["checks"] = list(checks.values())
        for check in checks.values():
            required(check, f"{ident} check {check['id']}", label=str, status=str, note=str, evidence=list)
            if check["status"] not in STATES:
                fail(f"{ident}: invalid check state")
            references(check["evidence"])
            if check["status"] == "complete":
                if screen["availability"] != "implemented":
                    fail(f"{ident}: unimplemented screen cannot receive delivery credit")
                if check["id"] == "release" and not release_ready:
                    fail(f"{ident}: shared release gates are still open")
                if check["id"] == "scope" and screen["remaining"]:
                    fail(f"{ident}: completed scope cannot have remaining work")
                if check["id"] == "tests" and not any(verified_test(ref) for ref in check["evidence"]):
                    fail(f"{ident}: completed tests need a quoted verification record in verified_tests frontmatter")
        done = sum(c["status"] == "complete" for c in checks.values())
        screen["completion"] = {"done": done, "total": len(CHECK_IDS),
                                "percent": round(100 * done / len(CHECK_IDS))}
        screen["work"] = [work_item(title) for title in screen.get("workItems", [])]
        if not screen["prompts"] or not set(screen["prompts"]) <= set(prompts):
            fail(f"{ident}: missing prompt reference")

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
        references(edge["evidence"])
    data["summary"] = {"screens": len(screens), "implemented": sum(s["availability"] == "implemented" for s in screens.values()),
                       "placeholder": sum(s["availability"] == "placeholder" for s in screens.values()),
                       "planned": sum(s["availability"] == "planned" for s in screens.values()),
                       "releaseClosed": sum(g["status"] == "complete" for g in gates.values()),
                       "releaseTotal": len(gates)}
    return data
