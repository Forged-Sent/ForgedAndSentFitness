#!/usr/bin/env python3
"""Read docs/knowledge/WORK.md and make the read-only work views from it.

WORK.md is the only place a task's state, owner and next action are edited.
This tool derives two views from it:

* docs/knowledge/WORK-BOARD-VIEW.md, a board in the Markdown format the
  Obsidian Kanban community plugin saves (five fixed lanes, one card per row);
* docs/knowledge/WORK-FOCUS.md, one recommended action, a short list of ready
  or active work and the lane counts, which docs/HOME.md embeds under
  "Do this next".

Neither view is committed (the maintainer's decision D1 of 2026-12-06, record
2026-12-06-d1-board-views-are-generated-where-they-are-read). Both are
git-ignored and made where they are read: in the main checkout by
tooling/knowledge/live_status.py, which writes them beside LIVE.md, and in the
documentation site build. So a merge never changes them and two pull requests
never conflict over them.

    python tooling/knowledge/work_board.py            # check (default): WORK.md can be read
    python tooling/knowledge/work_board.py --write    # make both views in this checkout

Moving a card in Obsidian does not change WORK.md. Edit the row; the next
refresh puts the card back. No dependencies beyond the standard library.
"""
from __future__ import annotations

import argparse
import json
import posixpath
import re
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORK = Path("docs/knowledge/WORK.md")
BOARD = Path("docs/knowledge/WORK-BOARD-VIEW.md")
FOCUS = Path("docs/knowledge/WORK-FOCUS.md")
HOME = Path("docs/HOME.md")
# The views, made where they are read and never committed.
GENERATED = (BOARD, FOCUS)
# How HOME shows the focus note: an Obsidian embed, like ![[LIVE]].
FOCUS_EMBED = "![[WORK-FOCUS]]"
COMMAND = "python tooling/knowledge/work_board.py --check"
WRITE_COMMAND = "python tooling/knowledge/work_board.py --write"
REFRESH_COMMAND = "python tooling/knowledge/live_status.py --pull"

LANES = ("Next", "In progress", "Waiting", "Done", "Later")

# Every state a WORK row may carry maps to exactly one lane. An unknown state is
# an error, never a silently dropped card.
STATE_LANES = {
    "ready": "Next",
    "next": "Next",
    "active": "In progress",
    "in progress": "In progress",
    "blocked": "Waiting",
    "paused": "Waiting",
    "waiting": "Waiting",
    "decision needed": "Waiting",
    "review": "Waiting",
    "completed": "Done",
    "done": "Done",
    "later": "Later",
    "deferred": "Later",
}
# A table without a State column takes its lane from the heading it sits under.
SECTION_LANES = {
    "next": "Next",
    "in progress": "In progress",
    "paused": "Waiting",
    "waiting": "Waiting",
    "blocked": "Waiting",
    "done": "Done",
    "completed": "Done",
    "later": "Later",
    "deferred": "Later",
}

TITLE_COLUMNS = ("work", "step", "task")
STATE_COLUMNS = ("state", "status")
OWNER_COLUMNS = ("owner",)
NEXT_COLUMNS = ("blocker / next action", "next action", "next")
PROMPT_COLUMNS = ("prompt",)
REF_COLUMNS = ("branch or pr", "branch", "pr")
REASON_COLUMNS = ("why", "blocker", "waiting on")
UNBLOCK_COLUMNS = ("resume when", "unblocks when")

EMPTY_CELLS = {"", "-", "–", "—", "none", "n/a"}
SEPARATOR = re.compile(r"^:?-+:?$")
HEADING = re.compile(r"^#{1,6}\s+(.*?)\s*#*$")
UNBLOCKS = re.compile(r"^(.*?)[.;]?\s+unblocks when:?\s+(.*)$", re.IGNORECASE)
LINK_TARGET = re.compile(r"\]\(([^)\s]+)\)")
INLINE_LINK = re.compile(r"\[([^\]]*)\]\([^)]*\)")

BOARD_UPDATE_BY = "update-by: edit WORK.md; live_status.py remakes this file, which is never committed"
# What this tool wrote before decision D1 of 2026-12-06, when both views were
# committed. live_status.py uses it to tell a copy this tool regenerated in the
# main checkout, which holds nothing that is not in WORK.md, from a hand edit.
LEGACY_UPDATE_BY = "update-by: edit WORK.md then run tooling/knowledge/work_board.py --write"
LEGACY_FOCUS_OPEN = ("<!-- work-focus:start (generated from knowledge/WORK.md; edit that table, "
                     "then run: python tooling/knowledge/work_board.py --write) -->")
