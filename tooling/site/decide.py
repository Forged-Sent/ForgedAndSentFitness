"""Generate the Decide page: the open questions, and what the team thinks of each.

The questions come from the checked-out branch (decision records and the Atlas).
The answers come from the GitHub snapshot and were typed by people, so every
word of them is escaped here as text and the whole page then passes through the
same sanitizer as proposed pages (``Proposed.tsx``). The page's controls are
added in the browser by ``decide.inline.js``; without it the page still reads.

Python 3.11+, stdlib only.
"""
from __future__ import annotations

import json
from pathlib import Path
import sys

from content import REPO_URL, cell

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "decide"))
import answers as answer_rules  # noqa: E402
import effects as decision_effects  # noqa: E402
import glossary  # noqa: E402
import people as people_rules  # noqa: E402
import priority  # noqa: E402
import questions as question_source  # noqa: E402
import unrecorded  # noqa: E402

TITLE = "Decisions we need to make"
HOW = "You post what you think, Chad is told, and he decides."
SIGN_IN = ("The first time you post, you are asked to sign in to GitHub. "
           "Your GitHub name shows beside your answer on this public page.")
P18 = "docs/reviews/2026-11-10-prototype-to-flutter/prompts/P18-apply-a-decision.md"
AREA_NOTE = ("This is an area note, not a question yet. Don't answer here; its questions come with its contract.")
TIER_NOTES = {
    "now": "Their answers hold up the build that comes next.",
    "next": "Their answers hold up the build after it, the way to the Board, or an approved contract.",
    "later": "Nothing sooner waits on these.",
}


def plural(count: int, one: str, many: str | None = None) -> str:
    return f"{count} {one if count == 1 else many or one + 's'}"


def view(root: Path, snapshot: dict) -> dict:
    """Questions with the answers that count: from the team, valid, newest per person."""
    data = question_source.load(root)
    known, decided = question_source.by_id(data), question_source.decided_ids(data)
    valid = []
    for answer in snapshot.get("answers") or []:
        status, question, key = answer_rules.check(
            {"question": answer.get("question", ""), "option": answer.get("option", ""),
             "note": answer_rules.clean_note(str(answer.get("note", "")))}, known, decided)
        login = answer.get("author", "")
        if status != "ok" or not answer_rules.LOGIN.fullmatch(login) or type(answer.get("number")) is not int:
            continue
        valid.append({"number": answer["number"], "author": login, "created_at": str(answer.get("created_at", "")),
                      "question": question["id"], "key": key, "label": answer_rules.SPECIAL.get(key, key),
                      "note": answer_rules.clean_note(str(answer.get("note", "")))})
    current = answer_rules.newest_per_person(valid)
    try:
        config, people_error = people_rules.load(root), ""
    except (ValueError, OSError) as error:
        # A people file that cannot be read asks nobody, and says why under Needs your attention.
        config, people_error = people_rules.parse("default: []\nalways: []\n"), str(error)
    # When GitHub could not be asked, nothing is known about who answered: no card may say "nobody".
    # The same when the snapshot was made without asking at all: no "answers" in it is not an empty list.
    unread = bool(snapshot.get("answers_error")) or "answers" not in snapshot
    cards = []
    for question in data["questions"]:
        mine = [a for a in current if a["question"] == question["id"]]
        tally: dict[str, int] = {}
        for answer in mine:
            tally[answer["key"]] = tally.get(answer["key"], 0) + 1
        # A question from an Atlas built before tiers and codes reads as Later, with no code.
        question = {"code": "", "codeStored": False, "codeProblem": "", "unblocksAlone": 0, **question,
                    "tier": question.get("tier") or ("" if question.get("practice") else "later")}
        cards.append({**question, "answers": mine, "tally": tally, "unread": unread,
                      # A people file that cannot be read asks nobody, as the notice does.
                      "asked": [] if people_error else people_rules.asked(config, question),
                      "peopleError": bool(people_error)})
    real = [card for card in cards if not card["practice"]]
    terms = glossary.load(root)
    return {"cards": cards, "decided": data["decided"], "unread": unread, "terms": terms,
            "priority": data.get("priority") or {}, "start": priority.start_here(real),
            "uncoded": [{"id": c["id"], "path": c["path"], "code": c["code"], "problem": c["codeProblem"]}
                        for c in real if c["kind"] == "record" and (not c.get("codeStored") or c.get("codeProblem"))],
            "unglossed": [{"id": c["id"], "path": c["path"], "terms": found} for c in real if c["kind"] == "record"
                          for found in [glossary.misses(c["title"], [o["text"] for o in c["options"]], terms)] if found],
            # An area note is not a question yet: it is shown, under Later, and counted nowhere.
            "open": sum(not priority.placeholder(c) for c in real),
            "answered": sum(bool(c["answers"]) for c in real if not priority.placeholder(c)),
            "waiting": [{"id": c["id"], "title": c["title"], "answers": c["answers"]} for c in real
                        if c["answers"] and not priority.placeholder(c)],
            "needs": [d for d in data["decided"] if d["needsUpdate"]],
            "unmentioned": unmentioned(config, people_error, cards, snapshot.get("people")),
            "unrecorded": unrecorded_in_pulls(root, snapshot)}


