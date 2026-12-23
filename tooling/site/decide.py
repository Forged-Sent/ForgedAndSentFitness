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
import re
import sys

from content import REPO_URL, cell

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "decide"))
import answers as answer_rules  # noqa: E402
import codes as code_rules  # noqa: E402
import effects as decision_effects  # noqa: E402
import glossary  # noqa: E402
import pending as pending_source  # noqa: E402
import people as people_rules  # noqa: E402
import priority  # noqa: E402
import questions as question_source  # noqa: E402
import records as record_reader  # noqa: E402
import unrecorded  # noqa: E402

TITLE = "Decisions we need to make"
HOW = "You post what you think, Chad is told, and he decides."
SIGN_IN = ("The first time you post, you are asked to sign in to GitHub. "
           "Your GitHub name shows beside your answer on this public page.")
P18 = "docs/reviews/2026-11-10-prototype-to-flutter/prompts/P18-apply-a-decision.md"
AREA_NOTE = ("This is an area note, not a question yet. Don't answer here; its questions come with its contract.")
PENDING_NOTE = ("Chad has not approved the change that writes these yet, so their wording may still change. "
                "You can answer them now and your answer counts. His decision is written down once he approves "
                "that change.")
CONTRACTS_NOTE = ("Only Chad approves a contract. There is nothing to post for these here: each is "
                  "listed so the one that holds up the next build is seen first.")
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
    pending = pending_questions(root, snapshot, data)
    # A question still in a pull request takes answers too. Main's record wins for an id it has.
    checkable = {**{question["id"]: question for question in pending}, **known}
    valid = []
    for answer in snapshot.get("answers") or []:
        status, question, key = answer_rules.check(
            {"question": answer.get("question", ""), "option": answer.get("option", ""),
             "note": answer_rules.clean_note(str(answer.get("note", "")))}, checkable, decided)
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
    for question in pending:
        question.update(answers_of(current, question["id"]), unread=unread)
    cards = []
    for question in data["questions"]:
        found = answers_of(current, question["id"])
        mine, tally = found["answers"], found["tally"]
        # A question from an Atlas built before tiers and codes reads as Later, with no code.
        question = {"code": "", "codeStored": False, "codeProblem": "", "unblocksAlone": 0, **question,
                    "tier": question.get("tier") or ("" if question.get("practice") else "later")}
        cards.append({**question, "detail": full_detail(root, question), "answers": mine, "tally": tally, "unread": unread,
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
            "unrecorded": unrecorded_in_pulls(root, snapshot),
            "pending": pending,
            "contracts": contracts_waiting(data)}


def answers_of(current: list[dict], ident: str) -> dict:
    """The answers that count for one question, and how many chose each answer."""
    mine = [a for a in current if a["question"] == ident]
    tally: dict[str, int] = {}
    for answer in mine:
        tally[answer["key"]] = tally.get(answer["key"], 0) + 1
    return {"answers": mine, "tally": tally}


def full_detail(root: Path, question: dict) -> str:
    """The record's whole Question section. The Atlas shortens it for its panels; this page shows every word."""
    path = question.get("path") or ""
    if question.get("kind") != "record" or not path.startswith("docs/decisions/") or ".." in path:
        return question.get("detail", "")
    try:
        record = record_reader.read((root / path).read_text(encoding="utf-8"), path)
    except OSError:
        record = None
    return "\n".join(record["context"]) if record and record["context"] else question.get("detail", "")


def _main_ids(root: Path, data: dict) -> set[str]:
    """Every decision id main already has, open or decided, with the ids questions had before."""
    found = {name for question in data["questions"] for name in [question["id"], *question.get("aliases", [])]}
    found |= question_source.decided_ids(data)
    folder = root / "docs/decisions"
    for path in sorted(folder.glob("*.md")) if folder.is_dir() else []:
        record = record_reader.read(path.read_text(encoding="utf-8"), path.name)
        if record and record["id"]:
            found.add(record["id"])
    return found


def _tier_by_contract(names: list[str], data: dict) -> tuple[str, str]:
    """The tier of a question or contract the Atlas cannot place yet, from the contracts it names."""
    rules = data.get("priority") or {}
    next_build, after_build = rules.get("next") or {}, rules.get("after") or {}
    contracts = data.get("contracts") or {}
    # Its first contract, as the Atlas tiers a question: one named later only touches it.
    first = next((name for name in names if name in contracts), names[0] if names else "")
    if first and next_build.get("contract") == first:
        return "now", f"It is about {next_build['contract']}, which the next build, {next_build['label']}, waits on."
    if first and after_build.get("contract") == first:
        return "next", f"It is about {after_build['contract']}, which the build after, {after_build['label']}, waits on."
    approved = sorted(n for n in names if (contracts.get(n) or {}).get("status") == "approved")
    if approved:
        return "next", f"It is about an approved contract, {approved[0]}."
    return "later", "Nothing sooner waits on it."


def pending_questions(root: Path, snapshot: dict, data: dict) -> list[dict]:
    """Open records that are only in open pull requests: shown in their tier, and answerable.

    An id main already has is left out: main's record is the one that counts. The same record in
    several pull requests is one entry, with the words of the newest of them.
    """
    found = pending_source.from_documents(snapshot.get("pull_requests") or [], _main_ids(root, data))
    shown = pending_codes(root, list(found.values()))
    for question in found.values():
        question["tier"], question["tierReason"] = _tier_by_contract(question["affects"], data)
        given = shown.get(question["id"]) or {}
        question["code"], question["codeStored"] = given.get("code", ""), bool(given.get("stored"))
    rank = {tier: n for n, tier in enumerate(priority.TIERS)}
    return sorted(found.values(), key=lambda q: (rank[q["tier"]], -len(q["numbers"]), q["id"]))


def pending_codes(root: Path, questions: list[dict]) -> dict[str, dict]:
    """A short code for each question still in a pull request, as codes.py would give it once it lands.

    Main's codes come first and are kept as they are shown, stored or not, so a question still in
    a pull request takes the next number after them and never a code a card from main shows.
    """
    try:
        main = code_rules.load(root)
        contracts = code_rules.contract_paths(root)
    except OSError:
        return {}
    given = code_rules.assign(main, contracts)
    held = [{**record, "code": (given.get(record["id"]) or {}).get("code") or record.get("code", "")} for record in main]
    # A code a pull request stores is kept only when no card from main shows it: main's card keeps its own.
    shown = {record["code"] for record in held if record["code"]}
    extra = [{"id": q["id"], "status": "open", "affects": q["affects"], "practice": False,
              "code": "" if q.get("code", "") in shown else q.get("code", "")} for q in questions]
    result = code_rules.assign(held + extra, contracts)
    return {q["id"]: result[q["id"]] for q in questions if q["id"] in result}


def contracts_waiting(data: dict) -> list[dict]:
    """Contracts still proposed, the one the next build waits on first."""
    rank = {tier: n for n, tier in enumerate(priority.TIERS)}
    found = []
    for ident, contract in (data.get("contracts") or {}).items():
        if contract.get("status") != "proposed":
            continue
        tier, why = _tier_by_contract([ident], data)
        found.append({"id": ident, "title": contract.get("title") or ident, "path": contract.get("path") or "",
                      "tier": tier, "tierReason": why})
    number = lambda c: int(re.sub(r"\D", "", c["id"]) or 0)  # noqa: E731
    return sorted(found, key=lambda c: (rank[c["tier"]], number(c), c["id"]))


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


_UPPER = re.compile(r"(?:[a-z]\d+[a-z]?|ai|adr|pr|prs|uuid|fns)\Z")


def short_name(card: dict) -> str:
    """The few words people use for a question: its record's id without the date, as words.

    "2026-12-06-today-mission-complete" is "Today mission complete", "...-s4a-w2-two-phones" is
    "S4a W2 two phones". A question with no record has no short name: its title is its name.
    """
    ident = str(card.get("id") or "")
    if not record_reader.DECISION_ID.fullmatch(ident):
        return ""
    words = ident[11:].split("-")
    out = []
    for word in words:
        if out and out[-1] == "FNS" and word.isdigit():
            out[-1] = f"FNS-{word}"
            continue
        if word in ("prs",):
            out.append("PRs")
        elif _UPPER.fullmatch(word):
            out.append(word.upper() if not re.fullmatch(r"[a-z]\d+[a-z]", word) else word[0].upper() + word[1:])
        else:
            out.append(word)
    text = " ".join(out)
    return text[:1].upper() + text[1:]


def badge(card: dict) -> str:
    """The tier, the short code and the short name, as the card, Start here and the Atlas show them."""
    parts = [f"<strong>{cell(priority.LABELS[card['tier']])}</strong>"] if card.get("tier") else []
    if card.get("code"):
        parts.append(cell(shown_code(card)))
    if short_name(card):
        parts.append(f"<em>{cell(short_name(card))}</em>")
    return " · ".join(parts)


def choices_html(card: dict, terms: list[dict] | None, used: set[str], plain, full: dict, why: dict,
                 sides: dict) -> list[str]:
    """The choices, what each means, and the place the page's script puts the Post button."""
    ident, out = card["id"], []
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
        out.extend(explanation_html(ident, card["options"], full, why, plain, sides))
    else:
        out.append(f'<p id="unwritten-{ident}">The choices for this one are not written yet. '
                   "Say what you think in your own words.</p>")
    out.append(f'<div id="post-{ident}"><p><em>Posting an answer needs JavaScript turned on in this browser.</em></p></div>')
    return out


def think_html(card: dict) -> list[str]:
    """What the team has answered so far, or that nobody has, or that it could not be read."""
    ident, out = card["id"], []
    # An answer to a question still in a pull request can be accepted once that pull request merges.
    accept = ("Chad: accept this after approving " + " or ".join(f"#{n}" for n in card["numbers"])
              if card.get("pending") else "Chad: accept this")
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
                       + f'<br><a href="{link}">{accept}</a></li>')
        out.append("</ul></div>")
    elif card.get("unread"):
        out.append(f'<p id="unread-{ident}"><strong>What people think.</strong> The answers could not be read when this page '
                   "was built, so it is not known whether anyone has answered.</p>")
    else:
        out.append(f'<p id="quiet-{ident}"><strong>What people think.</strong> Nobody has answered yet.</p>')
    return out


