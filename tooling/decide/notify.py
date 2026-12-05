#!/usr/bin/env python3
"""Tell the team a decision question waits. Run by decision-notify.yml, on main only.

Two things, and nothing else:

* ``opened``: after a push to main that changed ``docs/decisions/``, find each record that
  is new and open, or that changed to open, between the push's two commits. Post ONE
  comment about them on the issue "Decisions waiting for the team": each question's title,
  a link to its card on the Decide page, what waits on it, and the people asked for it.
* ``list``: once a week and when started by hand, post one comment that lists every open
  question, oldest first, with its age in days and its people. Nothing is posted when no
  question is open.

If the issue does not exist it is opened first. This script decides nothing, changes no
file, and posts nowhere else. Who is asked comes from ``.github/decision-people.yml`` and a
record's own ``ask`` field (``people.py``); a name is mentioned only when GitHub says it is
a collaborator, or when it is a team of this organisation, and each person at most once in
a comment. Every value taken from a record is data: before it goes into a comment it is made
unable to mention anyone, link an issue, or lead anywhere but this site and this repository.

Python 3.11+, stdlib only.
"""
from __future__ import annotations

import argparse
from datetime import date, datetime
import os
import re
import subprocess
import sys
from pathlib import Path
from zoneinfo import ZoneInfo

sys.path.insert(0, str(Path(__file__).resolve().parent))
import answers  # noqa: E402
import people as people_rules  # noqa: E402
import questions as question_source  # noqa: E402
import records  # noqa: E402

TITLE = "Decisions waiting for the team"
PAGE = answers.SITE + "decide/"
REPO_URL = f"https://github.com/{answers.REPOSITORY}"
# GitHub does not document the longest comment it takes. It refuses one over 65,536
# characters, as people report; a comment is cut well before that.
LIMIT = 60000
DECISIONS = re.compile(r"docs/decisions/\d{4}-\d{2}-\d{2}-[^/]+\.md\Z")
SHA = re.compile(r"[0-9a-f]{40}\Z")
ZERO = "0" * 40
ARIZONA = ZoneInfo("America/Phoenix")
WORD_JOINER = "⁠"

BODY = (f"This issue is where the project says that a decision question is waiting.\n\n"
        f"When a question opens, a comment here names it, links its card on the Decide page, says what waits on it "
        f"and mentions the people asked. Every Monday morning, Arizona time, a comment lists every question still open.\n\n"
        f"**Answer on the Decide page, not here:** {PAGE}\n\n"
        "Nothing written on this issue is read as an answer or counted. The comments are made by a workflow; "
        "no AI runs in it and it decides nothing. How it works, who is asked and how to turn it off: "
        f"{REPO_URL}/blob/main/docs/development/DECIDE-FROM-THE-SITE.md")


# ---- what a record says, made safe for a comment ------------------------------------------

_ALLOWED = (answers.SITE.rstrip("/"), REPO_URL)
_LINK = re.compile(r"!?\[([^\]\n]*)\]\(<?([^)\s>]*)>?(?:\s+\"[^\"]*\")?\)")
_URL = re.compile(r"(?i)\b(?:[a-z][a-z0-9+.-]*://|www\.)[^\s<>()\[\]]*")
_TAG = re.compile(r"<[^>\n]*>")
_URL_CHARS = re.compile(r"[A-Za-z0-9/._~:?#=&%+-]+\Z")
_MARKDOWN = re.compile(r"([\\`*_{}\[\]!|~])")
# Placeholders for the links that are kept while the rest is escaped: private-use characters,
# taken out of the text first so that what a record says cannot forge one.
_HOLD, _END = "", ""


def allowed(url: str) -> bool:
    """A link this script keeps: to this site or this repository, and nowhere else.

    Only plain characters are taken, and no ``..`` or encoded dot or slash, so the address
    cannot be turned into one that leads to another repository once a browser or GitHub reads it.
    """
    if not _URL_CHARS.fullmatch(url) or ".." in url or "%2e" in url.lower() or "%2f" in url.lower():
        return False
    return any(url == base or url.startswith((base + "/", base + "#", base + "?")) for base in _ALLOWED)