def unmentioned(config: dict, error: str, cards: list[dict], checked: dict | None) -> dict:
    """Names that are asked and can never be mentioned: drift, listed under Needs your attention.

    What can be told without GitHub is told here; whether a person is a collaborator is what
    the snapshot read from GitHub at build time. When it could not be read, that is said.
    """
    organisation = answer_rules.REPOSITORY.split("/")[0]
    drift = {(p["name"], p["why"]): p for p in people_rules.problems(config, organisation)}
    for card in cards:
        for name in card.get("asked", []):
            why = people_rules.offline(name, organisation) or (
                people_rules.UNLISTED_TEAM if people_rules.is_team(name)
                and name.casefold() not in people_rules.teams_named(config) else "")
            if why:
                drift.setdefault((name, why), {"name": name, "where": card.get("path") or card["id"], "why": why})
    states = (checked or {}).get("states") or {}
    unchecked = []
    for name, state in states.items():
        if state == people_rules.UNCHECKED:
            # GitHub could not be asked about this one name this time: said apart, not called drift.
            unchecked.append(name)
        elif state != people_rules.OK and not people_rules.offline(name, organisation):
            drift.setdefault((name, state), {"name": name, "where": people_rules.PEOPLE + " or a record's ask field",
                                             "why": state})
    return {"error": error, "unchecked": checked is None or bool((checked or {}).get("error")),
            "uncheckedNames": sorted(unchecked, key=str.casefold),
            "drift": sorted(drift.values(), key=lambda p: (p["name"].casefold(), p["why"]))}


def unrecorded_in_pulls(root: Path, snapshot: dict) -> list[dict]:
    """For each open pull request: BLOCKED or Your call added to a contract or a prompt with no open record beside it."""
    found = []
    for pr in snapshot.get("pull_requests") or []:
        documents = pr.get("documents") or {}
        if not documents or pr.get("proposal_error"):
            continue
        removed = [change["path"] for change in pr.get("changed_docs") or [] if change.get("status") == "removed"]
        for entry in unrecorded.for_pull_request(root, documents, removed):
            found.append({"number": int(pr["number"]), **entry})
    return found


def expand_fixtures(answers: list[dict], root: Path) -> list[dict]:
    """Made-up answers may name an option by its letter alone; give each the option's words.

    Only for the local look with --answer-fixtures. A posted answer always carries the words.
    """
    known = question_source.by_id(question_source.load(root))
    expanded = []
    for answer in answers:
        question, option = known.get(answer.get("question", "")), str(answer.get("option", ""))
        if question and len(option) == 1 and any(o["key"] == option for o in question["options"]):
            answer = {**answer, "option": answer_rules.option_label(option, question)}
        expanded.append(answer)
    return expanded


