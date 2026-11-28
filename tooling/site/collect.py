#!/usr/bin/env python3
"""Read GitHub into an ignored site snapshot; never modify a Git checkout."""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import subprocess

REPOSITORY = "Forged-Sent/ForgedAndSentFitness"
FIELDS = ("number,title,author,isDraft,headRefName,headRefOid,isCrossRepository,"
          "headRepository,headRepositoryOwner,createdAt,updatedAt,url,labels,"
          "reviewDecision,mergeable,statusCheckRollup")


def gh(*args: str):
    result = subprocess.run(["gh", *args], check=True, capture_output=True,
                            text=True, encoding="utf-8")
    return json.loads(result.stdout)


def collect() -> dict:
    prs = gh("pr", "list", "--repo", REPOSITORY, "--state", "open",
             "--limit", "10000", "--json", FIELDS)
    if len(prs) >= 10000:
        raise ValueError("GitHub PR limit reached; refusing an incomplete snapshot")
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
