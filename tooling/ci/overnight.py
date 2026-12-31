"""Read-only planning report for agents. No GitHub mutation and no CI veto."""
from __future__ import annotations

import argparse
from collections import defaultdict
from datetime import datetime, timezone
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
REPO = "Forged-Sent/ForgedAndSentFitness"
sys.path.insert(0, str(ROOT / "tooling" / "site"))
from decisions import parse_record


def output(*args: str) -> str:
    return subprocess.run(args, cwd=ROOT, capture_output=True, check=True,
                          encoding="utf-8", timeout=60).stdout


def github(*args: str):
    return json.loads(output("gh", *args))


def gate(pr: dict) -> str:
    checks = [c for c in pr.get("statusCheckRollup") or [] if c.get("name") == "ci-gate"]
    if not checks:
        return "missing"
    # Draft and ready runs can share a SHA. A later failure must win.
    latest = max(checks, key=lambda c: c.get("startedAt") or "")
    if latest.get("status") != "COMPLETED":
        return "pending"
    if pr.get("mergedAt") and (latest.get("completedAt") or "9999") > pr["mergedAt"]:
        return "no pre-merge result"
    return (latest.get("conclusion") or "unknown").lower()


def overlaps(prs: list[dict], paths: list[str]) -> list[str]:
    owners = defaultdict(set)
    for pr in prs:
        for entry in pr["files"]:
            path = entry["path"]
            if path == "docs/architecture/CODE-MAP.md":
                continue  # historical generated output
            if paths and not any(path == p or path.startswith(p.rstrip("/") + "/") for p in paths):
                continue
            owners[path].add(pr["number"])
    return [f"{json.dumps(path)} in " + ", ".join(f"#{n}" for n in sorted(numbers))
            for path, numbers in sorted(owners.items(), key=lambda pair: (-len(pair[1]), pair[0]))
            if paths or len(numbers) > 1]


def drift(effective: list[dict], rulesets: list[dict]) -> list[str]:
    warnings = []
    types = {rule["type"] for rule in effective}
    for name in ("pull_request", "non_fast_forward", "deletion"):
        if name not in types:
            warnings.append(f"Missing protection: {name}")
    checks = [r["parameters"] for r in effective if r["type"] == "required_status_checks"]
    if not any(c["context"] == "ci-gate" and c.get("integration_id") == 15368
               for group in checks for c in group["required_status_checks"]):
        warnings.append("Required GitHub Actions ci-gate is missing or its source differs")
    if not any(group.get("strict_required_status_checks_policy") for group in checks):
        warnings.append("Loose checks: revalidate the integration result before merging risky work")
    if not any(r.get("parameters", {}).get("required_review_thread_resolution")
               for r in effective if r["type"] == "pull_request"):
        warnings.append("Thread resolution is a maintainer check")
    for rule in rulesets:
        if "bypass_actors" not in rule:
            warnings.append(f"Ruleset {rule['id']}: bypass permissions not visible")
        elif any(a.get("bypass_mode") == "always" for a in rule["bypass_actors"]):
            warnings.append(f"Ruleset {rule['id']}: unconditional bypass exists")
    return warnings


def built(data: dict) -> set[tuple[str, str]]:
    return {(screen["id"], item["label"]) for screen in data["screens"]
            for item in screen["items"] if item["state"] == "built"}


def weekly(base: str) -> None:
    old = output("git", "rev-list", "--first-parent", "-1", "--before=7 days ago", base).strip()
    if not old:
        print("Weekly comparison unavailable in this history.")
        return
    def items(sha):
        return built(json.loads(output("git", "show", f"{sha}:docs/architecture/explorer/page-flow.json")))
    before, now = items(old), items(base)
    print(f"Main, last 7 days: {len(now - before)} newly marked built, {len(before - now)} removed or renamed, "
          f"{len(now)} built now. Screen and label comparison, pending notes excluded.")
    for screen, label in sorted(now - before):
        print(f"  {screen}: {label}")


