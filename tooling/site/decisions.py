"""Validate decision records and generate a register. Python 3.11+, stdlib only."""
from __future__ import annotations

from dataclasses import dataclass
from datetime import date
import json
from pathlib import Path
import re
from urllib.parse import quote

from content import cell

FIELDS = ("kind", "decision_id", "title", "status", "decided_on", "decided_by",
          "recorded_from", "affects", "supersedes")
STATUSES = {"open", "decided", "superseded"}
# Guidance pages at the top of docs/decisions/, not records (see its README).
NOT_RECORDS = {"README.md", "TEMPLATE.md"}
_NAME = r"[A-Za-z0-9](?:[A-Za-z0-9]|-(?=[A-Za-z0-9])){0,38}(?:/[A-Za-z0-9][A-Za-z0-9_-]{0,99})?"
# Optional fields. A record without any of them is valid, and so is every record written
# before they existed. Each one that is present must read as below.
OPTIONAL = {
    "option": (r"[A-Z]|note", "one capital letter, or note"),
    "proposed_by": (r"[A-Za-z0-9][A-Za-z0-9-]{0,38}", "a GitHub name"),
    "answer_number": (r"[1-9][0-9]{0,9}", "a whole number"),
    "practice": (r"yes|no", "yes or no"),
    "atlas_item": (r"[a-z0-9]+(?:-[a-z0-9]+)*", "an Atlas item id"),
    # Who is asked about this question, in place of .github/decision-people.yml's routing:
    # GitHub names, a team as organisation/team, separated by commas. Whether each one may be
    # mentioned is asked of GitHub at build time (tooling/decide/people.py), never here.
    "ask": (rf"{_NAME}(?:, ?{_NAME})*", "GitHub names separated by commas, a team as organisation/team"),
    # The short code shown with the question; filled by tooling/decide/codes.py and never changed after.
    "code": (r"[A-Z][A-Za-z0-9]*(?:-[A-Za-z0-9]+)*-[A-Z][0-9]{1,4}", "a short code such as S4a-W2 or Profile-Q1"),
}


@dataclass(frozen=True)
class Decision:
    path: str
    values: dict[str, str]
    proposal: int | None = None


def parse_record(text: str, path: str, proposal: int | None = None) -> Decision:
    """The contract uses one-line YAML scalars, not arbitrary executable YAML."""
    def fail(field: str, message: str):
        raise ValueError(f"{path}: {field}: {message}")

    text = text.replace("\r\n", "\n").lstrip("\ufeff")
    if not text.startswith("---\n"):
        fail("kind", "missing decision frontmatter")
    header, separator, body = text[4:].partition("\n---\n")
    if not separator:
        fail("frontmatter", "missing closing delimiter")
    values = {}
    for line in header.splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        match = re.fullmatch(r"([a-z_]+):(?:[ \t]*(.*))", line)
        if not match:
            fail(line.split(":", 1)[0].strip() or "frontmatter", "expected a one-line scalar")
        key, value = match.groups()
        if key in values:
            fail(key, "duplicate field")
        value = value.strip()
        if value.startswith('"'):
            try:
                value = json.loads(value)
            except ValueError:
                fail(key, "invalid quoted scalar")
            if not isinstance(value, str):
                fail(key, "expected a string")
        elif value.startswith("'"):
            if not value.endswith("'") or len(value) < 2 or "'" in value[1:-1].replace("''", ""):
                fail(key, "invalid quoted scalar")
            value = value[1:-1].replace("''", "'")
        elif value.startswith(("[", "{", "|", ">", "&", "*", "!")):
            fail(key, "use a one-line scalar; affects uses commas")
        elif (value.startswith(("@", "`", "%", "]", "}", ","))
              or re.search(r":(?:\s|$)|(?:^|\s)#|^[?:-](?:\s|$)", value)):
            fail(key, "quote scalars containing YAML punctuation")
        if "\n" in value or "\r" in value:
            fail(key, "expected a one-line scalar")
        values[key] = value
    for key in FIELDS:
        if key not in values:
            fail(key, "required field missing")
        if key != "decided_on" and not values[key]:
            fail(key, "must not be empty")
    if values["kind"] != "decision":
        fail("kind", "must be decision")
    if not re.fullmatch(r"\d{4}-\d{2}-\d{2}-[a-z0-9]+(?:-[a-z0-9]+)*", values["decision_id"]):
        fail("decision_id", "expected YYYY-MM-DD-lowercase-slug")
    try:
        date.fromisoformat(values["decision_id"][:10])
    except ValueError:
        fail("decision_id", "invalid date prefix")
    if values["status"] not in STATUSES:
        fail("status", "must be open, decided or superseded")
    if values["status"] == "open":
        if values["decided_on"]:
            fail("decided_on", "must be empty while open")
    else:
        try:
            if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", values["decided_on"]):
                raise ValueError()
            date.fromisoformat(values["decided_on"])
        except ValueError:
            fail("decided_on", "expected a valid YYYY-MM-DD date")
    if any(not part.strip() for part in values["affects"].split(",")):
        fail("affects", "comma-separated entries must not be empty")
    for key, (pattern, meaning) in OPTIONAL.items():
        if key in values and not re.fullmatch(pattern, values[key]):
            fail(key, f"expected {meaning}")
    # What was updated for a decision: contract ids, prompt ids or paths. Whether each one
    # exists is checked where the Atlas is built, which knows the files (tooling/decide/effects.py).
    if "updated" in values and (not values["updated"] or any(not part.strip() for part in values["updated"].split(","))):
        fail("updated", "comma-separated entries must not be empty")
    headings = set(re.findall(r"(?m)^#{1,6}[ \t]+(Question|Answer|Consequences|Source)[ \t]*#*[ \t]*$", outside_fences(body)))
    for heading in ("Question", "Answer", "Consequences", "Source"):
        if heading not in headings:
            fail(heading, "required body section missing")
    return Decision(path, values, proposal)


