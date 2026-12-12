#!/usr/bin/env python3
"""Questions written into a contract or a prompt without an open decision record beside them.

The maintainer's decision D1 of 2026-12-05: a question only he can answer is an open
decision record, in the pull request that finds it. A line a pull request adds to a contract
or a task prompt that says ``BLOCKED`` or ``Your call`` must name an open record in the same
paragraph, list item or table row: its id (``2026-12-05-some-question``), or a link to its file.

This is a report, as the Atlas's drift is: it never fails a check. The site lists what it
finds for each open pull request under "Needs your attention"; run here, it compares this
checkout with a base and prints what it finds.

Python 3.11+, stdlib only. Nothing here writes a file.
"""
from __future__ import annotations

import argparse
from collections import Counter
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import records  # noqa: E402

MARKER = re.compile(r"\bBLOCKED\b|\b[Yy]our call\b")
RECORD_ID = re.compile(r"(?<![0-9A-Za-z-])(\d{4}-\d{2}-\d{2}-[a-z0-9]+(?:-[a-z0-9]+)*)(?![a-z0-9-])")
PROMPTS = "docs/reviews/2026-11-10-prototype-to-flutter/prompts/"
DECISIONS = re.compile(r"docs/decisions/\d{4}-\d{2}-\d{2}-[^/]+\.md\Z")


def watched(path: str) -> bool:
    """A contract under docs/features/<area>/ or a task prompt. Templates and READMEs are not."""
    parts = PurePosixPath(path).parts
    name = parts[-1] if parts else ""
    if not name.endswith(".md") or name.startswith("TEMPLATE") or name == "README.md":
        return False
    return (len(parts) == 4 and parts[:2] == ("docs", "features")) or (path.startswith(PROMPTS) and len(parts) == 5)


def starts_block(line: str) -> bool:
    text = line.lstrip()
    return text.startswith(("- ", "* ", "+ ", "#", "|")) or bool(re.match(r"\d+[.)] ", text))


def block_of(lines: list[str], index: int, hidden: list[bool] | None = None) -> str:
    """The paragraph, list item, heading or table row that holds a line. A fenced block ends it."""
    hidden = hidden or [False] * len(lines)
    if lines[index].lstrip().startswith("|"):
        return lines[index]
    start = index
    while (start > 0 and not starts_block(lines[start]) and lines[start - 1].strip()
           and not lines[start - 1].lstrip().startswith("|") and not hidden[start - 1]):
        start -= 1
    end = index
    while (end + 1 < len(lines) and lines[end + 1].strip() and not starts_block(lines[end + 1])
           and not hidden[end + 1]):
        end += 1
    return "\n".join(lines[start:end + 1])


def markers(text: str) -> list[tuple[int, str, tuple[str, ...]]]:
    """Each line outside a fence that says BLOCKED or Your call: (index, the line, the record ids beside it)."""
    lines = text.replace("\r\n", "\n").split("\n")
    hidden = records.fenced(lines)
    return [(index, line, tuple(sorted(set(RECORD_ID.findall(block_of(lines, index, hidden))))))
            for index, line in enumerate(lines) if not hidden[index] and MARKER.search(line)]


def added(before: str, after: str, open_ids: set[str]) -> list[dict]:
    """Lines of ``after`` that say BLOCKED or Your call, are not in ``before``, and name no open record."""
    # A line counts as already there only with the same records beside it: both sides leave out
    # fenced examples, and a line moved away from its record is a new line.
    old = Counter((line.strip(), named) for _, line, named in markers(before))
    found = []
    for index, line, named_ids in markers(after):
        if old[(line.strip(), named_ids)] > 0:
            old[(line.strip(), named_ids)] -= 1
            continue
        named = set(named_ids)
        if not named & open_ids:
            found.append({"line": index + 1, "text": " ".join(line.split())[:200],
                          "named": sorted(named)})
    return found


def open_record_ids(texts: dict[str, str]) -> set[str]:
    """The ids of the records that read status: open, from {path: text}."""
    ids = set()
    for path, text in texts.items():
        if DECISIONS.fullmatch(path):
            record = records.read(text, path)
            if record and record["status"] == "open" and record["id"]:
                ids.add(record["id"])
    return ids


def for_pull_request(root: Path, documents: dict[str, str], removed: list[str] = ()) -> list[dict]:
    """For one pull request's changed documents: what it adds without a record, file by file.

    ``documents`` maps a path to the pull request's text of it. The base is this checkout.
    A record the pull request itself adds or reopens counts, as one on the base does.
    """
    base = {str(p.relative_to(root).as_posix()): p.read_text(encoding="utf-8")
            for p in (root / "docs/decisions").glob("*.md")} if (root / "docs/decisions").is_dir() else {}
    for path in removed:
        base.pop(path, None)
    open_ids = open_record_ids({**base, **documents})
    found = []
    for path in sorted(documents):
        if not watched(path):
            continue
        target = root / path
        before = target.read_text(encoding="utf-8") if target.is_file() else ""
        found += [{"path": path, **entry} for entry in added(before, documents[path], open_ids)]
    return found


def git(root: Path, *args: str) -> str:
    return subprocess.run(["git", *args], cwd=root, check=True, capture_output=True, text=True, encoding="utf-8").stdout


def against(root: Path, base: str) -> list[dict]:
    """This checkout's working tree compared with a base commit."""
    names = git(root, "diff", "--name-only", "-z", base, "--", "docs/").split("\0")
    # A new file that is not added yet is part of the working tree too.
    names += git(root, "ls-files", "--others", "--exclude-standard", "-z", "--", "docs/").split("\0")
    open_ids = open_record_ids({p.relative_to(root).as_posix(): p.read_text(encoding="utf-8")
                                for p in (root / "docs/decisions").glob("*.md")})
    found = []
    for path in sorted({n for n in names if n and watched(n)}):
        target = root / path
        if not target.is_file():
            continue
        try:
            before = git(root, "show", f"{base}:{path}")
        except subprocess.CalledProcessError:
            before = ""
        found += [{"path": path, **entry} for entry in added(before, target.read_text(encoding="utf-8"), open_ids)]
    return found


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--base", default="origin/main", help="the commit to compare with (default: origin/main)")
    args = parser.parse_args(argv)
    root = Path(__file__).resolve().parents[2]
    found = against(root, args.base)
    for entry in found:
        print(f"{entry['path']}:{entry['line']}: says BLOCKED or Your call with no open record beside it: {entry['text']}")
    print(f"{len(found)} question{'s' if len(found) != 1 else ''} written without an open record. "
          "This is a report; it fails nothing." if found else "Every BLOCKED or Your call added here names an open record.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