LEGACY_FOCUS_END = "<!-- work-focus:end -->"
LEGACY_FOCUS = re.compile(r"<!-- work-focus:start[\s\S]*?<!-- work-focus:end -->")

FOCUS_NOTE = ("<!-- Made from WORK.md on this computer by tooling/knowledge/live_status.py or "
              "work_board.py --write. Not committed; do not edit. HOME shows it under "
              "\"Do this next\". -->")

# The settings footer is written exactly as the plugin serialises it, so opening
# and saving the board in Obsidian without moving anything leaves the file unchanged.
KANBAN_SETTINGS = {
    "kanban-plugin": "board",
    "list-collapse": [False] * len(LANES),
    "show-checkboxes": False,
    "show-add-list": False,
    "show-archive-all": False,
}


class WorkBoardError(ValueError):
    """WORK.md cannot be turned into a board without guessing."""


@dataclass(frozen=True)
class Card:
    title: str        # Markdown from the row's title cell, relative to docs/knowledge
    plain_title: str  # the same without link or emphasis syntax
    lane: str
    state: str        # the state exactly as WORK.md words it, or the section heading
    owner: str
    ref: str          # branch or pull request, when the table has that column
    next_action: str
    prompt: str
    reason: str
    unblock: str
    line: int


def _split_row(line: str) -> list[str]:
    cells = re.split(r"(?<!\\)\|", line.strip())
    if cells and not cells[0].strip():
        cells = cells[1:]
    if cells and not cells[-1].strip():
        cells = cells[:-1]
    return [cell.strip() for cell in cells]


def _clean(cell: str) -> str:
    """Cell text as it should read outside a table."""
    text = cell.replace("\\|", "|")
    text = re.sub(r"<br\s*/?>", "; ", text, flags=re.IGNORECASE)
    return re.sub(r"\s+", " ", text).strip()


def _unbold(text: str) -> str:
    match = re.fullmatch(r"(\*\*|__)(.+)\1", text)
    return match.group(2).strip() if match else text


def _plain(text: str) -> str:
    text = INLINE_LINK.sub(r"\1", text)
    return re.sub(r"[*_`]", "", text).strip()


def _value(cell: str) -> str:
    text = _clean(cell)
    return "" if _unbold(text).lower() in EMPTY_CELLS else text


def _column(header: list[str], names: tuple[str, ...]) -> int | None:
    for name in names:
        if name in header:
            return header.index(name)
    return None


def parse_work(text: str) -> list[Card]:
    """Cards in WORK.md row order. Raises WorkBoardError listing every problem."""
    lines = text.replace("\r\n", "\n").split("\n")
    cards: list[Card] = []
    problems: list[str] = []
    section = ""
    index = 0
    while index < len(lines):
        line = lines[index]
        heading = HEADING.match(line)
        if heading:
            section = _plain(heading.group(1))
            index += 1
            continue
        is_table = (line.lstrip().startswith("|") and index + 1 < len(lines)
                    and lines[index + 1].lstrip().startswith("|")
                    and all(SEPARATOR.match(c) for c in _split_row(lines[index + 1]))
                    and _split_row(lines[index + 1]))
        if not is_table:
            index += 1
            continue
        header = [_plain(_clean(cell)).lower() for cell in _split_row(line)]
        title_at = _column(header, TITLE_COLUMNS)
        state_at = _column(header, STATE_COLUMNS)
        owner_at = _column(header, OWNER_COLUMNS)
        next_at = _column(header, NEXT_COLUMNS)
        prompt_at = _column(header, PROMPT_COLUMNS)
        ref_at = _column(header, REF_COLUMNS)
        reason_at = _column(header, REASON_COLUMNS)
        unblock_at = _column(header, UNBLOCK_COLUMNS)
        index += 2
        if title_at is None:
            if state_at is not None:
                problems.append(f"line {index - 1}: table has a State column but no Work, Step or "
                                f"Task column, so its rows cannot become cards")
            while index < len(lines) and lines[index].lstrip().startswith("|"):
                index += 1
            continue
        while index < len(lines) and lines[index].lstrip().startswith("|"):
            number = index + 1
            cells = _split_row(lines[index])
            index += 1

            def cell(at: int | None) -> str:
                return _value(cells[at]) if at is not None and at < len(cells) else ""

            title = _unbold(cell(title_at))
            plain_title = _plain(title)
            if not plain_title:
                problems.append(f"line {number}: row has no task title")
                continue
            if state_at is not None:
                state = _plain(cell(state_at))
                lane = STATE_LANES.get(state.lower())
                if lane is None:
                    problems.append(
                        f"line {number}: state '{state or '(empty)'}' of '{plain_title}' has no "
                        f"lane; use one of {', '.join(sorted(s.title() for s in STATE_LANES))}")
                    continue
            else:
                state = section
                lane = SECTION_LANES.get(section.lower())
                if lane is None:
                    problems.append(
                        f"line {number}: '{plain_title}' has no State column and sits under "
                        f"'{section or '(no heading)'}', which is not a lane section "
                        f"({', '.join(sorted(s.title() for s in SECTION_LANES))})")
                    continue
            next_action = cell(next_at)
            reason = cell(reason_at)
            unblock = cell(unblock_at)
            if lane == "Waiting":
                if not reason:
                    reason, next_action = next_action, ""
                split = UNBLOCKS.match(reason)
                if split and not unblock:
                    reason, unblock = split.group(1).strip(), split.group(2).strip()
                if not reason:
                    problems.append(f"line {number}: '{plain_title}' is waiting but gives no "
                                    f"reason; say what it waits on and what would unblock it")
                    continue
            elif lane in ("Next", "In progress") and not next_action:
                problems.append(f"line {number}: '{plain_title}' is {state} but has no concrete "
                                f"next action")
                continue
            cards.append(Card(title, plain_title, lane, state, cell(owner_at), cell(ref_at),
                              next_action, cell(prompt_at), reason, unblock, number))
    seen: dict[str, int] = {}
    for card in cards:
        key = card.plain_title.lower()
        if key in seen:
            problems.append(f"line {card.line}: '{card.plain_title}' is also on line {seen[key]}; "
                            f"each work item needs one row")
        seen.setdefault(key, card.line)
    if problems:
        raise WorkBoardError("\n".join(problems))
    return cards


