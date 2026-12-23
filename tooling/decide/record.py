#!/usr/bin/env python3
"""Turn an answer the maintainer accepted into a pull request that records it.

Run by decision-record.yml, twice. ``accept`` runs in a job that can only write to issues:
it decides whether anything is to be recorded, and says why not when it is not. ``record``
runs only after that, in the one job that can push: it checks everything again against
main, changes one record under ``docs/decisions/``, pushes the branch
``decision/<record id>`` and opens a pull request. It never merges, and nothing is decided
until the maintainer merges that pull request.

An answer is recorded when the maintainer added the label ``decision-accepted`` to it, or
when the answer is the maintainer's own. Who added the label comes from GitHub's own event
and its record of the issue; each person's role is asked of GitHub at the time. What is
recorded is the answer as it read when he accepted it: an answer changed since then is
refused, in both jobs and once more just before anything is pushed.

What a person typed is data. The question and the choice are looked up in the questions of
this checkout, and only that list names a file. A note is copied into the record as quoted
text inside a fenced block, every line marked, so it cannot become a heading, a choice or
a field. Nothing typed reaches a command, a path, a branch name, a commit message or the
pull request's description.

Python 3.11+, stdlib only.
"""
from __future__ import annotations

import base64
import copy
from dataclasses import dataclass
import hashlib
from datetime import datetime, timezone
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import answers  # noqa: E402
import questions as question_source  # noqa: E402
import records  # noqa: E402
import pending as pending_source  # noqa: E402
import reply  # noqa: E402

DECISIONS_DIR = "docs/decisions/"
RECORD_PATH = re.compile(r"docs/decisions/(\d{4}-\d{2}-\d{2}-[a-z0-9]+(?:-[a-z0-9]+)*)\.md\Z")
ITEM = re.compile(r"[a-z0-9]+(?:-[a-z0-9]+)*\Z")
BRANCH_PREFIX = "decision/"
WORKFLOW = "decision-record.yml"
FAMILY = "decide-record"
COMMITTER = ("github-actions[bot]", "41898282+github-actions[bot]@users.noreply.github.com")
SETTING = ("**Settings**, then **Actions**, then **General**; under \"Workflow permissions\", tick "
           "**Allow GitHub Actions to create and approve pull requests** and press **Save**")
OWN_AGAIN = "If the answer is your own, close it and post it again from the card instead."


class Refused(Exception):
    """This script will not go on. The message is its own words and is safe to print."""


# ---------------------------------------------------------------- who accepted, and what