def escape(text: str) -> str:
    """Plain words for a comment: no HTML, no Markdown, no mention, no reference to an issue."""
    text = text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    text = _MARKDOWN.sub(lambda m: "\\" + m[1], text)
    # GitHub finds mentions and references in the text it renders, so a backslash does not stop
    # them. An invisible word joiner after the sign does: "@" then a joiner is not "@name".
    text = re.sub(r"([@#＠＃])", lambda m: m[1] + WORD_JOINER, text)
    return re.sub(r"(?i)\b(GH)-", lambda m: m[1] + WORD_JOINER + "-", text)


def safe(value: object, limit: int = 600) -> str:
    """Text from a record, for a comment: it can mention nobody, link no issue, and lead nowhere else.

    * A Markdown link keeps its words; its address is kept only when it leads to this site or
      this repository. A bare address anywhere else is replaced by "(link removed)".
    * An HTML tag is removed, and ``&``, ``<`` and ``>`` are written as entities, so an entity
      typed into a record cannot turn into an ``@`` once GitHub renders it.
    * ``@`` and ``#`` get an invisible word joiner after them, and so does ``GH-``: GitHub then
      reads no mention, no team, no issue or pull request reference and no closing keyword.
    * Backslashes, backticks, asterisks, underscores, brackets and the like are escaped, so the
      text reads as it was written and cannot open a code block, a link or a heading.
    """
    text = " ".join(str(value).replace(_HOLD, "").replace(_END, "").split())
    if len(text) > limit:
        text = text[:limit].rstrip() + " …"
    kept: list[tuple[str, str]] = []

    def hold(words: str, url: str) -> str:
        kept.append((words, url))
        return f"{_HOLD}{len(kept) - 1}{_END}"

    text = _LINK.sub(lambda m: hold(m[1], m[2]) if allowed(m[2]) else m[1], text)
    text = _TAG.sub("", text)
    text = _URL.sub(lambda m: hold("", m[0]) if allowed(m[0]) else "(link removed)", text)
    text = escape(text)

    def restore(match: re.Match) -> str:
        words, url = kept[int(match[1])]
        return f"[{escape(words)}]({url})" if words.strip() else f"<{url}>"

    return re.sub(_HOLD + r"(\d+)" + _END, restore, text)


def plain_name(name: str) -> str:
    """A person's or a team's name, written so that it mentions nobody."""
    return "`" + name.replace("`", "") + "`"


# ---- which records opened -----------------------------------------------------------------

def git(root: Path, *args: str) -> str:
    return subprocess.run(["git", *args], cwd=root, check=True, capture_output=True, text=True,
                          encoding="utf-8").stdout


def status_at(root: Path, sha: str, path: str) -> str | None:
    """The record's status at a commit, or None when the file is not there or not a record."""
    try:
        text = git(root, "show", f"{sha}:{path}")
    except subprocess.CalledProcessError:
        return None
    fields, _ = records.split(text)
    return fields.get("status") if fields.get("kind") == "decision" else None


def opened_between(root: Path, before: str, after: str) -> list[str]:
    """The paths of records that are open at ``after`` and were not open at ``before``.

    Both commits are this code's own reading of GitHub's event, checked to be commit ids.
    Raises ValueError when either one cannot be read, so that nothing is said on a guess.
    """
    for sha in (before, after):
        if not SHA.fullmatch(sha or "") or sha == ZERO:
            raise ValueError(f"not a commit this push can be compared from: {sha!r}")
        try:
            git(root, "cat-file", "-e", f"{sha}^{{commit}}")
        except subprocess.CalledProcessError:
            raise ValueError(f"the commit {sha} is not in this clone") from None
    changed = git(root, "diff", "--name-only", "--no-renames", "-z", before, after, "--", "docs/decisions/")
    found = []
    for path in sorted(p for p in changed.split("\0") if p):
        if not DECISIONS.fullmatch(path):
            continue
        if status_at(root, after, path) == "open" and status_at(root, before, path) != "open":
            found.append(path)
    return found


# ---- what a comment says ------------------------------------------------------------------