def by_lane(cards: list[Card]) -> dict[str, list[Card]]:
    lanes: dict[str, list[Card]] = {lane: [] for lane in LANES}
    for card in cards:
        lanes[card.lane].append(card)
    return lanes


def _card_lines(card: Card) -> list[str]:
    lines = [f"**{card.title}**"]
    if card.lane == "Waiting":
        lines.append(f"**Waiting on:** {card.reason}")
        if card.unblock:
            lines.append(f"**Unblocks when:** {card.unblock}")
    if card.next_action:
        lines.append(f"**{'Note' if card.lane == 'Done' else 'Next'}:** {card.next_action}")
    if card.prompt:
        lines.append(f"**Prompt:** {card.prompt}")
    if card.owner:
        lines.append(f"**Owner:** {card.owner}")
    if card.ref:
        lines.append(f"**Branch or PR:** {card.ref}")
    if card.lane == "Waiting" and card.state.lower() in ("decision needed", "review"):
        lines.append(f"**State in WORK:** {card.state}")
    lines.append("[Edit this row in WORK](WORK.md)")
    return lines


def render_board(cards: list[Card]) -> str:
    """The board exactly as obsidian-kanban 2.0.51 writes one (see OBSIDIAN-SETUP.md)."""
    out = ["---", "", "kanban-plugin: board", "view-of: WORK.md", BOARD_UPDATE_BY, "", "---", ""]
    for lane, lane_cards in by_lane(cards).items():
        out += [f"## {lane}", ""]
        if lane == "Done":
            out.append("**Complete**")
        mark = "x" if lane == "Done" else " "
        for card in lane_cards:
            out.append(f"- [{mark}] " + "\n\t".join(_card_lines(card)))
        out += ["", ""]
    out += ["", "", "%% kanban:settings", "```",
            json.dumps(KANBAN_SETTINGS, separators=(",", ":")), "```", "%%"]
    return "\n".join(out)


def _rebase(markdown: str, folder: str = "knowledge") -> str:
    """Rewrite links that are relative to docs/knowledge so they work from docs/."""
    def target(match: re.Match[str]) -> str:
        raw = match.group(1)
        if raw.startswith(("https://", "http://", "mailto:", "#", "/")):
            return match.group(0)
        path, _, anchor = raw.partition("#")
        path = posixpath.normpath(posixpath.join(folder, path))
        return f"]({path}{'#' + anchor if anchor else ''})"
    return LINK_TARGET.sub(target, markdown)


def _who(card: Card) -> list[str]:
    """Who has the task and where the work is, as far as the row says."""
    parts = []
    if card.owner:
        parts.append(f"Owner: {card.owner}")
    if card.ref:
        parts.append(f"Branch or PR: {card.ref}")
    return parts