def words_html(ident: str, texts: list[str], terms: list[dict] | None) -> list[str]:
    """Each glossary term the card uses, with what it means: short names and acronyms, said plainly."""
    found = glossary.used_in("\n".join(texts), terms or [])
    if not found:
        return []
    items = "".join(f"<li><strong>{cell(entry['shown'])}</strong>: {cell(entry['spelled'])}."
                    + (f" {cell(entry['means'])}" if entry.get("means") else "") + "</li>" for entry in found)
    return [f'<details id="words-used-{ident}" open><summary>Words on this card</summary><ul>{items}</ul></details>']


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
    out.extend(words_html(ident, [card["title"], card["detail"], *[o["text"] for o in card["options"]]], terms))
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
    sides: dict = {}
    about, full, why = explained(card["detail"], [o["key"] for o in card["options"]], sides)
    if about:
        # The question in full, open: a man should not have to look for what he is deciding.
        out.append(f'<div id="about-{ident}"><p><strong>What this is about</strong></p>'
                   + "".join(f"<p>{cell(plain(line))}</p>" for line in about) + "</div>")
    out.append(f'<p id="waits-{ident}"><strong>What waits on it.</strong> {cell(holds_text(card["holds"]))}</p>')
    asked = (", ".join(cell(name) for name in card.get("asked", [])) or "nobody is named for it") if not card.get(
        "peopleError") else "not known: the list of who is asked could not be read when this page was built"
    opened = (f"Opened {cell(card['opened'])}." if card.get("opened")
              else "Opened before it had a decision record, so no date is recorded.")
    out.append(f'<p id="asked-{ident}"><strong>Asked:</strong> {asked}. {opened}</p>')
    out.extend(choices_html(card, terms, used, plain, full, why, sides))
    out.extend(think_html(card))
    out.append(f'<details id="changes-{ident}"><summary>What an answer changes</summary>')
    out.extend(changes(card))
    out.append("</details></section>")
    return "\n".join(out)


