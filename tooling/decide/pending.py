"""Open questions whose record is only in an open pull request, not on main yet.

The Decide page shows them and takes answers to them, and the answer scripts check an
answer against them, so a question can be talked over while its wording waits for a
merge. Only a branch of this repository counts: anyone can open a pull request from a
fork, but only the team can push a branch here. The record on main always wins: an id
main has is never taken from a pull request. Nothing here decides anything; a decision
is still written only into a record on main.

Python 3.11+, stdlib only.
"""
from __future__ import annotations

import subprocess
from pathlib import PurePosixPath
from urllib.parse import quote

import records as record_reader

FOLDER = "docs/decisions"


def is_record_path(path: str) -> bool:
    name = PurePosixPath(path).name
    return (PurePosixPath(path).parent.as_posix() == FOLDER and name.endswith(".md")
            and name not in ("README.md", "TEMPLATE.md"))


def from_documents(pulls: list[dict], main_ids: set[str]) -> dict[str, dict]:
    """{id: question} from pull requests given as {'number', 'documents': {path: text}}.

    A question is shaped as an answer check needs it, plus the record's words and the
    numbers of every pull request it is in. The same record in several pull requests is
    one question, with the words of the newest of them.
    """
    found: dict[str, dict] = {}
    for pr in sorted(pulls, key=lambda p: int(p.get("number", 0)) if type(p.get("number")) is int else 0):
        if pr.get("proposal_error") or type(pr.get("number")) is not int:
            continue
        for path, text in sorted((pr.get("documents") or {}).items()):
            if not is_record_path(path) or not isinstance(text, str):
                continue
            record = record_reader.read(text, path)
            if (not record or record["status"] != "open" or record["practice"]
                    or not record_reader.DECISION_ID.fullmatch(record["id"]) or record["id"] in main_ids):
                continue
            numbers = (found.get(record["id"]) or {}).get("numbers", []) + [pr["number"]]
            found[record["id"]] = {"id": record["id"], "path": path, "title": record["title"], "code": record["code"],
                                   "options": record["options"], "detail": "\n".join(record["context"]),
                                   "affects": record["affects"], "practice": False, "aliases": [],
                                   "kind": "record", "pending": True, "numbers": numbers}
    return found


def main_ids(data: dict) -> set[str]:
    """Every id main's questions and decided records answer to."""
    return ({name for q in data["questions"] for name in [q["id"], *q.get("aliases", [])]}
            | {name for r in data["decided"] for name in [r["id"], *r.get("aliases", [])]})


def from_github(api, data: dict) -> dict[str, dict]:
    """The same, read from GitHub now: each open pull request from a branch of this repository.

    A pull request whose files cannot be read is left out, as the site leaves it out.
    """
    pulls = []
    for pull in api.open_pulls():
        head = pull.get("head") or {}
        if (head.get("repo") or {}).get("full_name", "").casefold() != api.repository.casefold():
            continue
        if type(pull.get("number")) is not int or not isinstance(head.get("sha"), str):
            continue
        try:
            documents = {f["filename"]: api.file_text(f["filename"], head["sha"])
                         for f in api.pull_files(pull["number"])
                         if is_record_path(str(f.get("filename", ""))) and f.get("status") != "removed"}
        except (subprocess.CalledProcessError, ValueError, KeyError, TypeError):
            continue
        pulls.append({"number": pull["number"], "documents": documents})
    return from_documents(pulls, main_ids(data))


def where(question: dict) -> str:
    """'pull request #12' or 'pull requests #12 and #15', for a reply."""
    numbers = [f"#{n}" for n in question.get("numbers") or []]
    if len(numbers) == 1:
        return f"pull request {numbers[0]}"
    return "pull requests " + ", ".join(numbers[:-1]) + " and " + numbers[-1]