def holds_text(holds: dict) -> str:
    names: dict[str, dict] = {}
    for screen in holds["screens"]:
        names[screen["id"]] = {"label": screen["label"], "whole": True, "parts": 0}
    for item in holds["items"]:
        entry = names.setdefault(item["screen"], {"label": item["screenLabel"], "whole": False, "parts": 0})
        entry["parts"] += 1
    listed = [entry["label"] + (" (all of it)" if entry["whole"] else f" ({plural(entry['parts'], 'part')})")
              for entry in names.values()]
    text = (f"{plural(len(names), 'screen waits', 'screens wait')} on this: {', '.join(listed)}." if names
            else "No screen waits on this yet.")
    if holds["release"]:
        text += f" So {'does' if len(holds['release']) == 1 else 'do'} {plural(len(holds['release']), 'release check')}."
    return text


def changes(card: dict) -> list[str]:
    """Folded: the contracts, screens, board rows and prompts an answer reaches."""
    holds, lines = card["holds"], []

    def group(title, rows):
        if rows:
            lines.append(f"<p><strong>{cell(title)}</strong></p>")
            lines.append("<ul>" + "".join(f"<li>{cell(row)}</li>" for row in rows) + "</ul>")

    group("Contracts", [e["label"] for e in card["affected"] if e["kind"] == "contract"])
    group("Named by the record, with nothing written here for it yet", card.get("notHere") or [])
    group("Screens", [s["label"] for s in holds["screens"]])
    group("Parts of screens", [f"{i['screenLabel']}: {i['label']}" for i in holds["items"]])
    group("Release checks", holds["release"])
    group("Rows on the work board", holds["rows"])
    group("Task prompts", [e["label"] for e in card["affected"] if e["kind"] == "prompt"])
    return lines or ["<p>Nothing else in the project is tied to this yet.</p>"]


def shown_code(card: dict) -> str:
    """The short code; one not stored yet is marked, because only a stored code is fixed."""
    if not card.get("code"):
        return ""
    return card["code"] + ("" if card.get("codeStored") else " (provisional)")


def badge(card: dict) -> str:
    """The tier and the short code, as the card, Start here and the Atlas show them."""
    parts = [f"<strong>{cell(priority.LABELS[card['tier']])}</strong>"] if card.get("tier") else []
    if card.get("code"):
        parts.append(cell(shown_code(card)))
    return " · ".join(parts)