def holds_text(holds: dict) -> str:
    """What waits on a question, in the words the Decide page uses."""
    screens = {}
    for screen in holds.get("screens", []):
        screens[screen["id"]] = [screen["label"], True, 0]
    for item in holds.get("items", []):
        entry = screens.setdefault(item["screen"], [item["screenLabel"], False, 0])
        entry[2] += 1
    if not screens and not holds.get("release"):
        return "No screen waits on this yet."
    parts = [label + (" (all of it)" if whole else f" ({count} part{'s' if count != 1 else ''})")
             for label, whole, count in screens.values()]
    text = ""
    if parts:
        text = f"{len(parts)} screen{'s wait' if len(parts) != 1 else ' waits'} on this: {', '.join(parts)}."
    if holds.get("release"):
        count = len(holds["release"])
        text += f" {count} release check{'s' if count != 1 else ''} too." if text else \
            f"{count} release check{'s wait' if count != 1 else ' waits'} on this."
    return text.strip()


def age(opened: str, today: date) -> int | None:
    try:
        return (today - date.fromisoformat(opened)).days
    except ValueError:
        return None


class Notice:
    """Who is asked about each question, and who may be mentioned."""

    def __init__(self, config: dict, api, organisation: str):
        self.config, self.api, self.organisation = config, api, organisation
        self.states: dict[str, str] = {}

    def asked(self, question: dict) -> list[str]:
        return people_rules.asked(self.config, question)

    def prepare(self, questions: list[dict]) -> None:
        names = []
        for question in questions:
            for name in self.asked(question):
                names += [name, *people_rules.members_of(self.config, name)]
        self.states = people_rules.check(names, self.organisation, self.api.is_collaborator)

    def mentions(self, questions: list[dict]) -> list[str]:
        names = []
        for question in questions:
            names += self.asked(question)
        return people_rules.to_mention(self.config, people_rules.unique(names), self.states)

    def skipped(self) -> list[str]:
        return [f"{name}: {why}" for name, why in self.states.items() if why != people_rules.OK]


def block_opened(question: dict, notice: Notice) -> str:
    lines = [f"### {safe(question['title'])}"]
    if question.get("practice"):
        lines.append("_Practice question: nothing in the app depends on it, and it is counted nowhere._")
    lines.append(f"Card: {answers.card_url(question['id'])}")
    lines.append(f"What waits on it: {safe(holds_text(question['holds']))}")
    asked = notice.asked(question)
    lines.append("Asked: " + (", ".join(plain_name(n) for n in asked) if asked else "nobody is named for it"))
    return "\n".join(lines)


def block_listed(question: dict, notice: Notice, today: date) -> str:
    days = age(question.get("opened", ""), today)
    since = (f"open {days} day{'s' if days != 1 else ''}, since {question['opened']}" if days is not None
             else "opened on a date no record gives")
    asked = notice.asked(question)
    return (f"- [{safe(question['title'], 300)}]({answers.card_url(question['id'])}): {since}. "
            f"Asked: {', '.join(plain_name(n) for n in asked) if asked else 'nobody is named for it'}")


def comments(head: str, blocks: list[tuple[str, dict]], notice: Notice, marker: str, joiner: str) -> list[str]:
    """The comments to post: as few as fit under the limit, each mentioning its people once."""
    tail = f"Answer on the Decide page, not here: {PAGE}"
    groups: list[list[tuple[str, dict]]] = [[]]
    for block in blocks:
        trial = groups[-1] + [block]
        size = len(head) + len(tail) + 400 + sum(len(text) + len(joiner) for text, _ in trial) + 40 * len(
            notice.mentions([q for _, q in trial]))
        if groups[-1] and size > LIMIT:
            groups.append([block])
        else:
            groups[-1] = trial
    out = []
    for index, group in enumerate(groups, start=1):
        part = f" (part {index} of {len(groups)})" if len(groups) > 1 else ""
        mentioned = notice.mentions([q for _, q in group])
        lines = [head + part, "", joiner.join(text for text, _ in group), ""]
        if mentioned:
            lines += ["Asking " + " ".join("@" + name for name in mentioned), ""]
        lines += [tail, "", f"<!-- {marker}:{index} -->"]
        text = "\n".join(lines)
        out.append(text if len(text) <= LIMIT + 5000 else text[:LIMIT] + "\n\n(cut: too long for one comment)")
    return out


# ---- GitHub -------------------------------------------------------------------------------

