#!/usr/bin/env python3
"""Tell the team a decision question waits. Run by decision-notify.yml, on main only.

Two things, and nothing else:

* ``opened``: after a push to main that changed ``docs/decisions/``, find each record that
  is new and open, or that changed to open, between the push's two commits. Post ONE
  comment about them on the issue "Decisions waiting for the team": each question's title,
  a link to its card on the Decide page, what waits on it, and the people asked for it.
* ``list``: once a week and when started by hand, post one comment that lists every open
  question but the practice one and the area notes (an Atlas item with no record and no
  choices, which has no Post button), oldest first, with its age in days and its people.
  Nothing is posted when no question is open.

If the issue does not exist it is opened first. This script decides nothing, changes no
file, and posts nowhere else. Who is asked comes from ``.github/decision-people.yml`` and a
record's own ``ask`` field (``people.py``); a name is mentioned only when GitHub says it is
a collaborator, or when it is a team of this organisation, and each person at most once in
a comment. Every value taken from a record is data: before it goes into a comment it is made
unable to mention anyone, link an issue, or lead anywhere but this site and this
repository's files.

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
import priority  # noqa: E402
import questions as question_source  # noqa: E402
import records  # noqa: E402

TITLE = "Decisions waiting for the team"
PAGE = answers.SITE + "decide/"
REPO_URL = f"https://github.com/{answers.REPOSITORY}"
# GitHub does not document the longest comment it takes. It refuses one over 65,536
# characters, as people report; a comment is kept well under that.
LIMIT = 60000
# The most names written out under one question, and mentioned in one comment. The rest are counted.
NAMES_SHOWN = 20
MENTIONS = 200
DECISIONS = re.compile(r"docs/decisions/\d{4}-\d{2}-\d{2}-[^/]+\.md\Z")
RECORD_ID = re.compile(r"\d{4}-\d{2}-\d{2}-[a-z0-9]+(?:-[a-z0-9]+)*\Z")
SHA = re.compile(r"[0-9a-f]{40}\Z")
ZERO = "0" * 40
ARIZONA = ZoneInfo("America/Phoenix")
WORD_JOINER = "\u2060"

ISSUE_MARK = "<!-- decision-notify:issue -->"
BODY = (f"This issue is where the project says that a decision question is waiting.\n\n"
        f"When a question opens, a comment here names it, links its card on the Decide page, says what waits on it "
        f"and mentions the people asked. Every Monday morning, Arizona time, a comment lists every question still open.\n\n"
        f"**Answer on the Decide page, not here:** {PAGE}\n\n"
        "Nothing written on this issue is read as an answer or counted. The comments are made by a workflow; "
        "no AI runs in it and it decides nothing. How it works, who is asked and how to turn it off: "
        f"{REPO_URL}/blob/main/docs/development/DECIDE-FROM-THE-SITE.md\n\n{ISSUE_MARK}")


# ---- what a record says, made safe for a comment ------------------------------------------

# A link from a record is kept only when it leads to this site, or to a file or folder of this
# repository. A link to an issue or a pull request, here or anywhere else, is removed: GitHub
# would add a mention of this comment to that issue's timeline.
_ALLOWED = (answers.SITE.rstrip("/") + "/", answers.SITE.rstrip("/") + "#", REPO_URL + "/blob/", REPO_URL + "/tree/")
_LINK = re.compile(r"!?\[([^\]\n]*)\]\(<?([^)\s>]*)>?(?:\s+\"[^\"]*\")?\)")
_URL = re.compile(r"(?i)\b(?:[a-z][a-z0-9+.-]*://|www\.)[^\s<>()\[\]]*")
_TAG = re.compile(r"<[^>\n]*>")
_URL_CHARS = re.compile(r"[A-Za-z0-9/._~:?#=&%+-]+\Z")
_MARKDOWN = re.compile(r"([\\`*_{}\[\]!|~])")
# Placeholders for the links that are kept while the rest is escaped: private-use characters,
# taken out of the text first so that what a record says cannot forge one.
_HOLD, _END = "\ue000", "\ue001"


def allowed(url: str) -> bool:
    """A link this script keeps: to this site, or to a file or folder of this repository.

    Only plain characters are taken, and no ``..`` or encoded dot or slash, so the address
    cannot be turned into one that leads somewhere else once a browser or GitHub reads it.
    """
    if not _URL_CHARS.fullmatch(url) or ".." in url or "%2e" in url.lower() or "%2f" in url.lower():
        return False
    return url == answers.SITE or url.startswith(_ALLOWED)


def escape(text: str) -> str:
    """Plain words for a comment: no HTML, no Markdown, no mention, no reference to an issue."""
    text = text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    text = _MARKDOWN.sub(lambda m: "\\" + m[1], text)
    # GitHub finds mentions and references in the text it renders, so a backslash does not stop
    # them. An invisible word joiner after the sign does: "@" then a joiner is not "@name".
    text = re.sub(r"([@#＠＃])", lambda m: m[1] + WORD_JOINER, text)
    text = re.sub(r"(?i)\b(GH)-", lambda m: m[1] + WORD_JOINER + "-", text)
    # GitHub links a run of seven to forty hexadecimal digits as a commit. Every sixth digit is
    # followed by a joiner, so no seven of them stand together.
    return re.sub(r"\b(?=[0-9a-fA-F]*[0-9])[0-9a-fA-F]{7,40}\b",
                  lambda m: WORD_JOINER.join(m[0][i:i + 6] for i in range(0, len(m[0]), 6)), text)


def safe(value: object, limit: int = 600, links: bool = True) -> str:
    """Text from a record, for a comment: it can mention nobody, link no issue, and lead nowhere else.

    * A Markdown link keeps its words; its address is kept only when ``links`` is true and it
      leads to this site or a file of this repository. A bare address that is not kept is
      replaced by "(link removed)".
    * An HTML tag is removed, and ``&``, ``<`` and ``>`` are written as entities, so an entity
      typed into a record cannot turn into an ``@`` once GitHub renders it.
    * ``@`` and ``#`` get an invisible word joiner after them, and so does ``GH-``: GitHub then
      reads no mention, no team, no issue or pull request reference and no closing keyword.
    * Backslashes, backticks, asterisks, underscores, brackets and the like are escaped, so the
      text reads as it was written and cannot open a code block, a link or a heading.

    With ``links`` false the result holds no link at all, for use inside another link's words.
    """
    # Controls that reorder text on screen are taken out, with the placeholders' own characters.
    text = re.sub("[\u200e\u200f\u202a-\u202e\u2066-\u2069\u061c]", "", str(value))
    text = " ".join(text.replace(_HOLD, "").replace(_END, "").split())
    if len(text) > limit:
        text = text[:limit].rstrip() + " …"
    kept: list[tuple[str, str]] = []

    def hold(words: str, url: str) -> str:
        kept.append((words, url))
        return f"{_HOLD}{len(kept) - 1}{_END}"

    text = _LINK.sub(lambda m: hold(m[1], m[2]) if links and allowed(m[2]) else m[1], text)
    text = _TAG.sub("", text)
    text = _URL.sub(lambda m: hold("", m[0]) if links and allowed(m[0]) else "(link removed)", text)
    text = escape(text)

    def restore(match: re.Match) -> str:
        words, url = kept[int(match[1])]
        return f"[{escape(words)}]({url})" if words.strip() else f"<{url}>"

    return re.sub(_HOLD + r"(\d+)" + _END, restore, text)


def plain_name(name: str) -> str:
    """A well-formed GitHub name, written so that it mentions nobody."""
    return "`" + name + "`"


def marker(*parts: str) -> str:
    """A hidden line that says what a comment already covers. Only this script writes one."""
    return "<!-- decision-notify:" + ":".join(parts) + " -->"


def said_lines(api, number: int) -> set[str]:
    """Every whole line of this script's own comments on the issue. A marker counts only as a line of its own."""
    return {line for comment in api.comments(number) if answers.own(comment)
            for line in (comment.get("body") or "").split("\n")}