def card_html(card: dict, terms: list[dict] | None = None) -> str:
    ident = card["id"]
    used: set[str] = set()

    def plain(text: str) -> str:
        """Each glossary term is spelled out the first time this card uses it."""
        return glossary.expand(text, terms or [], used)

    out = [f'<section id="{ident}">']
    if badge(card):
        out.append(f'<p id="tier-{ident}">{badge(card)}</p>')
    out.append(f"<h3>{cell(plain(card['title']))}</h3>")
    if card["practice"]:
        out.append("<p><strong>This is a practice question.</strong> Nothing in the app depends on it and it is "
                   "left out of every count. Use it to try posting an answer.</p>")
    if priority.placeholder(card):
        # Not a question yet: no choices, nothing to post. It waits for its contract's own records.
        out.append(f'<p id="area-{ident}"><strong>{cell(AREA_NOTE)}</strong></p>')
        paragraphs = "".join(f"<p>{cell(plain(line))}</p>" for line in card["detail"].split("\n") if line.strip())
        out.append(paragraphs)
        out.append(f'<p id="waits-{ident}"><strong>What waits on it.</strong> {cell(holds_text(card["holds"]))}</p>')
        out.append(f'<details id="changes-{ident}"><summary>What it is tied to</summary>')
        out.extend(changes(card))
        out.append("</details></section>")
        return "\n".join(out)
    paragraphs = "".join(f"<p>{cell(plain(line))}</p>" for line in card["detail"].split("\n") if line.strip())
    if paragraphs and card["options"]:
        # The title is the question in one sentence. The record's own explanation stays one tap away.
        out.append(f'<details id="more-{ident}"><summary>More about this question</summary>{paragraphs}</details>')
    elif paragraphs:
        out.append(paragraphs)
    out.append(f'<p id="waits-{ident}"><strong>What waits on it.</strong> {cell(holds_text(card["holds"]))}</p>')
    asked = (", ".join(cell(name) for name in card.get("asked", [])) or "nobody is named for it") if not card.get(
        "peopleError") else "not known: the list of who is asked could not be read when this page was built"
    opened = (f"Opened {cell(card['opened'])}." if card.get("opened")
              else "Opened before it had a decision record, so no date is recorded.")
    out.append(f'<p id="asked-{ident}"><strong>Asked:</strong> {asked}. {opened}</p>')
    if card["options"]:
        # The choices' words are what an answer carries, compared exactly: never changed here.
        words = glossary.unexplained([o["text"] for o in card["options"]], terms or [], used)
        if words:
            out.append(f'<p id="words-{ident}"><strong>Words in the choices:</strong> {cell("; ".join(words))}.</p>')
        out.append("<p><strong>The choices</strong></p>")
        out.append(f'<ul id="options-{ident}">')
        for option in card["options"]:
            mark = f' <em id="pick-{ident}--{option["key"]}">Claude&#39;s recommendation</em>' if option["recommended"] else ""
            out.append(f'<li id="opt-{ident}--{option["key"]}"><strong>{option["key"]}.</strong> {cell(option["text"])}{mark}</li>')
        out.append("</ul>")
        out.append("<p>You can also answer &quot;None of these&quot; or &quot;I need more information&quot;.</p>")
    else:
        out.append(f'<p id="unwritten-{ident}">The choices for this one are not written yet. '
                   "Say what you think in your own words.</p>")
    out.append(f'<div id="post-{ident}"><p><em>Posting an answer needs JavaScript turned on in this browser.</em></p></div>')
    if card["answers"]:
        counts = " · ".join(f"{cell(answer_rules.SPECIAL.get(key, key))}: {count}"
                            for key, count in sorted(card["tally"].items()))
        out.append(f'<div id="think-{ident}">')
        out.append(f"<p><strong>What people think.</strong> {plural(len(card['answers']), 'person has', 'people have')} "
                   f"answered. {counts}</p>")
        out.append("<ul>")
        for answer in card["answers"]:
            note = "<br>".join(cell(line) for line in answer["note"].split("\n") if line.strip())
            link = f'{REPO_URL}/issues/{answer["number"]}'
            out.append(f"<li><strong>{cell(answer['author'])}</strong>: {cell(answer['label'])}"
                       + (f"<br>{note}" if note else "")
                       + f'<br><a href="{link}">Chad: accept this</a></li>')
        out.append("</ul></div>")
    elif card.get("unread"):
        out.append(f'<p id="unread-{ident}"><strong>What people think.</strong> The answers could not be read when this page '
                   "was built, so it is not known whether anyone has answered.</p>")
    else:
        out.append(f'<p id="quiet-{ident}"><strong>What people think.</strong> Nobody has answered yet.</p>')
    out.append(f'<details id="changes-{ident}"><summary>What an answer changes</summary>')
    out.extend(changes(card))
    out.append("</details></section>")
    return "\n".join(out)


def apply_brief(record: dict) -> str:
    """What P18 is given for one decided record: the same words the Atlas's copy button gives."""
    return decision_effects.apply_brief(record)


def decided_html(record: dict) -> str:
    ident = record["id"]
    out = [f'<section id="apply-{ident}">', f"<h3>{cell(record['title'])}</h3>",
           f"<p><strong>Decided {cell(record['decidedOn'])}.</strong> {cell(record['answer'])}</p>",
           "<p>Still to update for this decision:</p>", "<ul>"]
    out += [f"<li>Needs update: {cell(entry['label'])}</li>" for entry in record["needsUpdate"]]
    out += ["</ul>", f'<p id="prompt-{ident}">Chad: an agent applies these with prompt P18.</p>', "</section>"]
    return "\n".join(out)