def find_issue(api) -> int | None:
    """The open issue this script keeps: the oldest one with the title that a workflow opened."""
    found = [issue for issue in api.bot_issues() if isinstance(issue, dict) and "pull_request" not in issue
             and issue.get("title") == TITLE and issue.get("state") == "open" and answers.own(issue)]
    return min((int(issue["number"]) for issue in found), default=None)


def post(api, texts: list[str], marker: str) -> str:
    number = find_issue(api)
    if number is None:
        number = int(api.create_issue(TITLE, BODY)["number"])
    said = {comment.get("body") or "" for comment in api.comments(number) if answers.own(comment)} if marker else set()
    posted = 0
    for index, text in enumerate(texts, start=1):
        if marker and any(f"<!-- {marker}:{index} -->" in body for body in said):
            continue
        api.comment(number, text)
        posted += 1
    return f"posted {posted} comment{'s' if posted != 1 else ''} on issue #{number}"


# ---- the two things it does ---------------------------------------------------------------

def opened(api, root: Path, before: str, after: str, load=None, config=None) -> str:
    """After a push to main: one notice for the questions that opened in it."""
    try:
        paths = opened_between(root, before, after)
    except ValueError as error:
        return f"nothing said: {error}"
    if not paths:
        return "nothing said: no record opened in this push"
    data = (load or (lambda: question_source.load(root)))()
    # What is open now: a question answered in the seconds since the push is no longer waiting.
    waiting = [q for q in data["questions"] if q.get("path") in paths]
    if not waiting:
        return "nothing said: the records that opened are no longer open on main"
    notice = Notice(config if config is not None else people_rules.load(root), api, answers.REPOSITORY.split("/")[0])
    notice.prepare(waiting)
    count = len(waiting)
    head = f"**{count} question{'s are' if count != 1 else ' is'} now open on the Decide page.**"
    texts = comments(head, [(block_opened(q, notice), q) for q in waiting], notice,
                     f"decision-notify:opened:{after}", "\n\n")
    result = post(api, texts, f"decision-notify:opened:{after}")
    skipped = notice.skipped()
    return result + (f"; not mentioned: {'; '.join(skipped)}" if skipped else "")


def listed(api, root: Path, today: date, scheduled: bool, load=None, config=None, run: str = "") -> str:
    """The list of every open question, oldest first. Nothing when none is open."""
    data = (load or (lambda: question_source.load(root)))()
    waiting = [q for q in data["questions"] if not q.get("practice")]
    if not waiting:
        return "nothing said: no question is open"
    waiting.sort(key=lambda q: (q.get("opened") or "9999-99-99", q["id"]))
    notice = Notice(config if config is not None else people_rules.load(root), api, answers.REPOSITORY.split("/")[0])
    notice.prepare(waiting)
    count = len(waiting)
    head = (f"**{count} question{'s are' if count != 1 else ' is'} open on the Decide page**, as of {today.isoformat()}, "
            "the oldest first.")
    # A scheduled list is said once a day, however often the schedule fires. A run started by
    # hand always posts: that is how the maintainer asks for it.
    marker = f"decision-notify:list:{today.isoformat()}" if scheduled else f"decision-notify:list-by-hand:{run}"
    texts = comments(head, [(block_listed(q, notice, today), q) for q in waiting], notice, marker, "\n")
    result = post(api, texts, marker if scheduled else "")
    skipped = notice.skipped()
    return result + (f"; not mentioned: {'; '.join(skipped)}" if skipped else "")


def main(argv: list[str] | None = None) -> int:
    """The workflow's event says what to do: a push says which questions opened, anything else lists."""
    parser = argparse.ArgumentParser(description="Tell the team a decision question waits.")
    parser.add_argument("mode", nargs="?", choices=("opened", "list"),
                        help="default: opened for a push, list for anything else (from EVENT_NAME)")
    args = parser.parse_args(argv)
    event = os.environ.get("EVENT_NAME", "")
    mode = args.mode or ("opened" if event == "push" else "list")
    root = Path(__file__).resolve().parents[2]
    api = answers.GitHub()
    if mode == "opened":
        print(opened(api, root, os.environ.get("BEFORE", ""), os.environ.get("AFTER", "")))
    else:
        today = datetime.now(ARIZONA).date()
        print(listed(api, root, today, scheduled=event == "schedule", run=os.environ.get("RUN_ID", "")))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