def render_focus(cards: list[Card], for_home: bool = False) -> str:
    """What HOME shows under "Do this next": one action, a short list, the lane counts.

    By default this is the note docs/knowledge/WORK-FOCUS.md, which HOME embeds;
    its links are relative to docs/knowledge, as in WORK.md, because Obsidian
    resolves an embedded note's links from the note itself. With for_home the
    links are rewritten to work from docs/, for the site build, which puts the
    text into HOME's own page.
    """
    lanes = by_lane(cards)
    ready = lanes["In progress"] + lanes["Next"]
    board = "WORK-BOARD-VIEW.md"
    out = [] if for_home else [FOCUS_NOTE, ""]
    if ready:
        first = ready[0]
        facts = [f"Task: {first.title}", *_who(first), f"Lane: {first.lane}"]
        out += [f"> **{first.next_action}**", ">", "> " + " · ".join(facts), ""]
        others = ready[1:3]
        if others:
            out += ["## Also ready or in progress", ""]
            for card in others:
                who = f" ({'; '.join(_who(card))})" if _who(card) else ""
                out.append(f"- **{card.lane}** · {card.title}{who}: {card.next_action}")
            out.append("")
        more = len(ready) - 1 - len(others)
        if more > 0:
            out += [f"{more} more ready or active item{'s' if more != 1 else ''} on the "
                    f"[Work board]({board}).", ""]
    else:
        out += [f"Nothing is marked Next or In progress. Open the [Work board]({board}) to "
                f"triage: pick a Later or Waiting item and change its state in "
                f"[WORK](WORK.md).", ""]
    counts = " · ".join(f"{lane} {len(lanes[lane])}" for lane in LANES)
    out.append(f"Board now: {counts}.")
    text = "\n".join(out) + "\n"
    return _rebase(text) if for_home else text


def render_unreadable(error: WorkBoardError) -> str:
    """The focus note when WORK.md cannot be read: HOME says so instead of showing an old plan."""
    lines = [FOCUS_NOTE, "",
             "> [!WARNING]",
             "> **The [work board](WORK.md) cannot be read, so there is no next action to show.** "
             "Fix what is listed below, then run `" + REFRESH_COMMAND + "`. The board view says "
             "the same until then.", ">"]
    lines += [f"> - {line}" for line in str(error).splitlines()]
    return "\n".join(lines) + "\n"


def render_unavailable_board(error: WorkBoardError) -> str:
    """The board view when WORK.md cannot be read: a notice, never the lanes of an older board."""
    lines = ["# Work board view", "",
             "<!-- Made from WORK.md on this computer by tooling/knowledge/live_status.py or "
             "work_board.py --write. Not committed; do not edit. -->", "",
             "> [!WARNING]",
             "> **No lanes are shown because the [work board](WORK.md) cannot be read.** "
             "Fix what is listed below, then run `" + REFRESH_COMMAND + "`.", ">"]
    lines += [f"> - {line}" for line in str(error).splitlines()]
    return "\n".join(lines) + "\n"


def legacy_board(cards: list[Card]) -> str:
    """The board view exactly as this tool wrote it while it was committed."""
    return render_board(cards).replace(BOARD_UPDATE_BY, LEGACY_UPDATE_BY, 1)


def legacy_focus_block(cards: list[Card]) -> str:
    """HOME's generated block exactly as this tool wrote it while it was committed."""
    body = render_focus(cards, for_home=True).rstrip("\n")
    return f"{LEGACY_FOCUS_OPEN}\n## Do this next\n\n{body}\n{LEGACY_FOCUS_END}"


EMBED_LINE = re.compile(r" {0,3}" + re.escape(FOCUS_EMBED) + r"[ \t]*")