_IN_FULL = re.compile(r"([A-Z]) in full[.:]?\s+(.+)\Z", re.S)
_WHY = re.compile(r"Why ([A-Z])[.:]?\s+(.+)\Z", re.S)
_SIDE = re.compile(r"(Pros|Cons) of ([A-Z]):\s+(.+)\Z", re.S)


def explained(detail: str, keys: list[str], sides: dict | None = None) -> tuple[list[str], dict[str, str], dict[str, str]]:
    """The record's own words, split: what the question is about, what each choice means, and why the pick.

    A record says each choice in full in a paragraph that starts "A in full." and gives the pick's
    reason in one that starts "Why A". Nothing is reworded here; a paragraph that is neither stays
    with the question.
    """
    about, full, why = [], {}, {}
    for line in (detail or "").split("\n"):
        line = line.strip()
        if not line:
            continue
        match, reason, side = _IN_FULL.match(line), _WHY.match(line), _SIDE.match(line)
        if side and side[2] in keys and sides is not None:
            # "Pros of A: one · two." A list in the record's own words, one item per " · ".
            items = [item.strip().rstrip(".").strip() for item in side[3].split(" · ")]
            sides.setdefault(side[2], {}).setdefault(side[1].lower(), []).extend(i for i in items if i)
        elif side and side[2] in keys:
            continue
        elif match and match[1] in keys and match[1] not in full:
            full[match[1]] = match[2].strip()
        elif reason and reason[1] in keys and reason[1] not in why:
            why[reason[1]] = reason[2].strip()
        else:
            about.append(line)
    return about, full, why