TIME = re.compile(r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z\Z")
DIGEST = re.compile(r"[0-9a-f]{64}:[0-9a-f]{64}\Z")


def acceptance(api, number: int, sleep=time.sleep, tries: int = 4) -> tuple[str, str] | None:
    """Who put the accepting label on as it stands now, and when, as GitHub's record of the issue says.

    The label's latest event has to be an addition. None when it is a removal, or when GitHub
    shows no such event after a few tries: the caller then records nothing.
    """
    for attempt in range(tries):
        events = [event for event in api.events(number)
                  if event.get("event") in ("labeled", "unlabeled") and (event.get("label") or {}).get("name") == answers.LABEL_ACCEPTED]
        events.sort(key=lambda event: (str(event.get("created_at", "")), event.get("id", 0)))
        if events and events[-1].get("event") == "labeled":
            login, when = (events[-1].get("actor") or {}).get("login"), events[-1].get("created_at")
            if isinstance(login, str) and answers.LOGIN.fullmatch(login) and isinstance(when, str) and TIME.fullmatch(when):
                return login, when
            return None
        if attempt + 1 < tries:
            sleep(2)
    return None


def digest(issue: dict) -> str:
    """A fixed-format mark of the answer's text as it was read, to tell whether it changed since."""
    return hashlib.sha256((issue.get("body") or "").replace("\r\n", "\n").encode("utf-8")).hexdigest()


def asked(question: dict) -> str:
    """The same kind of mark for the question as it was read: its name, its words and its choices."""
    # `wording` is the builder's mark of the question's full text; `detail` is only what a card shows of it.
    read = {"id": question["id"], "title": question.get("title") or "", "detail": question.get("detail") or "",
            "wording": question.get("wording") or "",
            "options": [[option["key"], option["text"]] for option in question.get("options") or []]}
    return hashlib.sha256(json.dumps(read, sort_keys=True, ensure_ascii=True).encode("utf-8")).hexdigest()


def mark(go: dict) -> str:
    """What the first job hands to the second: the answer's mark and the question's."""
    return f"{go['digest']}:{go['asked']}"


def accepted_as_read(handed: str, again: dict) -> dict | None:
    """None when the second job reads what the first job checked. Otherwise the refusal to reply with."""
    if not DIGEST.fullmatch(handed or "") or handed.split(":")[0] != again["digest"]:
        return EDITED
    if handed.split(":")[1] != again["asked"]:
        return QUESTION_CHANGED
    return None


def refuse(status: str, text: str) -> dict:
    return {"kind": "refuse", "marker": f"{FAMILY}:{status}", "text": text}


NOT_HIM = refuse("not-admin", (
    f"The label `{answers.LABEL_ACCEPTED}` was added by someone other than Chad, so nothing is recorded. "
    "Only Chad can accept an answer.\n\n"
    "Chad: to accept this answer, remove the label and add it again yourself."))
EDITED = refuse("edited", (
    "This answer was changed after Chad accepted it, so nothing is recorded.\n\n"
    f"Chad: read it again. To accept it as it reads now, take the label `{answers.LABEL_ACCEPTED}` off and add it again. "
    f"If the answer is your own, add the label `{answers.LABEL_ACCEPTED}` to it once it reads as you mean it, "
    "or close it and post it again from the card."))


def plan(api, number: int, action: str, label: str, sender: str, load, sleep=time.sleep) -> dict:
    """What to do about one event: {'kind': 'ignore' | 'refuse' | 'go', ...}.

    ``sender`` is who caused the event, as GitHub's own event says: the person who added the
    label, or who opened the issue. Each role is asked of GitHub here.
    """
    issue = api.issue(number)
    if (not isinstance(issue, dict) or "pull_request" in issue or issue.get("state") != "open"
            or answers.LABEL_ANSWER not in answers.labels(issue)):
        return {"kind": "ignore", "why": "not an open answer from the Decide page"}
    login = answers.author(issue)
    if not login:
        return {"kind": "ignore", "why": "the answer has no readable author"}
    him = answers.MAINTAINER.casefold()
    if action == "opened":
        # His own answer needs no label. Anyone else's waits for him; the reply workflow answers them.
        if login.casefold() != him or sender.casefold() != him or not answers.is_admin(api.permission(login)):
            return {"kind": "ignore", "why": "a new answer that is not the maintainer's own"}
        own, since = True, None
    elif action == "labeled":
        if label != answers.LABEL_ACCEPTED or answers.LABEL_ACCEPTED not in answers.labels(issue):
            return {"kind": "ignore", "why": "not the label that accepts an answer"}
        # The maintainer and nobody else: his name, and the admin role as GitHub gives it now.
        if sender.casefold() != him or not answers.is_admin(api.permission(sender)):
            return NOT_HIM
        found = acceptance(api, number, sleep)
        if found is None:
            raise Refused("GitHub does not show the label as added and still there; nothing is recorded")
        if found[0].casefold() != him:
            # He added it, and since then someone took it off and put it back.
            return NOT_HIM
        own, since = login.casefold() == him, found[1]
    else:
        return {"kind": "ignore", "why": "not an event that records anything"}
    if not answers.is_team(api.permission(login)):
        return refuse("not-on-the-team", (
            "This answer cannot be accepted. Its author is not on the project team, and only the team's answers count.\n\n"
            "Chad: if you agree with it, post your own answer from the question's card. Your own answer is recorded without a label."))
    # What he accepted is the text as it stood when he added the label, or when he posted it.
    times = api.edit_times(number)
    edited = times.get("lastEditedAt")
    # His own answer has no label to date it by, so any edit GitHub records refuses it, one in the
    # second it was posted included. He can still accept it as it reads now by adding the label.
    if edited and (since is None or edited >= since):
        return EDITED
    data = load()
    known, decided = question_source.by_id(data), question_source.decided_ids(data)
    fields = answers.parse_body(issue.get("body"))
    status, question, key = answers.check(fields, known, decided)
    if status == "already-decided":
        record = reply.decided_record(data, fields["question"])
        return refuse(f"already-decided:{record['id']}", (
            f"This answer cannot be recorded. Its question is already decided: **{record['title']}**\n\n"
            f"{reply.record_url(record['id'])}\n\n"
            "To change a decision, a new record replaces the old one. That is written with prompt P17, not from an answer."))
    if status == "unknown-question":
        waiting = pending_source.from_github(api, data).get(fields["question"])
        if waiting:
            return refuse(f"pending:{waiting['id']}", (
                f"This answer cannot be recorded yet. Its question's wording is still in {pending_source.where(waiting)}, "
                "not on main, so there is no record on main to write it into.\n\nNothing was changed. "
                f"Chad: once that pull request merges, add the label `{answers.LABEL_ACCEPTED}` to this answer "
                "(take it off first if it is already there), and it is recorded then."))
    if status != "ok":
        why = {"not-the-form": "it is no longer in the three boxes the form writes",
               "unknown-question": "the name in its **Question** box is not an open question",
               "unknown-option": "its **Your answer** box does not match any of the question's choices",
               "changed-option": "the wording of that choice has changed since the answer was written",
               "note-needed": "the question has no written choices, so the note is the answer, and the note is empty"}[status]
        return refuse(status, f"This answer cannot be recorded: {why}.\n\nNothing was changed. A fresh answer posted from the "
                              f"question's card can be accepted instead: {reply.PAGE}")
    _, newer = reply.others(api, issue, login, question, known, decided)
    if newer:
        return refuse(f"replaced:{newer[-1]}", (
            f"This answer cannot be recorded. Its author has a newer answer to the same question, #{newer[-1]}, "
            "and a person's newest answer is the one that counts.\n\nChad: accept that one instead."))
    return {"kind": "go", "issue": issue, "number": int(issue["number"]), "login": login, "own": own,
            "question": question, "key": key, "note": fields["note"], "data": data, "digest": digest(issue),
            "asked": asked(question)}


def same(first: dict, again: dict) -> bool:
    """Whether a second look at the answer found what the first one did."""
    return (again.get("kind") == "go" and again["digest"] == first["digest"] and again.get("asked") == first.get("asked")
            and again["key"] == first["key"]
            and again["question"]["id"] == first["question"]["id"] and again["login"] == first["login"])


QUESTION_CHANGED = refuse("question-changed", (
    "The question was changed on `main` after Chad accepted this answer, so nothing is recorded.\n\n"
    "Chad: read the question again on the Decide page. To accept this answer for the question as it reads now, "
    f"take the label `{answers.LABEL_ACCEPTED}` off and add it again. " + OWN_AGAIN))


# ---------------------------------------------------------------- the change to one record

@dataclass(frozen=True)
class Change:
    record_id: str
    path: str
    text: str
    decides: bool
    new: bool
    title: str


def quoted(note: str) -> str:
    """What a person typed, as text that stays text: fenced, and every line marked.

    A fenced block shows it as typed, with no link, picture or HTML. The mark at the start
    of every line means no line of it can begin a heading, a lettered choice, a field or a
    closing fence, for this project's own readers as well as for Markdown.
    """
    longest = max((len(run) for run in re.findall(r"`+", note)), default=0)
    fence = "`" * max(3, longest + 1)
    # Every character any reader could take for the end of a line ends a line here, so that
    # no part of the note can turn up later as a line without the mark.
    return "\n".join([fence, *[("> " + line).rstrip() for line in (note.splitlines() or [""])], fence])


def set_fields(text: str, updates: dict[str, str]) -> str:
    """Set one-line fields in the front matter, keeping every other line as it is."""
    if not text.startswith("---\n"):
        raise Refused("the record has no front matter")
    header, separator, body = text[4:].partition("\n---\n")
    if not separator:
        raise Refused("the record's front matter is not closed")
    lines, done = header.split("\n"), set()
    for index, line in enumerate(lines):
        match = re.fullmatch(r"([a-z_]+):.*", line)
        if match and match[1] in updates and match[1] not in done:
            lines[index] = f"{match[1]}: {updates[match[1]]}".rstrip()
            done.add(match[1])
    lines += [f"{key}: {value}".rstrip() for key, value in updates.items() if key not in done]
    return "---\n" + "\n".join(lines) + "\n---\n" + body


def section_span(text: str, name: str) -> tuple[int, int, bool]:
    """Where the text under a heading starts and ends, and whether another section follows."""
    found = list(records._HEADING.finditer(records._outside_fences(text)))
    for index, match in enumerate(found):
        if match[1] == name:
            last = index + 1 == len(found)
            return match.end(), (len(text) if last else found[index + 1].start()), not last
    raise Refused(f"the record has no {name} section")


def replace_section(text: str, name: str, content: str) -> str:
    start, end, more = section_span(text, name)
    return text[:start] + "\n\n" + content.strip("\n") + ("\n\n" if more else "\n") + text[end:]


def append_to_section(text: str, name: str, extra: str) -> str:
    start, end, _ = section_span(text, name)
    return replace_section(text, name, text[start:end].strip("\n") + "\n\n" + extra)


def answer_url(repository: str, number: int) -> str:
    return f"https://github.com/{repository}/issues/{int(number)}"


def credit(go: dict, today: str, link: str) -> str:
    if go["own"]:
        return f"The maintainer's own answer, [answer {go['number']}]({link}), given on {today}."
    return f"Proposed by {go['login']} in [answer {go['number']}]({link}). Accepted by the maintainer on {today}."


def source_line(go: dict, today: str, link: str) -> str:
    how = "which the maintainer posted himself" if go["own"] else f"which {go['login']} posted and the maintainer accepted"
    return (f"Recorded on {today} by the workflow `{WORKFLOW}` from [answer {go['number']}]({link}), {how}. "
            "It is decided only once the pull request that carries this change is merged.")


def answer_section(go: dict, today: str, link: str) -> str:
    question, key, note = go["question"], go["key"], go["note"]
    whose = "His" if go["own"] else f"The note {go['login']} wrote with it"
    if key == records.NOTE:
        who = "The maintainer wrote" if go["own"] else f"{go['login']} wrote"
        tail = f"Given on {today}." if go["own"] else f"Accepted by the maintainer on {today}."
        return f"The answer was given in words. {who}, in [answer {go['number']}]({link}):\n\n{quoted(note)}\n\n{tail}"
    text = next(option["text"] for option in question["options"] if option["key"] == key)
    parts = [f"**{key}.** {text}", credit(go, today, link)]
    if note:
        parts.append(f"{whose + ' note' if go['own'] else whose}, as typed:\n\n{quoted(note)}")
    return "\n\n".join(parts)


def open_note(go: dict, today: str, link: str) -> str:
    said = records.SPECIAL[go["key"]]
    who = "the maintainer" if go["own"] else go["login"]
    accepted = "" if go["own"] else ", and the maintainer accepted that"
    need = ("The choices above need another look." if go["key"] == records.NONE
            else "Something is missing from what is written above.")
    parts = [f"Open note, {today}: {who} answered \"{said}\" in [answer {go['number']}]({link}){accepted}. "
             f"Nothing is decided. {need}"]
    if go["note"]:
        parts.append(f"What {who} wrote, as typed:\n\n{quoted(go['note'])}")
    return "\n\n".join(parts)


def new_record(go: dict, today: str, link: str) -> tuple[str, str]:
    """A record for an Atlas item that had none, in the Atlas's own wording. (id, text)"""
    question = go["question"]
    item = question["blockers"][0] if len(question.get("blockers", [])) == 1 else ""
    if not ITEM.fullmatch(item):
        raise Refused("the question names no single Atlas item to write a record for")
    record_id = f"{today}-{item}"
    affects = ", ".join(entry["id"] for entry in question.get("affected", []) if entry["kind"] == "contract") or "process"
    detail = (question.get("detail") or "").strip()
    text = "\n".join([
        "---", "kind: decision", f"decision_id: {record_id}", "title: " + json.dumps(question["title"], ensure_ascii=False),
        "status: decided", f"decided_on: {today}", "decided_by: maintainer",
        f"recorded_from: answer {go['number']} from the Decide page, accepted {today}",
        f"affects: {affects}", "supersedes: none", "option: note", f"proposed_by: {go['login']}",
        f"answer_number: {go['number']}", f"atlas_item: {item}", "---", "",
        "## Question", "", question["title"], *(["", detail] if detail and detail != question["title"] else []), "",
        f"This question had no record and no written choices. It is the item `{item}` of the Atlas inventory, "
        "[page-flow.json](../architecture/explorer/page-flow.json), in the Atlas's own wording.", "",
        "## Answer", "", answer_section(go, today, link), "",
        "## Consequences", "",
        "Not written yet. The pull request that recorded this answer lists what the Atlas ties to the question. "
        "Each of those files is brought into line with prompt P18, and named in this record's `updated` field as it is.", "",
        "## Source", "", source_line(go, today, link), ""])
    return record_id, text


def build_change(root: Path, go: dict, today: str, repository: str) -> Change:
    """The whole new text of one record. Nothing is written here."""
    question, key = go["question"], go["key"]
    link = answer_url(repository, go["number"])
    decides = key not in (records.NONE, records.MORE)
    if question.get("path"):
        match = RECORD_PATH.fullmatch(question["path"])
        if not match or match[1] != question["id"]:
            raise Refused("the question's record is not a file this script may change")
        path, record_id = question["path"], match[1]
        before = record_file(root, path).read_text(encoding="utf-8").replace("\r\n", "\n").lstrip("﻿")
        if decides:
            # recorded_from stays: it says where the question came from. Where the answer came
            # from goes in the new fields and under Source.
            text = set_fields(before, {
                "status": "decided", "decided_on": today,
                "option": key if key != records.NOTE else "note", "proposed_by": go["login"], "answer_number": str(go["number"])})
            text = replace_section(text, "Answer", answer_section(go, today, link))
            text = append_to_section(text, "Source", source_line(go, today, link))
        else:
            text = append_to_section(before, "Question", open_note(go, today, link))
        new = False
    else:
        if not decides:
            raise Refused("a question with no record takes an answer in words only")
        record_id, text = new_record(go, today, link)
        path, before, new = f"{DECISIONS_DIR}{record_id}.md", "", True
        if record_file(root, path).exists():
            raise Refused("a record with that name already exists")
    check_change(before, text, path, go, decides, new)
    return Change(record_id, path, text, decides, new, question["title"])


def check_change(before: str, text: str, path: str, go: dict, decides: bool, new: bool) -> None:
    """The new text is a valid record that says what was meant, and the typed note added nothing else."""
    sys.path.insert(0, str(HERE.parent / "site"))
    import decisions as validator
    try:
        validator.parse_record(text, path)
    except ValueError as error:
        raise Refused(f"the changed record would not be a valid record: {error}") from error
    after = records.read(text, path)
    if after is None or after["status"] != ("decided" if decides else "open"):
        raise Refused("the changed record does not have the status it should")
    if after["proposedBy"] != (go["login"] if decides else after["proposedBy"]):
        raise Refused("the changed record does not name who proposed the answer")
    if new:
        if after["options"] or after["atlasItem"] != go["question"]["blockers"][0]:
            raise Refused("the new record does not read as written")
        return
    old = records.read(before, path)
    kept = ("Consequences",) + (("Question",) if decides else ("Answer", "Source"))
    old_parts, new_parts = records.sections(split_body(before)), records.sections(split_body(text))
    if set(old_parts) != set(new_parts) or any(old_parts[name] != new_parts[name] for name in kept):
        raise Refused("the change reached a section it should not have")
    if [o["key"] + o["text"] for o in old["options"]] != [o["key"] + o["text"] for o in after["options"]]:
        raise Refused("the change altered the question's choices")
    if not decides and (after["answer"] != old["answer"] or front(before) != front(text)):
        raise Refused("an open note changed more than the Question section")


def split_body(text: str) -> str:
    return records.split(text)[1]


def front(text: str) -> str:
    return text[4:].partition("\n---\n")[0]


# ---------------------------------------------------------------- git, in a checkout of main

def git(root: Path, *args: str, env: dict | None = None) -> str:
    result = subprocess.run(["git", *args], cwd=root, check=True, capture_output=True, text=True, encoding="utf-8",
                            env={**os.environ, "GIT_TERMINAL_PROMPT": "0", **(env or {})})
    return result.stdout


def changed_paths(root: Path) -> list[str]:
    """Every path that differs from the commit checked out, tracked or not."""
    entries = git(root, "status", "--porcelain=v1", "-z", "--untracked-files=all").split("\0")
    paths, skip = [], False
    for entry in entries:
        if skip or not entry:
            skip = False
            continue
        paths.append(entry[3:])
        skip = entry[0] in "RC" or entry[1] in "RC"
        if skip:
            paths.append("(a renamed or copied file)")
    return sorted(paths)


def only_the_record(paths: list[str], change: Change) -> None:
    """Fail unless the one thing that changed is this record, under docs/decisions/."""
    if paths != [change.path] or not change.path.startswith(DECISIONS_DIR) or not RECORD_PATH.fullmatch(change.path):
        outside = [path for path in paths if path != change.path][:5]
        raise Refused(f"refusing to push: more than the one record changed ({len(paths)} paths; others: {outside})")


def record_file(root: Path, path: str) -> Path:
    """The record's file in this checkout, refused if any part of its path is a link that leads elsewhere."""
    if not RECORD_PATH.fullmatch(path):
        raise Refused("the question's record is not a file this script may change")
    target = root / path
    if target.is_symlink() or target.resolve() != root.resolve().joinpath(*path.split("/")):
        raise Refused("the record's path leads outside docs/decisions; nothing was read or written")
    return target


def commit(root: Path, change: Change, number: int) -> str:
    """Write the record, check that nothing else changed, and commit it. Returns the commit it was made on."""
    base = git(root, "rev-parse", "HEAD").strip()
    target = record_file(root, change.path)
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(change.text, encoding="utf-8", newline="\n")
    only_the_record(changed_paths(root), change)
    git(root, "add", "--", change.path)
    what = "Record decision" if change.decides else "Open note on"
    git(root, "-c", f"user.name={COMMITTER[0]}", "-c", f"user.email={COMMITTER[1]}", "-c", "commit.gpgsign=false", "commit", "--quiet",
        "-m", f"{what} {change.record_id} from answer {int(number)}")
    # Once more, on what will be pushed.
    only_the_record(sorted(filter(None, git(root, "diff", "--name-only", "-z", base, "HEAD").split("\0"))), change)
    if changed_paths(root):
        raise Refused("refusing to push: the checkout is not clean after the commit")
    return base


def push(root: Path, branch: str, token: str) -> None:
    """Push the commit to the branch this run has just made. Never forced: a branch that moved stops it."""
    if not re.fullmatch(r"decision/\d{4}-\d{2}-\d{2}-[a-z0-9]+(?:-[a-z0-9]+)*", branch):
        raise Refused("not a branch this script may push")
    env = {}
    if token:
        # The same header actions/checkout would have stored, given to this one command and kept nowhere.
        basic = base64.b64encode(f"x-access-token:{token}".encode()).decode()
        env = {"GIT_CONFIG_COUNT": "1", "GIT_CONFIG_KEY_0": "http.https://github.com/.extraheader",
               "GIT_CONFIG_VALUE_0": f"AUTHORIZATION: basic {basic}"}
    try:
        git(root, "push", "--quiet", "origin", f"HEAD:refs/heads/{branch}", env=env)
    except subprocess.CalledProcessError as error:
        # Git's own message can repeat the address; it never holds the header.
        raise Refused("the push was refused: " + " ".join((error.stderr or "").split())[:300]) from None


# ---------------------------------------------------------------- the pull request

def closing(api, go: dict, change: Change) -> list[int]:
    """The answers this pull request closes when it merges."""
    if not change.decides:
        return [go["number"]]
    data = go["data"]
    known, decided = question_source.by_id(data), question_source.decided_ids(data)
    team: dict[str, bool] = {}
    numbers = {go["number"]}
    for issue in api.answers():
        login = answers.author(issue)
        status, question, _ = answers.check(answers.parse_body(issue.get("body")), known, decided)
        if not login or status != "ok" or question is not go["question"]:
            continue
        if login not in team:
            team[login] = answers.is_team(api.permission(login))
        if team[login]:
            numbers.add(int(issue["number"]))
    return sorted(numbers)


def pull_title(change: Change) -> str:
    title = " ".join(change.title.split())
    return ("Decision: " if change.decides else "Open note on: ") + (title if len(title) <= 180 else title[:177] + "...")


def pull_body(go: dict, change: Change, closes: list[int], repository: str) -> str:
    question, key = go["question"], go["key"]
    link = answer_url(repository, go["number"])
    if key == records.NOTE:
        answer = "Given in words. Read it in the record's Answer section, under **Files changed**. It is not repeated here."
    elif change.decides:
        answer = f"**{key}.** " + next(option["text"] for option in question["options"] if option["key"] == key)
    else:
        answer = f"\"{records.SPECIAL[key]}\". This decides nothing: it adds a dated open note to the record's Question section."
    who = (f"The maintainer's own answer, {link}" if go["own"]
           else f"Proposed by {go['login']} in {link}, accepted by the maintainer with the label `{answers.LABEL_ACCEPTED}`")
    lines = [
        "## Summary", "",
        f"**Question:** {question['title']}", "",
        f"**Answer:** {answer}", "",
        f"**Who:** {who}.", "",
        f"**Record:** `{change.path}`" + (" (new, written from the Atlas item's wording)" if change.new else ""), "",
        "This pull request was opened by the workflow `decision-record.yml`. It changes that one file and nothing else. "
        "No AI model wrote any of it. **Nothing is decided until you merge it**, and closing it without merging leaves the question open.", "",
    ]
    if question.get("practice"):
        lines += ["**This is the practice question.** Nothing depends on it. To reset it, press **Close pull request** without merging, "
                  "then **Delete branch**, and close the practice answers. Merging it would mark the practice record decided and take "
                  "the practice card off the Decide page.", ""]
    if go["note"]:
        lines += ["The answer came with a note. The note is copied into the record as quoted text. Read it before you merge: "
                  "after the merge it is part of the record.", ""]
    lines += ["## What this changes", ""]
    holds = question.get("holds") or {}
    affected = question.get("affected") or []
    if change.decides:
        waiting = ([f"{len(holds.get('screens', []))} screens: " + ", ".join(s["label"] for s in holds["screens"])] if holds.get("screens") else [])
        waiting += [f"{len(holds['items'])} parts of screens"] if holds.get("items") else []
        waiting += [f"{len(holds['release'])} release checks"] if holds.get("release") else []
        lines += ["Stops waiting on this question once merged: " + ("; ".join(waiting) if waiting else "nothing the Atlas ties to it") + ".", ""]
        if question.get("practice"):
            lines += ["Nothing is marked **Needs update** for the practice question.", ""]
        elif affected:
            lines += ["Hand-written files the Atlas ties to this question. None is changed here. After the merge each shows "
                      "**Needs update** in the Atlas and on the Decide page until prompt P18 has brought it into line and named it "
                      "in the record's `updated` field:", ""]
            lines += [f"- {entry['label']} (`{entry['path']}`)" for entry in affected] + [""]
        else:
            lines += ["The Atlas ties no contract, board row or task prompt to this question, so nothing will be marked **Needs update**.", ""]
    else:
        lines += ["Nothing. The question stays open, with the note under it on the Decide page.", ""]
    lines += [
        "## What to do", "",
        "1. Open **Files changed** and read the one file.",
        "2. A workflow opened this pull request, so its checks wait for you. In the merge box at the bottom of the "
        "**Conversation** tab, press **Approve workflows to run**. (From **Files changed**: the button **Awaiting approval** "
        "in the upper right opens the same panel.) Checks left waiting for 30 days expire as failed.",
        "3. Wait for `ci-gate` to turn green.",
        "4. Press **Squash and merge**, then **Confirm squash and merge**. Then **Delete branch**.",
        "5. The record's title is left as the question. To change it or any wording, edit the file in this pull request first. "
        "To say no, press **Close pull request**, then "
        f"**Delete branch**, and take the label `{answers.LABEL_ACCEPTED}` off the answer. The question is then open as before.", "",
        "## Scope", "",
        "- [ ] HTML prototype or content", "- [ ] Flutter app or cross-platform architecture",
        "- [ ] Firebase/Auth/Firestore/Storage/scoring/private data",
        "- [x] Tooling, CI, agent instructions or security settings: one decision record, written by a workflow", "",
        "## Verification (required)", "",
        "The workflow checked, before making the branch, before pushing and before opening this pull request: the answer is still the form's, its question is still open on `main`, "
        "its choice still reads as the record's choice reads, the maintainer accepted it and has the admin role, the answer "
        "was not changed after he accepted it, `main` had not moved since it was read, the changed file is a valid record, and it is the only path that differs from `main`. **NOT VERIFIED** by the workflow: "
        "that the answer is the right one. That is yours.", "",
        ("Closes " + ", closes ".join(f"#{n}" for n in closes) + "."), "",
    ]
    return "\n".join(lines)


def open_pull(api, change: Change) -> int | None:
    """The open pull request that already records this question, if there is one.

    A record's branch is ``decision/<record id>``. A record written for an Atlas item has the
    day in its name, so for one of those a branch for the same item made on any day counts.
    """
    wanted = re.compile(re.escape(BRANCH_PREFIX) + (r"\d{4}-\d{2}-\d{2}-" + re.escape(change.record_id[11:]) if change.new
                                                     else re.escape(change.record_id)) + r"\Z")
    for pull in api.open_pulls():
        head = pull.get("head") or {}
        if wanted.match(str(head.get("ref", ""))) and (head.get("repo") or {}).get("full_name", "").casefold() == api.repository.casefold():
            return int(pull["number"])
    return None


def record(api, root: Path, go: dict, today: str, token: str, confirm=None) -> str:
    """Write, push and open the pull request. Returns what happened, in this script's own words.

    ``confirm(read)`` looks at the answer again, just before each thing that leaves this checkout.
    It asks GitHub for the answer afresh, and judges the question against ``read()``: the questions
    as the first look read them, before anything was written here. From ``commit()`` on, this
    checkout holds the record as it is about to be pushed, not as ``main`` has it, so it is never
    read for the question again. Whether ``main`` moved is asked of GitHub at each look, by its
    commit: while it has not, ``main`` says what was read.
    """
    # Taken before anything is written, and handed out as a fresh copy each time, so nothing
    # done to go["data"] or to one look's copy reaches the next look.
    read = copy.deepcopy(go["data"])
    change = build_change(root, go, today, api.repository)
    branch = BRANCH_PREFIX + change.record_id
    number = go["number"]
    found = open_pull(api, change)
    if found:
        answers.say(api, number, FAMILY, f"{FAMILY}:pull:{found}", (
            f"A pull request for this record is already open: #{found}. Nothing was changed.\n\n"
            "Chad: merge that one, or close it and delete its branch before accepting another answer to the same question."))
        return f"a pull request is already open (#{found}): nothing changed"
    # Everything the pull request will say is worked out before a branch exists.
    title, body = pull_title(change), pull_body(go, change, closing(api, go, change), api.repository)
    base = commit(root, change, number)
    branches = f"https://github.com/{api.repository}/branches"
    again = (f"take the label `{answers.LABEL_ACCEPTED}` off this answer and add it again. {OWN_AGAIN}")

    def look(stage: str, left: str) -> None:
        """Stop unless this is still the answer he accepted and main is still what was read.

        Asked again right before each thing that leaves this checkout: the branch, the push,
        the pull request. What is left between the last look and GitHub acting is a moment,
        and the pull request is his to read before anything is decided.
        """
        if confirm is not None and not same(go, confirm(lambda: copy.deepcopy(read))):
            answers.say(api, number, FAMILY, EDITED["marker"] + stage, EDITED["text"] + left)
            raise Refused("the answer changed while it was being recorded; no pull request was opened")
        if api.main_sha() != base:
            answers.say(api, number, FAMILY, f"{FAMILY}:main-moved{stage}", (
                "`main` changed while this answer was being recorded, so no pull request was opened: "
                f"the question may have been answered in that moment.{left}\n\nChad: if the question is still open, {again}"))
            raise Refused("main changed while the answer was being recorded; no pull request was opened")

    look("", "")
    # GitHub makes the branch only if there is none by that name, so two runs cannot both have it
    # and an existing branch is never written over.
    if not api.create_branch(branch, base):
        answers.say(api, number, FAMILY, f"{FAMILY}:branch-left", (
            f"The branch `{branch}` already exists, so nothing was changed.\n\n"
            "Chad: if a pull request for it is open, or opens in the next minute, use that one. If not, the branch is left over "
            f"from a pull request that was closed: delete it (the **Delete branch** button at the bottom of that pull request, or {branches}), "
            f"then {again}"))
        return "the branch already exists: nothing changed"
    look(":after-branch", f"\n\nThe branch `{branch}` was made a moment before and holds nothing yet. Delete it: {branches}")
    try:
        push(root, branch, token)
    except Refused:
        answers.say(api, number, FAMILY, f"{FAMILY}:push-failed", (
            f"The branch `{branch}` was made, but the record could not be pushed to it, so there is no pull request.\n\n"
            f"Chad: delete the branch ({branches}), then {again}"))
        raise
    look(":after-push", f"\n\nThe record had already been written to the branch `{branch}`. Delete that branch: {branches}")
    try:
        pull = api.create_pull(branch, title, body)
    except subprocess.CalledProcessError:
        answers.say(api, number, FAMILY, f"{FAMILY}:pull-failed", (
            f"The record was written to the branch `{branch}`, but the pull request could not be opened.\n\n"
            f"Chad: the usual cause is a repository setting. Open {SETTING}. Then delete the branch `{branch}` "
            f"({branches}) and {again}"))
        raise Refused("the branch was pushed but GitHub refused to open the pull request") from None
    found = int(pull["number"])
    done = "records this answer" if change.decides else "adds this answer to the question as an open note"
    practice = (" This is the practice question: close that pull request without merging it, and delete its branch, to reset it."
                if go["question"].get("practice") else "")
    answers.say(api, number, FAMILY, f"{FAMILY}:pull:{found}", (
        f"A pull request that {done} is open: #{found}.{practice}\n\n"
        "Nothing is decided until Chad merges it. Chad: its description says what to press."))
    return f"opened pull request #{found} for {change.record_id}"


# ---------------------------------------------------------------- the two commands

def main(argv: list[str] | None = None) -> int:
    command = (argv if argv is not None else sys.argv[1:] or [""])[0]
    if command not in ("accept", "record"):
        print("usage: record.py accept | record")
        return 2
    number = answers.issue_number(os.environ.get("ISSUE_NUMBER", ""))
    if number is None:
        print("The event names no issue.")
        return 1
    root = HERE.parents[1]
    api = answers.GitHub()
    action, label = os.environ.get("EVENT_ACTION", ""), os.environ.get("EVENT_LABEL", "")
    sender = os.environ.get("EVENT_SENDER", "")

    def look(load=None) -> dict:
        # The first look reads the questions from this checkout: main, as it was cloned. The looks
        # record() takes after it has written the record here are handed what that one read.
        return plan(api, number, action, label, sender, load or (lambda: question_source.load(root)))

    try:
        result = look()
        if result["kind"] == "refuse":
            done = answers.say(api, number, FAMILY, result["marker"], result["text"])
            print(f"Not recorded ({result['marker'].split(':')[1]}): {done}")
        elif result["kind"] == "ignore":
            print("Nothing to record: " + result["why"])
        elif command == "record":
            # The first job said yes to one text. This job records that text or nothing.
            stop = accepted_as_read(os.environ.get("ACCEPTED_DIGEST", ""), result)
            if stop:
                answers.say(api, number, FAMILY, stop["marker"], stop["text"])
                raise Refused("the answer or its question is not what the first job checked; nothing is recorded")
            today = datetime.now(timezone.utc).date().isoformat()
            print(record(api, root, result, today, os.environ.get("GH_TOKEN", ""), confirm=look))
        else:
            print("To be recorded.")
        if command == "accept" and os.environ.get("GITHUB_OUTPUT"):
            with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as handle:
                handle.write(f"go={'yes' if result['kind'] == 'go' else 'no'}\n")
                if result["kind"] == "go":
                    handle.write(f"digest={mark(result)}\n")
    except Refused as error:
        print(f"Stopped: {error}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
