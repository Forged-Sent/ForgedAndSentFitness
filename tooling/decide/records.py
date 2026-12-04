"""Read decision records for the Decide page, the Atlas and the answer scripts.

Python 3.11+, stdlib only. This reader is tolerant on purpose: it never raises
on what a record says. ``tooling/site/decisions.py`` is the validator, and it is
the one that fails a build. Nothing here writes a file.
"""
from __future__ import annotations

import json
import re

SECTIONS = ("Question", "Answer", "Consequences", "Source")
# Optional fields a record may carry. A record without them is valid.
OPTIONAL_FIELDS = ("option", "proposed_by", "answer_number", "updated", "practice", "atlas_item")
# The answers every question takes besides its own lettered options.
NONE, MORE, NOTE = "none", "more", "note"
SPECIAL = {NONE: "None of these", MORE: "I need more information", NOTE: "My answer is in my note"}
UNANSWERED = "Not answered yet."

DECISION_ID = re.compile(r"\d{4}-\d{2}-\d{2}-[a-z0-9]+(?:-[a-z0-9]+)*\Z")
_OPTION = re.compile(r"- \*\*([A-Z])\.\*\*[ \t]+(.*\S)[ \t]*\Z")
_PICK = re.compile(r"[ \t]*(?:Claude's pick|Claude’s pick|Recommended)\.?[ \t]*\Z")
_HEADING = re.compile(r"(?m)^#{1,6}[ \t]+(Question|Answer|Consequences|Source)[ \t]*#*[ \t]*$")


def unquote(value: str) -> str:
    """One-line YAML scalar, as the validator reads it."""
    value = value.strip()
    if value.startswith('"'):
        try:
            parsed = json.loads(value)
        except ValueError:
            return value
        return parsed if isinstance(parsed, str) else value
    if len(value) >= 2 and value.startswith("'") and value.endswith("'"):
        return value[1:-1].replace("''", "'")
    return value


def split(text: str) -> tuple[dict[str, str], str]:
    """Frontmatter fields and the body. No frontmatter gives no fields."""
    text = text.replace("\r\n", "\n").lstrip("﻿")
    if not text.startswith("---\n"):
        return {}, text
    header, separator, body = text[4:].partition("\n---\n")
    if not separator:
        return {}, text
    fields = {}
    for line in header.splitlines():
        match = re.fullmatch(r"([a-z_]+):(?:[ \t]*(.*))", line)
        if match and match[1] not in fields:
            fields[match[1]] = unquote(match[2] or "")
    return fields, body


_FENCE = re.compile(r" {0,3}(`{3,}|~{3,})(.*)\Z")


def fenced(lines: list[str]) -> list[bool]:
    """For each line, whether it is inside a fenced code block or is one of its fences."""
    inside, marker, result = False, "", []
    for line in lines:
        match = _FENCE.match(line)
        if not inside and match and not ("`" in match[2] and match[1][0] == "`"):
            inside, marker = True, match[1]
            result.append(True)
        elif inside:
            result.append(True)
            if match and match[1][0] == marker[0] and len(match[1]) >= len(marker) and not match[2].strip():
                inside = False
        else:
            result.append(False)
    return result


def _outside_fences(text: str) -> str:
    """The text with every fenced line blanked, at the same offsets."""
    lines = text.split("\n")
    return "\n".join(" " * len(line) if hidden else line for line, hidden in zip(lines, fenced(lines)))


def sections(body: str) -> dict[str, str]:
    """The text under each of the four headings, without the heading."""
    found = list(_HEADING.finditer(_outside_fences(body)))
    result = {}
    for index, match in enumerate(found):
        end = found[index + 1].start() if index + 1 < len(found) else len(body)
        result.setdefault(match[1], body[match.end():end].strip("\n"))
    return result


def listed(value: str) -> list[str]:
    return [] if value.strip() in ("", "none") else [part.strip() for part in value.split(",") if part.strip()]


def plain(text: str) -> str:
    """Markdown reduced to the words a reader sees. Links keep their text."""
    text = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", text)
    text = re.sub(r"(\*\*|__|`)", "", text)
    return " ".join(text.split())


def options(question: str) -> list[dict]:
    """Lettered options of a Question section: lines of the form ``- **A.** text``."""
    result, seen = [], set()
    lines = question.split("\n")
    for line, hidden in zip(lines, fenced(lines)):
        match = None if hidden else _OPTION.fullmatch(line.strip())
        if not match or match[1] in seen:
            continue
        seen.add(match[1])
        text = match[2]
        recommended = bool(_PICK.search(text))
        result.append({"key": match[1], "text": plain(_PICK.sub("", text)), "recommended": recommended})
    return result


def context(question: str) -> list[str]:
    """The Question section's prose, one entry per paragraph, without its lettered lines."""
    paragraphs, current = [], []
    lines = question.split("\n") + [""]
    for line, hidden in zip(lines, fenced(lines)):
        if not hidden and _OPTION.fullmatch(line.strip()):
            continue
        if line.strip():
            current.append(line)
        elif current:
            paragraphs.append(plain(" ".join(current)))
            current = []
    return [paragraph for paragraph in paragraphs if paragraph]


def read(text: str, path: str) -> dict | None:
    """One record as plain data, or None when the file is not a decision record."""
    fields, body = split(text)
    if fields.get("kind") != "decision" or "status" not in fields:
        return None
    parts = sections(body)
    question = parts.get("Question", "")
    answer = parts.get("Answer", "").strip()
    return {
        "path": path, "id": fields.get("decision_id", ""), "title": fields.get("title", path),
        "status": fields["status"], "decidedOn": fields.get("decided_on", ""),
        "affects": listed(fields.get("affects", "")), "updated": listed(fields.get("updated", "")),
        "practice": fields.get("practice", "").lower() in ("yes", "true"),
        "option": fields.get("option", ""), "proposedBy": fields.get("proposed_by", ""),
        "answerNumber": fields.get("answer_number", ""), "atlasItem": fields.get("atlas_item", ""),
        "question": question, "options": options(question), "context": context(question),
        "answer": "" if answer == UNANSWERED else answer,
    }