def explanation_html(ident: str, options: list[dict], full: dict[str, str], why: dict[str, str],
                     plain=lambda text: text, sides: dict | None = None) -> list[str]:
    """Each choice with what it means for him, its pros and cons, then the pick's reason."""
    sides = sides or {}
    if not options or not (full or why or sides):
        return []
    out = [f'<div id="explain-{ident}">', "<p><strong>What each choice means</strong></p>"]
    for option in options:
        key = option["key"]
        mark = " &#40;Claude&#39;s recommendation&#41;" if option["recommended"] else ""
        words = full.get(key) or ("" if sides.get(key) else
                                  "The record says nothing more about this choice than its words above.")
        out.append(f'<p id="means-{ident}--{key}"><strong>{key}.</strong>{mark} {cell(plain(words))}</p>')
        for name, label in (("pros", "Pros"), ("cons", "Cons")):
            items = (sides.get(key) or {}).get(name) or []
            if items:
                out.append(f'<p id="{name}-{ident}--{key}"><em>{label}</em></p><ul id="{name}-list-{ident}--{key}">'
                           + "".join(f"<li>{cell(plain(item))}</li>" for item in items) + "</ul>")
    for key, reason in why.items():
        out.append(f'<p id="why-pick-{ident}--{key}"><strong>Why Claude recommends {key}.</strong> {cell(plain(reason))}</p>')
    out.append("</div>")
    return out