# ---- which records opened -----------------------------------------------------------------

def git(root: Path, *args: str) -> str:
    return subprocess.run(["git", *args], cwd=root, check=True, capture_output=True, text=True,
                          encoding="utf-8").stdout


def record_at(root: Path, sha: str, path: str) -> dict | None:
    """The record at a commit, read by the shared reader, or None when it is not there or not a record.

    Whether the file is there is read from the commit's tree. A file that is there and cannot
    be read (the clone fetches file contents when asked) raises, so nothing is said on a guess.
    """
    if not git(root, "ls-tree", "--name-only", sha, "--", path).strip():
        return None
    return records.read(git(root, "show", f"{sha}:{path}"), path)


def open_ids_at(root: Path, sha: str) -> set[str]:
    """The ids of every record that reads status: open at a commit."""
    listing = git(root, "ls-tree", "-r", "--name-only", "-z", sha, "--", "docs/decisions/")
    found = set()
    for path in (p for p in listing.split("\0") if DECISIONS.fullmatch(p)):
        record = record_at(root, sha, path)
        if record and record["status"] == "open" and record["id"]:
            found.add(record["id"])
    return found


def opened_between(root: Path, before: str, after: str) -> list[str]:
    """The ids of records that are open at ``after`` and whose question was not open at ``before``.

    A record is known by its ``decision_id``, so a renamed record that stayed open is not new.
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
    candidates = [p for p in sorted(changed.split("\0")) if DECISIONS.fullmatch(p)]
    if not candidates:
        return []
    was_open = open_ids_at(root, before)
    found = []
    for path in candidates:
        record = record_at(root, after, path)
        if record and record["status"] == "open" and record["id"] not in was_open:
            found.append(record["id"])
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
    """Days since the date a record gives, never fewer than none. None without a date."""
    try:
        return max(0, (today - date.fromisoformat(opened)).days)
    except ValueError:
        return None


def question_id(question: dict) -> str:
    ident = question.get("id", "")
    return ident if RECORD_ID.fullmatch(ident) or re.fullmatch(r"atlas-[a-z0-9-]+", ident) else "unnamed"


class Notice:
    """Who is asked about each question, and who may be mentioned."""

    def __init__(self, config: dict, api, organisation: str):
        self.config, self.api, self.organisation = config, api, organisation
        self.states: dict[str, str] = {}

    def asked(self, question: dict) -> list[str]:
        # A name that is not a GitHub name or a team is never written into a comment at all.
        return [name for name in people_rules.asked(self.config, question) if people_rules.well_formed(name)]

    def prepare(self, questions: list[dict]) -> None:
        names = []
        for question in questions:
            for name in self.asked(question):
                names += [name, *people_rules.members_of(self.config, name)]
        self.states = people_rules.check(names, self.organisation, self.api.is_collaborator,
                                         people_rules.teams_named(self.config))

    def mentions(self, questions: list[dict]) -> list[str]:
        names = []
        for question in questions:
            names += self.asked(question)
        return people_rules.to_mention(self.config, people_rules.unique(names), self.states)

    def names_line(self, question: dict) -> str:
        asked = self.asked(question)
        if not asked:
            return "Asked: nobody is named for it"
        shown = ", ".join(plain_name(n) for n in asked[:NAMES_SHOWN])
        more = len(asked) - NAMES_SHOWN
        return "Asked: " + shown + (f" and {more} more" if more > 0 else "")

    def skipped(self) -> list[str]:  # noqa: D401 - for the run's log
        return [f"{name}: {why}" for name, why in self.states.items() if why != people_rules.OK]


def coded(question: dict) -> str:
    """The short code a question is known by, then a separator; empty when it has none."""
    code = question.get("code", "")
    if not re.fullmatch(r"[A-Z][A-Za-z0-9-]*-[A-Z][0-9]{1,4}", code):
        return ""
    # Only a stored code is fixed; a comment stays as written, so an unstored one says so.
    return f"{code}{'' if question.get('codeStored') else ' (provisional)'} · "


def block_opened(question: dict, notice: Notice) -> str:
    lines = [f"### {coded(question)}{safe(question['title'])}"]
    if question.get("practice"):
        lines.append("_Practice question: nothing in the app depends on it, and it is counted nowhere._")
    lines.append(f"Card: {answers.card_url(question_id(question))}")
    lines.append(f"What waits on it: {safe(holds_text(question['holds']))}")
    lines.append(notice.names_line(question))
    return "\n".join(lines)


def block_listed(question: dict, notice: Notice, today: date) -> str:
    days = age(question.get("opened", ""), today)
    since = (f"open {days} day{'s' if days != 1 else ''}, since {question['opened']}" if days is not None
             else "opened on a date no record gives")
    # The title is the words of a link, so it may hold no link of its own.
    return (f"- [{coded(question)}{safe(question['title'], 300, links=False)}]({answers.card_url(question_id(question))}): {since}. "
            f"{notice.names_line(question)}")


def render(head: str, blocks: list[str], mentioned: list[str], joiner: str, part: str, last: str,
           cut: bool = True) -> str:
    """One comment. Whatever its questions say, it is never longer than the limit and ends with its mark."""
    tail = []
    if mentioned:
        more = len(mentioned) - MENTIONS
        tail += ["Asking " + " ".join("@" + name for name in mentioned[:MENTIONS])
                 + (f" and {more} more, not mentioned in this comment" if more > 0 else ""), ""]
    tail += [f"Answer on the Decide page, not here: {PAGE}", "", last]
    body = joiner.join(blocks)
    room = LIMIT - len(head + part) - len("\n".join(tail)) - 10
    if cut and len(body) > room:
        body = body[:max(0, room - 40)].rstrip() + "\n\n(cut: too long for one comment)"
    return "\n".join([head + part, "", body, ""] + tail)


def comments(head: str, blocks: list[tuple[str, dict]], notice: Notice, joiner: str, last: str) -> list[str]:
    """The comments to post: as few as fit under the limit, each mentioning its people once.

    Each comment is measured as it will be written, with the line that mentions its people and
    the marker it ends with, before another question is added to it.
    """
    groups: list[list[tuple[str, dict]]] = [[]]
    for block in blocks:
        trial = groups[-1] + [block]
        text = render(head, [b for b, _ in trial], notice.mentions([q for _, q in trial]), joiner,
                      " (part 9999 of 9999)", last[:-4] + ":9999 -->", cut=False)
        if groups[-1] and len(text) > LIMIT:
            groups.append([block])
        else:
            groups[-1] = trial
    out = []
    for index, group in enumerate(groups, start=1):
        part = f" (part {index} of {len(groups)})" if len(groups) > 1 else ""
        out.append(render(head, [b for b, _ in group], notice.mentions([q for _, q in group]), joiner, part,
                          f"{last[:-4]}:{index} -->" if last.endswith(" -->") else last))
    return out


# ---- GitHub -------------------------------------------------------------------------------

def find_issue(api) -> int | None:
    """The open issue this script keeps: the oldest one with the title that a workflow opened."""
    found = [issue for issue in api.bot_issues() if isinstance(issue, dict) and "pull_request" not in issue
             and issue.get("title") == TITLE and issue.get("state") == "open" and answers.own(issue)
             and ISSUE_MARK in (issue.get("body") or "").split("\n")]
    return min((int(issue["number"]) for issue in found), default=None)


def issue_number(api) -> int:
    number = find_issue(api)
    if number is None:
        number = int(api.create_issue(TITLE, BODY)["number"])
    return number


def post_parts(api, number: int, texts: list[str], by_mark: bool = True) -> int:
    """Post each comment whose closing mark is not already a line of this script's comments there.

    A run that stopped after part one of two posts only part two when it runs again. A notice that
    a question opened is kept from being said twice by the mark after each question instead
    (``by_mark`` false), because its parts are made again from what is still to say.
    """
    said = said_lines(api, number)
    posted = 0
    for text in texts:
        if by_mark and text.rsplit("\n", 1)[-1] in said:
            continue
        api.comment(number, text)
        posted += 1
    return posted


# ---- the two things it does ---------------------------------------------------------------

def opened(api, root: Path, before: str, after: str, load=None, config=None) -> str:
    """After a push to main: one notice for the questions that opened in it, each said once."""
    try:
        ids = opened_between(root, before, after)
    except ValueError as error:
        return f"nothing said: {error}"
    if not ids:
        return "nothing said: no record opened in this push"
    data = (load or (lambda: question_source.load(root)))()
    # What is open now, by the record's id: a question answered in the seconds since the push is
    # no longer waiting, and a record renamed since is still the same question.
    waiting = [q for q in data["questions"] if q.get("id") in ids]
    if not waiting:
        return "nothing said: the records that opened are no longer open on main"
    number = issue_number(api)
    # A question already announced for this push, by an earlier run, is not announced again,
    # however the comments were split then.
    said = said_lines(api, number)
    waiting = [q for q in waiting if marker("opened", after, question_id(q)) not in said]
    if not waiting:
        return f"nothing said: every question that opened in this push is already on issue #{number}"
    notice = Notice(config if config is not None else people_rules.load(root), api, answers.REPOSITORY.split("/")[0])
    notice.prepare(waiting)
    count = len(waiting)
    head = f"**{count} question{'s are' if count != 1 else ' is'} now open on the Decide page.**"
    blocks = [(block_opened(q, notice) + "\n" + marker("opened", after, question_id(q)), q) for q in waiting]
    texts = comments(head, blocks, notice, "\n\n", marker("opened", after, "comment"))
    posted = post_parts(api, number, texts, by_mark=False)
    skipped = notice.skipped()
    return (f"posted {posted} comment{'s' if posted != 1 else ''} on issue #{number}"
            + (f"; not mentioned: {'; '.join(skipped)}" if skipped else ""))


def listed(api, root: Path, today: date, scheduled: bool, load=None, config=None, run: str = "") -> str:
    """The list of every open question but the practice one and the area notes, oldest first.
    Nothing when none is open. An area note has no Post button, so nobody is asked for it."""
    data = (load or (lambda: question_source.load(root)))()
    waiting = [q for q in data["questions"] if not q.get("practice") and not priority.placeholder(q)]
    if not waiting:
        return "nothing said: no question is open"
    waiting.sort(key=lambda q: (q.get("opened") or "9999-99-99", q["id"]))
    number = issue_number(api)
    # A scheduled list is said once a day, however often the schedule fires. A run started by
    # hand always posts: that is how the maintainer asks for it.
    day = marker("list", today.isoformat())
    notice = Notice(config if config is not None else people_rules.load(root), api, answers.REPOSITORY.split("/")[0])
    notice.prepare(waiting)
    count = len(waiting)
    head = (f"**{count} question{'s are' if count != 1 else ' is'} open on the Decide page**, as of {today.isoformat()}, "
            "the oldest first.")
    last = day if scheduled else marker("list-by-hand", re.sub(r"[^0-9]", "", run) or "0")
    texts = comments(head, [(block_listed(q, notice, today), q) for q in waiting], notice, "\n", last)
    posted = post_parts(api, number, texts)
    skipped = notice.skipped()
    return (f"posted {posted} comment{'s' if posted != 1 else ''} on issue #{number}"
            + (f"; not mentioned: {'; '.join(skipped)}" if skipped else ""))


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