def inspect_github(paths: list[str], base: str) -> bool:
    remote = github("api", f"repos/{REPO}/commits/main")["sha"]
    if remote != base:
        print("WARNING: origin/main is stale. Refresh before using decision records.")
    common = "number,headRefName,headRefOid,statusCheckRollup"
    prs = github("pr", "list", "-R", REPO, "--limit", "100", "--json",
                 common + ",isDraft,baseRefName,mergeable,changedFiles,files,createdAt")
    app = [p for p in prs if any(f["path"].startswith(("mobile/", "firebase/", "functions/")) for f in p["files"])]
    drafts = sorted((p for p in app if p["isDraft"]), key=lambda p: p["createdAt"])
    if drafts:
        first = drafts[0]
        age = datetime.now(timezone.utc) - datetime.fromisoformat(first["createdAt"].replace("Z", "+00:00"))
        print(f"Oldest open app draft in sample: #{first['number']} opened {age.days} days ago.")
    print("App PRs with passing visible gate and no reported conflict (check threads, review and decisions):")
    print(", ".join(f"#{pr['number']} {pr['headRefOid'][:8]}" for pr in app
                    if pr["mergeable"] == "MERGEABLE" and gate(pr) == "success") or "None")
    print(f"Open PRs in sample: {len(prs)}. Shared paths indicate overlap, not a merge verdict.")
    if len(prs) == 100:
        print("Sample limited to 100 PRs.")
    for pr in prs:
        if pr["changedFiles"] > len(pr["files"]):
            print(f"#{pr['number']} incomplete file list")
    for line in overlaps(prs, paths)[:30]:
        print(line)
    for pr in prs:
        status = gate(pr)
        if pr["mergeable"] == "CONFLICTING" or status != "success":
            advice = ""
            if status == "missing" and pr["headRefName"].startswith("decision/"):
                advice = " · check for workflow approval"
            print(f"#{pr['number']} {pr['headRefOid'][:8]} {pr['mergeable']} gate={status}{advice}")
    merged = github("pr", "list", "-R", REPO, "--base", "main", "--state", "merged",
                    "--limit", "50", "--json", common + ",mergedAt")
    print("Merged PRs without visible passing evidence in the latest head rollup (sample of up to 50):")
    print(", ".join(f"#{pr['number']} {gate(pr)}" for pr in merged if gate(pr) != "success") or "None")
    rules = github("api", f"repos/{REPO}/rules/branches/main")
    ids = sorted({r["ruleset_id"] for r in rules})
    sets = [github("api", f"repos/{REPO}/rulesets/{int(i)}") for i in ids]
    for message in drift(rules, sets):
        print("Check:", message)
    return remote == base


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--github", action="store_true", help="read live PR overlaps and branch safeguards via gh")
    parser.add_argument("--path", action="append", default=[], help="focus on one file or directory (repeatable)")
    parser.add_argument("--requires", action="append", default=[], help="decision id needed by this case (repeatable)")
    args = parser.parse_args()
    try:
        base = output("git", "rev-parse", "--verify", "refs/remotes/origin/main").strip()
        print(f"Decision baseline: origin/main {base}. Confirm it is current before building.")
        weekly(base)
        for name in output("git", "ls-tree", "-r", "--name-only", base, "--", "docs/knowledge/batch/").splitlines():
            print("Pending reconciliation:", name)
        blocked = False
        for name in args.requires:
            if not re.fullmatch(r"\d{4}-\d{2}-\d{2}-[a-z0-9-]+", name):
                parser.error("Invalid decision id")
            try:
                record = parse_record(output("git", "show", f"{base}:docs/decisions/{name}.md"),
                                      f"decisions/{name}.md").values
                state = record["status"] if record["decision_id"] == name and record.get("practice") != "yes" else "invalid"
            except (subprocess.CalledProcessError, ValueError):
                state = "missing or invalid"
            print(f"{name}: {state}")
            blocked |= state != "decided"
        if args.github:
            if not inspect_github(args.path, base) and args.requires:
                return 1
        if blocked:
            print("Park only the dependent case. Continue with independent work.")
            return 2
        return 0
    except (OSError, subprocess.SubprocessError, ValueError, KeyError) as exc:
        print(f"NOT VERIFIED ({type(exc).__name__}). Continue independent local work.")
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