def pending_html(question: dict, terms: list[dict] | None = None) -> str:
    """A question only in an open pull request: its words and choices, and a way to answer it."""
    ident = question["id"]
    used: set[str] = set()

    def plain(text: str) -> str:
        return glossary.expand(text, terms or [], used)

    tier = cell(priority.LABELS[question["tier"]])
    parts = [f"<strong>{tier}</strong>"]
    if question.get("code"):
        parts.append(cell(shown_code(question)))
    if short_name(question):
        parts.append(f"<em>{cell(short_name(question))}</em>")
    links = ", ".join(f'<a href="{REPO_URL}/pull/{n}">#{n}</a>' for n in question["numbers"])
    out = [f'<section id="{ident}">', f'<p id="tier-{ident}">{" · ".join(parts)}</p>',
           f"<h3>{cell(plain(question['title']))}</h3>"]
    out.extend(words_html(ident, [question["title"], question["detail"], *[o["text"] for o in question["options"]]],
                          terms))
    out += [f'<p id="pending-{ident}"><strong>Wording not approved yet.</strong> It is written in proposed change {links}. '
            "You can answer it now. Chad records his decision once he approves that change.</p>",
            f'<p id="why-{ident}"><strong>Why this tier.</strong> {cell(question["tierReason"])}</p>']
    sides: dict = {}
    about, full, why = explained(question["detail"], [o["key"] for o in question["options"]], sides)
    if about:
        out.append(f'<div id="about-{ident}"><p><strong>What this is about</strong></p>'
                   + "".join(f"<p>{cell(plain(line))}</p>" for line in about) + "</div>")
    out.extend(choices_html(question, terms, used, plain, full, why, sides))
    out.extend(think_html({"answers": [], "tally": {}, **question}))
    out.append("</section>")
    return "\n".join(out)


def contracts_html(contracts: list[dict]) -> list[str]:
    if not contracts:
        return []
    lines = [f"## Contracts waiting for approval · {len(contracts)}", "", f"<p>{cell(CONTRACTS_NOTE)}</p>",
             '<ol id="decide-contracts">']
    for contract in contracts:
        link = f'<a href="{REPO_URL}/blob/main/{contract["path"]}">{cell(contract["id"])}</a>' if contract["path"] \
            else cell(contract["id"])
        tier = cell(priority.LABELS[contract["tier"]])
        lines.append(f'<li id="contract-{contract["id"]}">{link} · <strong>{tier}</strong>'
                     f' · {cell(contract["title"])}. {cell(contract["tierReason"])}</li>')
    return lines + ["</ol>", ""]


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
              f'<p id="decide-count">{plural(data["open"], "question is", "questions are")} open. {answered}'
              + (" " + plural(len(data.get("pending") or []), "more is", "more are")
                 + " worded in a proposed change Chad has not approved yet. They can be answered too."
                 if data.get("pending") else "") + "</p>"]
    # "Only the questions nobody has answered" cannot be offered when that is not known.
    # Where the page's script puts "Jump to a question": type a code such as Today-Q4 and go to its card.
    lines += ['<div id="decide-jump"></div>']
    lines += ([] if data.get("unread") else ['<div id="decide-filter"></div>']) + [""]
    lines += contracts_html(data.get("contracts") or [])
    start = data.get("start") or []
    if start:
        lines += ["## Start here", "",
                  "<p>At most ten questions to answer first: Needed now, then Next, and within those the ones whose "
                  "answer alone frees something in the Atlas.</p>", '<ol id="decide-start">']
        for card in start:
            alone = (f" Its answer alone frees {plural(card['unblocksAlone'], 'item')}." if card.get("unblocksAlone") else "")
            name = f' · <em>{cell(short_name(card))}</em>' if short_name(card) else ""
            lines.append(f'<li><a href="#{card["id"]}">{cell(shown_code(card) or card["title"])}</a>{name} · '
                         f'{badge({**card, "code": "", "id": ""})} · {cell(card["title"].rstrip())}'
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
        pending = [q for q in data.get("pending") or [] if q["tier"] == tier]
        if pending:
            lines += [f"### Wording not approved yet · {len(pending)}", "", f"<p>{cell(PENDING_NOTE)}</p>", ""]
            lines += [part for question in pending for part in (pending_html(question, data.get("terms")), "")]
        if not group and not pending:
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