def page(data: dict, fixtures: bool = False) -> str:
    cards = data["cards"]
    real = [card for card in cards if not card["practice"]]
    lines = ["---", "title: " + json.dumps(TITLE), "---", "", "# " + TITLE, ""]
    if fixtures:
        lines += ["> **TEST FIXTURES. The answers shown below are made up for a local check. Nobody posted them.**", ""]
    if data.get("unread"):
        lines += ["> **The answers could not be read when this page was built, so none are shown. They are not lost.**", ""]
    answered = "" if data.get("unread") else f'{plural(data["answered"], "has", "have")} an answer so far.'
    rule = (data.get("priority") or {}).get("rule", "")
    lines += [f'<p id="decide-rule"><strong>Which come first.</strong> {cell(rule)}</p>' if rule else "",
              f"<p>{HOW}</p>", f"<p>{SIGN_IN}</p>",
              f'<p id="decide-count">{plural(data["open"], "question is", "questions are")} open. {answered}</p>']
    # "Only the questions nobody has answered" cannot be offered when that is not known.
    lines += ([] if data.get("unread") else ['<div id="decide-filter"></div>']) + [""]
    start = data.get("start") or []
    if start:
        lines += ["## Start here", "",
                  "<p>At most ten questions to answer first: Needed now, then Next, and within those the ones whose "
                  "answer alone frees something in the Atlas.</p>", '<ol id="decide-start">']
        for card in start:
            alone = (f" Its answer alone frees {plural(card['unblocksAlone'], 'item')}." if card.get("unblocksAlone") else "")
            lines.append(f'<li><a href="#{card["id"]}">{cell(shown_code(card) or card["title"])}</a> · '
                         f'{badge({**card, "code": ""})} · {cell(card["title"].rstrip())}'
                         f'{"" if card["title"].rstrip()[-1:] in ".?!" else "."}{cell(alone)}</li>')
        lines += ["</ol>", ""]
    for tier in priority.TIERS:
        group = [card for card in real if card.get("tier") == tier]
        notes = sum(priority.placeholder(card) for card in group)
        also = f" Below them, {plural(notes, 'area note')}: not questions yet, and counted nowhere." if notes else ""
        lines += [f"## {priority.LABELS[tier]} · {len(group) - notes}", "", f"<p>{TIER_NOTES[tier]}{also}</p>", ""]
        # Area notes after the questions of the tier.
        group.sort(key=priority.placeholder)
        for card in group:
            lines += [card_html(card, data.get("terms")), ""]
        if not group:
            lines += [f"<p>No question is {priority.LABELS[tier].lower()} right now.</p>", ""]
    if not real:
        lines += ["<p>No question is open right now.</p>", ""]
    if data["needs"]:
        lines += ["## Decided, still to apply", "",
                  "<p>Chad has decided these. The files listed under each still say what they said before.</p>", ""]
        for record in data["needs"]:
            lines += [decided_html(record), ""]
    for card in cards:
        if card["practice"]:
            lines += ["## Try it: a practice question", "", card_html(card, data.get("terms")), ""]
    return "\n".join(lines)


def write(destination: Path, data: dict, root: Path, fixtures: bool = False) -> None:
    folder = destination / "decide"
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "index.md").write_text(page(data, fixtures), encoding="utf-8")
    template = root / P18
    if template.is_file():
        # The prompt an agent is given, one file per decided record, for the page's copy button.
        text = template.read_text(encoding="utf-8")
        block = text.split("```text\n", 1)[1].split("\n```", 1)[0] if "```text\n" in text else text
        for record in data["needs"]:
            (folder / f"apply-{record['id']}.txt").write_text(block + apply_brief(record), encoding="utf-8")
