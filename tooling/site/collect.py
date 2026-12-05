#!/usr/bin/env python3
"""Read GitHub into an ignored site snapshot; never modify a Git checkout."""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "decide"))
import answers as answer_rules  # noqa: E402
import people as people_rules  # noqa: E402
import records as record_reader  # noqa: E402

REPOSITORY = "Forged-Sent/ForgedAndSentFitness"
FIELDS = ("number,title,author,isDraft,headRefName,headRefOid,isCrossRepository,"
          "headRepository,headRepositoryOwner,createdAt,updatedAt,url,labels,"
          "reviewDecision,mergeable,statusCheckRollup,changedFiles")
MAX_PAGE_BYTES = 1_000_000
BLOB_BATCH_SIZE = 25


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


def collect_documents(pr: dict) -> None:
    """Fetch pinned text in bounded batches, without checking out PR code."""
    number = int(pr["number"])
    sha = pr["headRefOid"]
    if not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise ValueError("invalid headRefOid")
    batches = gh("api", "--paginate", "--slurp", f"repos/{REPOSITORY}/pulls/{number}/files?per_page=100")
    files = [file for batch in batches for file in batch]
    if len(files) != pr["changedFiles"]:
        raise ValueError("incomplete changed-files response (GitHub caps this at 3,000 files)")
    documents = []
    for file in files:
        name = file["filename"]
        if not doc_path(name):
            previous = file.get("previous_filename", "")
            if file["status"] == "renamed" and doc_path(previous):
                pr["changed_docs"].append({"path": previous, "status": "removed"})
            continue
        change = {"path": name, "status": file["status"]}
        if file.get("previous_filename"):
            change["previous_filename"] = file["previous_filename"]
        pr["changed_docs"].append(change)
        if file["status"] in {"added", "modified", "renamed", "copied"} and name.endswith(".md"):
            documents.append(file)
    owner, name = REPOSITORY.split("/")
    for start in range(0, len(documents), BLOB_BATCH_SIZE):
        batch = documents[start:start + BLOB_BATCH_SIZE]
        fields = " ".join(
            f"b{i}: object(expression: {json.dumps(sha + ':' + file['filename'])}) "
            "{ ... on Blob { oid byteSize isBinary isTruncated text } }"
            for i, file in enumerate(batch))
        query = f"query {{ repository(owner: {json.dumps(owner)}, name: {json.dumps(name)}) {{ {fields} }} }}"
        response = gh("api", "graphql", "-f", "query=" + query)
        if response.get("errors") or not (response.get("data") or {}).get("repository"):
            raise ValueError("GitHub could not return the pinned document batch")
        for i, file in enumerate(batch):
            blob = response["data"]["repository"].get(f"b{i}") or {}
            text = blob.get("text")
            if (blob.get("oid") != file["sha"] or blob.get("isBinary") is not False
                    or blob.get("isTruncated") is not False or not isinstance(text, str)
                    or blob.get("byteSize", MAX_PAGE_BYTES + 1) > MAX_PAGE_BYTES):
                raise ValueError(f"{file['filename']}: changed during collection, oversized, or not complete UTF-8 text")
            if len(text.encode("utf-8")) != blob["byteSize"]:
                raise ValueError(f"{file['filename']}: incomplete UTF-8 text")
            pr["documents"][file["filename"]] = text.lstrip("\ufeff")


def collect_answers(api=None) -> list[dict]:
    """Open answers posted from the Decide page, from people with the Triage role or higher.

    The role is asked of GitHub here, each time, for each person. An answer from anyone
    else is dropped at this point, so the site never holds it, shows it or counts it.
    What a person typed is kept as text and is never run or used as a path.
    """
    api = api or answer_rules.GitHub(REPOSITORY)
    team: dict[str, bool] = {}
    kept = []
    for issue in api.answers():
        login = answer_rules.author(issue)
        fields = answer_rules.parse_body(issue.get("body"))
        if not login or not fields or answer_rules.LABEL_ANSWER not in answer_rules.labels(issue):
            continue
        if login not in team:
            team[login] = answer_rules.is_team(api.permission(login))
        if not team[login]:
            continue
        kept.append({"number": int(issue["number"]), "author": login, "created_at": str(issue.get("created_at", "")),
                     # The option is compared with the record's full wording later: it is never cut here.
                     "question": fields["question"][:200], "option": fields["option"], "note": fields["note"]})
    return kept


def collect_people(root: Path | None = None, api=None) -> dict:
    """Whether each name that may be asked is a collaborator, asked of GitHub at build time.

    The names come from main's people file and the ``ask`` field of its open records. A team
    is not asked about: the workflow's token cannot read an organisation's teams, so a team
    is checked only for being one of this organisation. Nothing here mentions anyone.
    """
    root = root or Path(__file__).resolve().parents[2]
    api = api or answer_rules.GitHub(REPOSITORY)
    config = people_rules.load(root)
    asked = []
    for path in sorted((root / "docs/decisions").glob("*.md")):
        record = record_reader.read(path.read_text(encoding="utf-8"), path.name)
        if record and record["status"] == "open":
            asked.append(record["ask"])
    names = people_rules.everyone(config, asked)
    return {"states": people_rules.check(names, REPOSITORY.split("/")[0], api.is_collaborator,
                                         people_rules.teams_named(config))}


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
        try:
            collect_documents(pr)
        except (ValueError, subprocess.CalledProcessError) as error:
            # A failed proposal must not freeze publication of trusted main.
            # Do not expose gh's command/stderr (which may include response data).
            pr["proposal_error"] = ("GitHub document request failed" if isinstance(error, subprocess.CalledProcessError)
                                    else str(error))
            pr["documents"] = {}
    snapshot = {"repository": REPOSITORY, "generated_at": datetime.now(timezone.utc).isoformat(), "pull_requests": prs}
    try:
        snapshot["answers"] = collect_answers()
    except (subprocess.CalledProcessError, OSError, ValueError, KeyError, TypeError):
        # The site still builds. It shows no answers and says they could not be read.
        snapshot["answers"], snapshot["answers_error"] = [], True
    try:
        snapshot["people"] = collect_people()
    except Exception:  # noqa: BLE001 - a report: whatever stops it, the site still builds and says so
        # The site still builds. Needs your attention says the names could not be checked.
        snapshot["people"] = {"error": True}
    return snapshot


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    snapshot = collect()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(snapshot, ensure_ascii=False, indent=2) + "\n",
                           encoding="utf-8")
    print(f"Collected {len(snapshot['pull_requests'])} open pull requests and "
          f"{len(snapshot['answers'])} team answers into {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
