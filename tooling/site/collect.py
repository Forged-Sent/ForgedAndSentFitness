#!/usr/bin/env python3
"""Read GitHub into an ignored site snapshot; never modify a Git checkout."""
from __future__ import annotations

import argparse
import base64
from datetime import datetime, timezone
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
from urllib.parse import quote

REPOSITORY = "Forged-Sent/ForgedAndSentFitness"
FIELDS = ("number,title,author,isDraft,headRefName,headRefOid,isCrossRepository,"
          "headRepository,headRepositoryOwner,createdAt,updatedAt,url,labels,"
          "reviewDecision,mergeable,statusCheckRollup,changedFiles")
MAX_PAGE_BYTES = 1_000_000


def same_repository(pr: dict) -> bool:
    owner, name = REPOSITORY.split("/")
    return (pr.get("isCrossRepository") is False
            and (pr.get("headRepositoryOwner") or {}).get("login", "").lower() == owner.lower()
            and (pr.get("headRepository") or {}).get("name", "").lower() == name.lower())


def doc_path(path: str) -> bool:
    parts = PurePosixPath(path).parts
    return (len(parts) > 1 and parts[0] == "docs" and "\\" not in path
            and not any(p.startswith(".") for p in parts)
            and not any(c in path for c in ':\x00\r\n')
            and not path.startswith("docs/knowledge/archive/")
            and path != "docs/knowledge/handoffs/TEMPLATE.md")


def gh(*args: str):
    result = subprocess.run(["gh", *args], check=True, capture_output=True,
                            text=True, encoding="utf-8")
    return json.loads(result.stdout)


def collect() -> dict:
    prs = gh("pr", "list", "--repo", REPOSITORY, "--state", "open",
             "--limit", "10000", "--json", FIELDS)
    if len(prs) >= 10000:
        raise ValueError("GitHub PR limit reached; refusing an incomplete snapshot")
    for pr in prs:
        pr["documents"] = {}
        pr["changed_docs"] = []
        if not same_repository(pr):
            continue
        number = int(pr["number"])
        sha = pr["headRefOid"]
        if not re.fullmatch(r"[0-9a-f]{40}", sha):
            raise ValueError(f"PR #{number}: invalid headRefOid")
        batches = gh("api", "--paginate", "--slurp", f"repos/{REPOSITORY}/pulls/{number}/files?per_page=100")
        files = [file for batch in batches for file in batch]
        if len(files) != pr["changedFiles"]:
            raise ValueError(f"PR #{number}: incomplete changed-files response")
        for file in files:
            name = file["filename"]
            if not doc_path(name):
                continue
            pr["changed_docs"].append({"path": name, "status": file["status"]})
            if file.get("previous_filename"):
                pr["changed_docs"][-1]["previous_filename"] = file["previous_filename"]
            if file["status"] not in {"added", "modified", "renamed", "copied"} or not name.endswith(".md"):
                continue
            blob = gh("api", f"repos/{REPOSITORY}/contents/{quote(name, safe='/')}?ref={sha}")
            if (blob.get("type") != "file" or blob.get("encoding") != "base64"
                    or blob.get("sha") != file["sha"] or blob.get("size", 0) > MAX_PAGE_BYTES):
                raise ValueError(f"PR #{number} {name}: changed during collection, oversized, or not a regular text file")
            data = base64.b64decode(blob["content"], validate=False)
            if len(data) > MAX_PAGE_BYTES:
                raise ValueError(f"PR #{number} {name}: exceeds page size limit")
            pr["documents"][name] = data.decode("utf-8-sig")
    return {"repository": REPOSITORY,
            "generated_at": datetime.now(timezone.utc).isoformat(), "pull_requests": prs}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    snapshot = collect()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(snapshot, ensure_ascii=False, indent=2) + "\n",
                           encoding="utf-8")
    print(f"Collected {len(snapshot['pull_requests'])} open pull requests into {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