def focus_embed_span(home: str) -> tuple[int, int] | None:
    """Where HOME shows the focus note, as (start, end) of the embed in `home`, or None.

    It counts only once, on a line of its own under "Do this next", indented at
    most three spaces (four, or a tab, make a code block), and outside any HTML
    comment or code fence, where it would show nothing. A second live embed
    anywhere makes it None. The site replaces exactly this span, so a literal
    copy in an example stays as it is.
    """
    found: list[tuple[int, int]] = []
    others = 0
    section, fence, comment = False, "", False
    offset = 0
    for raw in home.splitlines(keepends=True):
        start, offset = offset, offset + len(raw)
        line = raw.rstrip("\r\n")
        if fence:
            mark = re.match(r" {0,3}(`{3,}|~{3,})", line)
            if mark and mark.group(1)[0] == fence[0] and len(mark.group(1)) >= len(fence):
                fence = ""
            continue
        if not comment:
            mark = re.match(r" {0,3}(`{3,}|~{3,})", line)
            if mark:
                fence = mark.group(1)
                continue
        visible, rest = "", line
        while rest:
            if comment:
                end = rest.find("-->")
                if end < 0:
                    rest = ""
                    break
                rest, comment = rest[end + 3:], False
            else:
                begin = rest.find("<!--")
                if begin < 0:
                    visible, rest = visible + rest, ""
                else:
                    visible, rest, comment = visible + rest[:begin], rest[begin + 4:], True
        heading = HEADING.match(visible.strip())
        if heading:
            section = _plain(heading.group(1)).lower() == "do this next"
            continue
        if visible == line and EMBED_LINE.fullmatch(line):
            at = start + line.index(FOCUS_EMBED)
            if section:
                found.append((at, at + len(FOCUS_EMBED)))
            else:
                others += 1                    # an embed anywhere else is never right
    return found[0] if len(found) == 1 and not others else None


def home_embeds_focus(home: str) -> bool:
    """Whether HOME shows the focus note where it belongs: see focus_embed_span."""
    return focus_embed_span(home) is not None


def _read(path: Path) -> str | None:
    return path.read_bytes().decode("utf-8") if path.is_file() else None


def _console(text: str) -> str:
    """Messages quote task titles; keep them printable on a non-UTF-8 Windows console."""
    return text.encode("ascii", "backslashreplace").decode("ascii")


def views(work: str) -> dict[Path, str]:
    """Both views for this WORK.md text. Raises WorkBoardError when it cannot be read."""
    cards = parse_work(work)
    return {BOARD: render_board(cards), FOCUS: render_focus(cards)}


def problems(root: Path) -> list[str]:
    """Why WORK.md in this checkout cannot be read; empty when it can.

    Only WORK.md is checked. The views are made from it where they are read
    and never committed, so there is no committed copy to be out of date.
    A checkout without WORK.md has no board to check.
    """
    work = _read(root / WORK)
    if work is None:
        return []
    try:
        parse_work(work)
    except WorkBoardError as error:
        return [_console(f"{WORK.as_posix()}: {line}") for line in str(error).splitlines()]
    return []


def write(root: Path) -> list[Path]:
    """Make both views in this checkout; returns the files whose content changed.

    Raises WorkBoardError, and writes nothing, when WORK.md cannot be read.
    """
    work = _read(root / WORK)
    if work is None:
        raise WorkBoardError(f"{WORK.as_posix()} is missing")
    changed = []
    for path, content in views(work).items():
        if _read(root / path) != content:
            (root / path).write_bytes(content.encode("utf-8"))
            changed.append(path)
    return changed


def refresh(root: Path) -> tuple[list[Path], list[str]]:
    """Make the views in the checkout `root`, as live_status.py does in the main checkout.

    Returns the files written and the problems found. When WORK.md cannot be
    read, or is gone while views from an earlier refresh are still here, both
    views say so instead, so neither HOME nor the board shows an old plan as if
    it were current. A checkout that has neither WORK.md nor a view is left alone.
    """
    if _read(root / WORK) is None:
        if not any((root / path).exists() for path in GENERATED):
            return [], []
        error = WorkBoardError(f"{WORK.as_posix()} is missing")
    else:
        try:
            return write(root), []
        except WorkBoardError as caught:
            error = caught
    written = []
    for path, note in ((BOARD, render_unavailable_board(error)), (FOCUS, render_unreadable(error))):
        if _read(root / path) != note:
            (root / path).write_bytes(note.encode("utf-8"))
            written.append(path)
    return written, [_console(f"{WORK.as_posix()}: {line}") for line in str(error).splitlines()]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--write", action="store_true",
                      help="make the board view and HOME's focus note in this checkout (never committed)")
    mode.add_argument("--check", action="store_true",
                      help="fail when WORK.md cannot be read (default)")
    args = parser.parse_args(argv)
    if args.write:
        try:
            changed = write(ROOT)
        except WorkBoardError as error:
            for line in str(error).splitlines():
                print("ERROR: " + _console(line))
            return 2
        for path in changed:
            print(f"Updated {path.as_posix()}")
        if not changed:
            print("Work views already match WORK.md.")
        return 0
    issues = problems(ROOT)
    for issue in issues:
        print("ERROR: " + issue)
    if not issues:
        print("WORK.md can be read: every row has a lane.")
    return int(bool(issues))


if __name__ == "__main__":
    sys.exit(main())
