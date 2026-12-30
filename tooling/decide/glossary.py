"""Plain words: spell out each glossary term the first time a Decide card uses it.

The terms are the table in docs/knowledge/GLOSSARY.md. ``expand`` turns the
first use of each term on a card into "personal record (PR)"; ``misses`` lists
the terms an open record's title or choices use without ever spelling them
out, for "Needs your attention". Neither ever fails a build.

Python 3.11+, stdlib only.
"""
from __future__ import annotations

import re
from pathlib import Path

GLOSSARY = "docs/knowledge/GLOSSARY.md"


def load(root: Path) -> list[dict]:
    """The glossary's terms, longest first so "PRs" wins over "PR". Empty without the file."""
    path = root / GLOSSARY
    if not path.is_file():
        return []
    terms = []
    for line in path.read_text(encoding="utf-8").replace("\r\n", "\n").split("\n"):
        cells = [c.strip() for c in line.strip().strip("|").split("|")] if line.startswith("|") else []
        if len(cells) < 2 or not cells[0] or cells[0] == "Term" or set(cells[0]) <= set("-: "):
            continue
        term, spelled = cells[0].strip("`"), cells[1]
        means = cells[2] if len(cells) > 2 else ""
        identifier = re.fullmatch(r"([A-Za-z]+)(-?)(0+)", term)
        if identifier:
            letters, dash, zeros = identifier.groups()
            pattern = rf"\b{re.escape(letters + dash)}\d{{{len(zeros)},}}\b"
            terms.append({"term": term, "spelled": spelled, "means": means, "pattern": re.compile(pattern), "id": True})
        else:
            terms.append({"term": term, "spelled": spelled, "means": means,
                          "pattern": re.compile(rf"(?<![\w-]){re.escape(term)}(?![\w-])"), "id": False})
    return sorted(terms, key=lambda t: -len(t["term"]))


def _lead(entry: dict) -> str | None:
    """For a term spelled out as words that end with the term itself, such as "rule R2", those words."""
    spelled, term = entry["spelled"], entry["term"]
    if entry["id"] or not spelled.endswith(" " + term):
        return None
    return spelled[:-len(term)].strip()


def expand(text: str, terms: list[dict], used: set[str]) -> str:
    """`text` with the first use of each term not yet in `used` spelled out. Adds to `used`.

    A term already spelled out on the card before its first use is left alone.
    """
    for entry in terms:
        key = entry["spelled"].lower()
        if entry["term"] in used:
            continue
        if key in text.lower() and not entry["id"]:
            # Spelled out already, here: nothing to add on this card.
            match = entry["pattern"].search(text)
            if not match or text.lower().find(key) < match.start():
                used.add(entry["term"])
                continue
        match = entry["pattern"].search(text)
        if not match:
            continue
        shown = (f"{entry['spelled']} {match.group(0)}" if entry["id"]
                 else f"{entry['spelled']} ({match.group(0)})")
        before = text[:match.start()]
        if entry["id"] and before.lower().rstrip().endswith(key):
            shown = match.group(0)          # "feature contract FNS-005" is already spelled out
        lead = _lead(entry)
        if lead is not None:
            # A name spelled out as itself with a word before it: "R2" is shown as "rule R2".
            shown = match.group(0) if before.lower().rstrip().endswith(lead.lower()) else entry["spelled"]
        text = before + shown + text[match.end():]
        used.add(entry["term"])
    return text


def unexplained(texts: list[str], terms: list[dict], used: set[str]) -> list[str]:
    """The terms these texts use that the card has not spelled out yet, as "spelled out (term)".

    For a card's choices: their words are what an answer carries and are compared exactly,
    so they are never changed. The card says what the terms mean on a line of its own.
    Adds the terms to `used`.
    """
    text = "\n".join(texts)
    found = []
    for entry in terms:
        if entry["term"] in used:
            continue
        match = entry["pattern"].search(text)
        if not match:
            continue
        used.add(entry["term"])
        if _lead(entry) is not None:
            if entry["spelled"].lower() not in text.lower():
                found.append(entry["spelled"])
            continue
        found.append(f"{entry['spelled']} {match.group(0)}" if entry["id"] else f"{entry['spelled']} ({match.group(0)})")
    return found


def used_in(text: str, terms: list[dict]) -> list[dict]:
    """Each term the text uses, in the order it first appears: {'shown', 'spelled', 'means'}.

    For the "Words on this card" list. A numbered term shows the first number the text uses.
    """
    found = []
    for entry in terms:
        match = entry["pattern"].search(text)
        if match and not any(f["spelled"].casefold() == entry["spelled"].casefold() for _, f in found):
            found.append((match.start(), {"shown": match.group(0), "spelled": entry["spelled"],
                                          "means": entry.get("means", "")}))
    return [entry for _, entry in sorted(found, key=lambda pair: pair[0])]


def misses(title: str, choices: list[str], terms: list[dict]) -> list[str]:
    """The terms a record's title or choices use without ever spelling them out there."""
    text = "\n".join([title, *choices])
    found = []
    for entry in terms:
        match = entry["pattern"].search(text)
        if not match or entry["spelled"].lower() in text.lower():
            continue
        if entry["id"] and text[:match.start()].lower().rstrip().endswith(entry["spelled"].lower()):
            continue
        found.append(entry["term"])
    return found
