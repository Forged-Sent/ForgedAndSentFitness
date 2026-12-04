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
import questions as question_source  # noqa: E402

TITLE = "Decisions we need to make"
HOW = "You post what you think, Chad is told, and he decides."
SIGN_IN = ("The first time you post, you are asked to sign in to GitHub. "
           "Your GitHub name shows beside your answer on this public page.")
P18 = "docs/reviews/2026-11-10-prototype-to-flutter/prompts/P18-apply-a-decision.md"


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
    # When GitHub could not be asked, nothing is known about who answered: no card may say "nobody".
    unread = bool(snapshot.get("answers_error"))
    cards = []
    for question in data["questions"]:
        mine = [a for a in current if a["question"] == question["id"]]
        tally: dict[str, int] = {}
        for answer in mine:
            tally[answer["key"]] = tally.get(answer["key"], 0) + 1
        cards.append({**question, "answers": mine, "tally": tally, "unread": unread})
    real = [card for card in cards if not card["practice"]]
    return {"cards": cards, "decided": data["decided"], "unread": unread,
            "open": len(real), "answered": sum(bool(c["answers"]) for c in real),
            "waiting": [{"id": c["id"], "title": c["title"], "answers": c["answers"]} for c in real if c["answers"]],
            "needs": [d for d in data["decided"] if d["needsUpdate"]]}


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


def card_html(card: dict) -> str:
    ident = card["id"]
    out = [f'<section id="{ident}">']
    out.append(f"<h2>{cell(card['title'])}</h2>")
    if card["practice"]:
        out.append("<p><strong>This is a practice question.</strong> Nothing in the app depends on it and it is "
                   "left out of every count. Use it to try posting an answer.</p>")
    paragraphs = "".join(f"<p>{cell(line)}</p>" for line in card["detail"].split("\n") if line.strip())
    if paragraphs and card["options"]:
        # The title is the question in one sentence. The record's own explanation stays one tap away.
        out.append(f'<details id="more-{ident}"><summary>More about this question</summary>{paragraphs}</details>')
    elif paragraphs:
        out.append(paragraphs)
    out.append(f'<p id="waits-{ident}"><strong>What waits on it.</strong> {cell(holds_text(card["holds"]))}</p>')
    if card["options"]:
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
    """What P18 is given for one decided record. Plain text, read from the repository only."""
    rows = "\n".join(f"- {entry['path']} ({entry['label']})" for entry in record["needsUpdate"])
    return (f"\n\n=== Decision to apply: {record['id']} ===\n"
            f"Record: {record['path']}\nDecided on: {record['decidedOn']}\n"
            f"Question: {record['title']}\nAnswer: {record.get('answerText', record['answer'])}\n"
            f"\nMarked \"Needs update\" for this decision:\n{rows}\n")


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
    answered = "" if data.get("unread") else f'{plural(data["answered"], "has", "have")} an answer so far. '
    lines += [f"<p>{HOW}</p>", f"<p>{SIGN_IN}</p>",
              f'<p id="decide-count">{plural(data["open"], "question is", "questions are")} open. {answered}'
              "The ones that hold up the most screens come first.</p>"]
    # "Only the questions nobody has answered" cannot be offered when that is not known.
    lines += ([] if data.get("unread") else ['<div id="decide-filter"></div>']) + [""]
    for card in real:
        lines += [card_html(card), ""]
    if not real:
        lines += ["<p>No question is open right now.</p>", ""]
    if data["needs"]:
        lines += ["## Decided, still to apply", "",
                  "<p>Chad has decided these. The files listed under each still say what they said before.</p>", ""]
        for record in data["needs"]:
            lines += [decided_html(record), ""]
    for card in cards:
        if card["practice"]:
            lines += ["## Try it: a practice question", "", card_html(card), ""]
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