def outside_fences(body: str) -> str:
    """The body without what stands inside a fenced block: an example there is not part of the record."""
    kept, fence = [], None
    for line in body.replace("\r\n", "\n").split("\n"):
        mark = re.match(r" {0,3}(`{3,}|~{3,})(.*)\Z", line)
        if fence is None:
            # A line of backticks with another backtick after it opens nothing: Markdown shows it as text.
            if mark and not (mark[1][0] == "`" and "`" in mark[2]):
                fence = mark[1]
            else:
                kept.append(line)
        elif mark and mark[1][0] == fence[0] and len(mark[1]) >= len(fence) and not mark[2].strip():
            fence = None
    return "\n".join(kept)


def load_records(docs: Path, proposals: list[dict]) -> list[Decision]:
    records = []
    for path in sorted((docs / "decisions").rglob("*.md")):
        if path.is_symlink():
            raise ValueError(f"{path}: file: symlinks are not records")
        relative = path.relative_to(docs / "decisions").as_posix()
        if relative in NOT_RECORDS:
            continue
        records.append(parse_record(path.read_text(encoding="utf-8"), "decisions/" + relative))
    for item in proposals:
        if (item["path"].startswith("docs/decisions/")
                and item["path"][len("docs/decisions/"):] not in NOT_RECORDS):
            records.append(parse_record(item["text"], item["slug"], item["number"]))
    seen = set()
    for record in records:
        key = (record.proposal, record.values["decision_id"])
        if key in seen:
            raise ValueError(f"{record.path}: decision_id: duplicate {key[1]} in this source")
        seen.add(key)
    # Validate each PR's effective record set as if its changes were applied to
    # main. A modification or rename is valid; a new file reusing an ID is not.
    main = {r.path: r for r in records if r.proposal is None}
    for number in {r.proposal for r in records if r.proposal is not None}:
        merged = dict(main)
        for item in proposals:
            if item["number"] == number:
                for removed in item.get("removed_paths", []):
                    merged.pop(removed, None)
        for record in records:
            if record.proposal == number:
                merged[record.path.split("/", 2)[2]] = record
        identities = {}
        for record in merged.values():
            identity = record.values["decision_id"]
            if identity in identities:
                raise ValueError(f"{record.path}: decision_id: duplicate {identity} with {identities[identity]} after PR #{number}")
            identities[identity] = record.path
    return records


def render(records: list[Decision], fixtures: bool = False) -> str:
    # A practice record is not a decision: it is validated like any record and listed nowhere.
    records = [r for r in records if r.values.get("practice") != "yes"]
    lines = ["# Decision register", ""]
    if fixtures:
        lines += ["> **TEST FIXTURES — demonstration records, not project decisions.**", ""]
    lines += ["Generated from decision records on main and open same-repository pull requests.", "",
              "Earlier decisions remain on the [product decisions page](../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md) "
              "and in the [architecture records](../architecture/SYSTEM.md). This register does not reinterpret them.", ""]
    if not any(r.proposal is None for r in records):
        lines += ["There are no records yet on main in `docs/decisions/`.", ""]
    sections = [("Needs your answer", "open"), ("Decided", "decided"), ("Superseded", "superseded"),
                ("Proposed, waiting for your merge", None)]
    for title, status in sections:
        selected = [r for r in records if (r.proposal is not None if status is None
                    else r.proposal is None and r.values["status"] == status)]
        selected.sort(key=lambda r: (r.values["decided_on"], r.values["decision_id"], r.proposal or 0), reverse=True)
        lines += [f"## {title}", "", "| Decision | Affects | Recorded status | Decided on | Source |", "|---|---|---|---|---|"]
        for record in selected:
            value = record.values
            source = f"PR #{record.proposal} — not approved" if record.proposal else "main"
            lines.append(f"| [{cell(value['title'])}](../{quote(record.path, safe='/')}) | "
                         f"{cell(value['affects'])} | {cell(value['status'])} | "
                         f"{cell(value['decided_on']) or '—'} | {source} |")
        if not selected:
            lines.append("| None | — | — | — | — |")
        lines.append("")
    return "\n".join(lines)


def write_register(docs: Path, destination: Path, proposals: list[dict], fixture_path: Path | None = None) -> None:
    records = load_records(docs, proposals)
    if fixture_path:
        for fixture in json.loads(fixture_path.read_text(encoding="utf-8")):
            record = parse_record(fixture["text"], fixture["path"], fixture.get("proposal"))
            records.append(record)
            page = destination / record.path
            page.parent.mkdir(parents=True, exist_ok=True)
            page.write_text("> **TEST FIXTURE — not a project decision.**\n\n" + fixture["text"], encoding="utf-8")
    output = destination / "decisions/index.md"
    if output.exists():
        raise ValueError("docs/decisions/index.md: path: reserved for the generated register")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(render(records, fixtures=fixture_path is not None), encoding="utf-8")


def validate_repository(docs: Path) -> None:
    records = load_records(docs, [])
    identities = {r.values["decision_id"]: r for r in records}
    for name, record in identities.items():
        if record.path != f"decisions/{name}.md":
            raise ValueError(f"{record.path}: expected filename {name}.md")
        for target in record.values["supersedes"].split(","):
            target = target.strip()
            if target != "none" and (target not in identities or target == name or
                                     identities[target].values["status"] != "superseded"):
                raise ValueError(f"{record.path}: invalid supersedes target {target}")
    print(f"Validated {len(records)} decision records.")


if __name__ == "__main__":
    validate_repository(Path(__file__).resolve().parents[2] / "docs")
