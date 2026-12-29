"""Prepare disposable Quartz content without changing the Markdown sources."""
from __future__ import annotations

from pathlib import Path, PurePosixPath
import posixpath
import re
import runpy
import shutil
from urllib.parse import quote, unquote, urlsplit

from collect import REPOSITORY
from link_rewrite import repository_path, rewrite_links

REPO_URL = f"https://github.com/{REPOSITORY}"
# The work views are never committed (decision D1 of 2026-12-06); the site makes
# them from WORK.md with the same generator the main checkout uses.
WORK_BOARD = runpy.run_path(str(Path(__file__).resolve().parents[1] / "knowledge" / "work_board.py"))
CODE_MAP = runpy.run_path(str(Path(__file__).resolve().parents[1] / "architecture" / "generate.py"))
GENERATED_VIEWS = ("knowledge/WORK-BOARD-VIEW.md", "knowledge/WORK-FOCUS.md",
                   "architecture/FLUTTER-INVENTORY.md")
EXCLUDED = ("knowledge/archive/", "knowledge/handoffs/TEMPLATE.md")
ASSETS = {".png", ".jpg", ".jpeg", ".gif", ".webp", ".svg", ".pdf", ".base"}
RESUME_QUERIES = {
    "dataview": '''TABLE WITHOUT ID file.link AS "Task note", owner AS "Owner", next_action AS "Next action", updated AS "Updated"
WHERE contains(file.path, "knowledge/handoffs/") AND status = "active" AND file.name != "TEMPLATE"
SORT updated DESC, file.name ASC
LIMIT 10''',
    "tasks": '''not done
path includes knowledge/handoffs/
path does not include TEMPLATE
group by filename
sort by path
limit 15''',
}


def allowed(path: str) -> bool:
    parts = PurePosixPath(path).parts
    return bool(parts) and not any(p.startswith(".") for p in parts) and not any(
        path == p or path.startswith(p) for p in EXCLUDED)


def cell(value: object) -> str:
    # Entities protect Markdown parsing; word joiners also stop OFM's later
    # text-node replacements. In particular, PR titles must not become comments,
    # tags, embeds, highlights or autolinks in the generated attention tables.
    text = str(value).replace("\n", " ").replace("\r", " ")
    punctuation = set('\\`*_{}[]()|!%#=~^$:.<>"\'&@/')
    return "".join(f"&#{ord(c)};" + ("\u2060" if c in "[]!#=~^$.:@/" else "")
                   if c in punctuation else c for c in text)


def frontmatter(text: str) -> dict[str, str]:
    if not text.startswith("---\n"):
        return {}
    header, sep, _ = text[4:].partition("\n---\n")
    if not sep:
        return {}
    return {k.strip(): v.strip().strip('\"\'') for line in header.splitlines()
            if ":" in line for k, v in [line.split(":", 1)]}


def live_page(snapshot: dict, prefix: str = "../") -> str:
    lines = ["# Needs your attention", "",
             f"GitHub snapshot: {cell(snapshot['generated_at'])}. Generated on every site build.", "",
             "Local branches and uncommitted workstation edits are not visible to CI.", "",
             "| Pull request | Author | Checks | Labels | Review |",
             "|---|---|---|---|---|"]
    for pr in snapshot["pull_requests"]:
        checks = []
        for check in pr.get("statusCheckRollup") or []:
            name = check.get("name") or check.get("context") or "Unnamed check"
            state = check.get("conclusion") or check.get("state") or check.get("status") or "unknown"
            checks.append(f"{name}: {state}")
        number = int(pr["number"])
        lines.append(f"| [#{number}: {cell(pr['title'])}]({REPO_URL}/pull/{number})"
                     f"{' (draft)' if pr.get('isDraft') else ''} | {cell(pr['author']['login'])} | "
                     f"{cell('; '.join(checks) or 'No checks reported')} | "
                     f"{cell(', '.join(label['name'] for label in pr.get('labels', [])) or 'None')} | "
                     f"{cell(pr.get('reviewDecision') or 'No review decision')} |")
    if not snapshot["pull_requests"]:
        lines += ["", "No open pull requests."]
    errors = [pr for pr in snapshot["pull_requests"] if pr.get("proposal_error")]
    if errors:
        lines += ["", "## Proposal previews needing attention", ""]
        for pr in errors:
            number = int(pr["number"])
            lines.append(f"- [PR #{number}]({REPO_URL}/pull/{number}): **Preview unavailable.** "
                         f"{cell(pr['proposal_error'])}. Its pages are omitted; main and other valid proposals still publish.")
    lines += decide_attention(snapshot.get("decide"), prefix)
    lines += ["", f"[Decisions we need to make]({prefix}decide/index.md) · "
              f"[Decision register]({prefix}decisions/index.md) · "
              f"[Earlier product decisions]({prefix}reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md)", ""]
    return "\n".join(lines)


def decide_attention(decide: dict | None, prefix: str) -> list[str]:
    """Answers the team has posted, and decided records whose files still say the old thing."""
    if not decide:
        return []
    page = f"{prefix}decide/index.md"
    waiting, needs = decide["waiting"], decide["needs"]
    count = sum(len(entry["answers"]) for entry in waiting)
    lines = ["", f"## Answers waiting for you · {count}", ""]
    if decide.get("unread"):
        lines.append("The answers could not be read when this page was built. None are shown.")
    elif not waiting:
        lines.append(f"No answer is waiting. [{decide['open']} questions are open]({page}).")
    for entry in waiting:
        people = ", ".join(f"[{cell(a['author'])}]({REPO_URL}/issues/{int(a['number'])})" for a in entry["answers"])
        lines.append(f"- [{cell(entry['title'])}]({page}#user-content-{quote(entry['id'], safe='-')}): "
                     f"{len(entry['answers'])} from {people}")
    people = decide.get("unmentioned") or {}
    drift = people.get("drift") or []
    if people.get("error") or drift:
        lines += ["", f"## Names that are not mentioned · {len(drift)}", "",
                  "Who is asked about a question comes from `.github/decision-people.yml` and a record's `ask` field. "
                  "A name below is never mentioned when a question opens: change it in a pull request."]
        if people.get("error"):
            lines.append(f"- The people file could not be read, so nobody is asked: {cell(people['error'])}")
        for entry in drift:
            lines.append(f"- {cell(entry['name'])}: {cell(entry['why'])} ({cell(entry['where'])})")
    if people.get("unchecked") or people.get("uncheckedNames"):
        lines += ["", "## Names GitHub could not be asked about", ""]
        if people.get("unchecked"):
            lines.append("GitHub could not be asked which names are collaborators when this page was built. "
                         "A name it cannot be asked about is not mentioned; this usually passes by the next build.")
        if people.get("uncheckedNames"):
            lines.append("These names could not be checked when this page was built, so they would not be mentioned now: "
                         + ", ".join(cell(name) for name in people["uncheckedNames"]))
    uncoded = decide.get("uncoded") or []
    if uncoded:
        lines += ["", f"## Questions without a stored code · {len(uncoded)}", "",
                  "Each open question is known by a short code that never changes once shown. These records do not "
                  "store theirs yet, so the Decide page shows the code they would be given. "
                  "`python tooling/decide/codes.py --write` stores them, in a small pull request. "
                  "This is a report: it fails nothing."]
        for entry in uncoded:
            code = f"{cell(entry['code'])}: " if entry.get("code") else ""
            lines.append(f"- [{code}{cell(entry['path'])}]({page}#user-content-{quote(entry['id'], safe='-')}): "
                         f"{cell(entry['problem'] or 'it has no code yet')}")
    unglossed = decide.get("unglossed") or []
    if unglossed:
        lines += ["", f"## Plain words not spelled out · {len(unglossed)}", "",
                  "These open records use a term from the [glossary](" + prefix + "knowledge/GLOSSARY.md) in their title "
                  "or choices without spelling it out. The Decide page spells it out on the card; the record could too. "
                  "This is a report: it fails nothing."]
        for entry in unglossed:
            lines.append(f"- {cell(entry['path'])}: {cell(', '.join(entry['terms']))}")
    unrecorded = decide.get("unrecorded") or []
    if unrecorded:
        lines += ["", f"## Questions written without a record · {len(unrecorded)}", "",
                  "A pull request adds BLOCKED or Your call to a contract or a prompt with no open decision record "
                  "beside it. Each question only Chad can answer is an open record, in the same pull request. "
                  "This is a report: it fails nothing."]
        for entry in unrecorded:
            number = int(entry["number"])
            lines.append(f"- [PR #{number}]({REPO_URL}/pull/{number}): {cell(entry['path'])}, line {int(entry['line'])}: "
                         f"{cell(entry['text'])}")
    if needs:
        lines += ["", f"## Decided, still to apply · {len(needs)}", ""]
        for record in needs:
            files = "; ".join(cell(e["label"]) for e in record["needsUpdate"])
            lines.append(f"- [{cell(record['title'])}]({page}#user-content-apply-{quote(record['id'], safe='-')}): "
                         f"Needs update: {files}")
    return lines


def plugin_views(text: str, path: str, pages: dict[str, str], kanban: bool = False) -> str:
    """Render the repository's two known plugin queries; fail on unknown queries."""
    if kanban or "kanban-plugin: board" in text:
        text = re.sub(r"%% kanban:settings[\s\S]*?%%", "", text)
        # Tab-indented Kanban continuations otherwise become code blocks.
        text = re.sub(r"(?m)^\t", "  <br>", text)
    starts = list(re.finditer(r"(?m)^(?:`{3,}|~{3,})[ \t]*(dataviewjs|dataview|tasks)[ \t]*$", text))
    if not starts:
        return text
    query_pattern = r"(?m)^(`{3,}|~{3,})[ \t]*(dataviewjs|dataview|tasks)[ \t]*\n([\s\S]*?)^\1[ \t]*$"
    queries = list(re.finditer(query_pattern, text))
    if len(queries) != len(starts):
        raise ValueError(f"{path}: plugin query: missing closing fence")
    for query in queries:
        language, body = query[2], query[3]
        if (path != "knowledge/RESUME.md" or language not in RESUME_QUERIES
                or body.split() != RESUME_QUERIES[language].split()):
            raise ValueError(f"{path}: unsupported {language} query; add a readable site view")
    notes = [(name, body, frontmatter(body)) for name, body in pages.items()
             if name.startswith("knowledge/handoffs/") and name.endswith(".md")]
    active = sorted((n for n in notes if n[2].get("status") == "active"),
                    key=lambda n: (PurePosixPath(n[0]).stem, n[0]))
    active = sorted(active, key=lambda n: n[2].get("updated", ""), reverse=True)[:10]
    table = ["| Task note | Owner | Next action | Updated |", "|---|---|---|---|"]
    for name, _, meta in active:
        table.append(f"| [{cell(PurePosixPath(name).stem)}]({posixpath.relpath(name, 'knowledge')}) | "
                     f"{cell(meta.get('owner', ''))} | {cell(meta.get('next_action', ''))} | "
                     f"{cell(meta.get('updated', ''))} |")
    if not active:
        table.append("| No active task notes | | | |")
    tasks = []
    for name, body, _ in sorted(notes):
        for task in re.findall(r"(?m)^\s*- \[ \] (.+)$", body):
            tasks.append(f"- [{cell(PurePosixPath(name).stem)}]({posixpath.relpath(name, 'knowledge')}): {cell(task)}")
    return re.sub(query_pattern, lambda match: "\n".join(table) if match[2] == "dataview"
                  else "\n".join(tasks[:15]) or "No open steps in task notes.", text)


def links(text: str, path: str, included: set[str]) -> str:
    """Keep doc-relative links; route omitted/outside-docs references to GitHub."""
    def destination(raw: str, image: bool = False) -> str:
        if not raw or raw.startswith(("#", "http:", "https:", "mailto:", "//")):
            return raw
        parsed = urlsplit(raw)
        if parsed.scheme:
            return raw
        repo_path = repository_path("docs/" + path, parsed.path)
        target = repo_path[5:] if repo_path.startswith("docs/") else "../" + repo_path
        if target == "HOME.md":
            target = "index.md"
        if target in included or any(p.startswith(target.rstrip("/") + "/") for p in included):
            relative = posixpath.relpath(target, posixpath.dirname(path) or ".")
            url = quote(relative, safe="/.-")
        else:
            base = REPO_URL.replace("github.com", "raw.githubusercontent.com") if image else REPO_URL + "/blob"
            url = f"{base}/main/{quote(repo_path, safe='/')}"
        return url + ("?" + parsed.query if parsed.query else "") + ("#" + quote(unquote(parsed.fragment), safe="/-._~") if parsed.fragment else "")
    def wiki(match: re.Match) -> str:
        prefix, name, anchor, label = match.groups()
        target = name.removesuffix(".md") + ".md"
        choices = [p for p in included if p == target or p.endswith("/" + target)]
        if len(choices) == 1:
            name = posixpath.relpath(choices[0], posixpath.dirname(path) or ".").removesuffix(".md")
        return prefix + "[[" + name + (anchor or "") + (label or "") + "]]"
    return rewrite_links(text, destination, wiki)


def work_views(pages: dict[str, str]) -> None:
    """Make the board view and HOME's "Do this next" from the staged WORK.md.

    Neither is committed, so a local copy is never published and the site
    always shows the WORK.md it builds. A WORK.md the generator cannot read, a
    HOME that does not show the focus where it belongs, or a HOME that shows it
    with no WORK.md to make it from, stops main's build, as each fails ci-gate.
    """
    embed = WORK_BOARD["FOCUS_EMBED"]
    work = pages.get("knowledge/WORK.md")
    home = pages.get("index.md")
    if work is None:
        if home is not None and embed in home:
            raise ValueError(f"docs/HOME.md: shows {embed} but docs/knowledge/WORK.md is missing")
        return
    try:
        cards = WORK_BOARD["parse_work"](work)
    except ValueError as error:
        raise ValueError(f"docs/knowledge/WORK.md: {error}") from error
    pages["knowledge/WORK-BOARD-VIEW.md"] = WORK_BOARD["render_board"](cards)
    if home is not None:
        span = WORK_BOARD["focus_embed_span"](home)
        if span is None:
            raise ValueError(f"docs/HOME.md: must show {embed} once, on a line of its own under "
                             f"\"Do this next\"")
        # Only the live embed: a literal copy in an example or a comment stays as written.
        start, end = span
        pages["index.md"] = home[:start] + WORK_BOARD["render_focus"](cards, for_home=True).rstrip("\n") + home[end:]


def prepare(root: Path, destination: Path, snapshot: dict) -> dict:
    docs = root / "docs"
    pages: dict[str, str] = {}
    assets = []
    for file in sorted(docs.rglob("*")):
        path = file.relative_to(docs).as_posix()
        folded = path.casefold()
        if folded.split("/", 1)[0] in {"proposed", "atlas", "prototype", "decide"} or folded in {
                "proposed.md", "atlas.md", "prototype.md", "decide.md", "index.md", "decisions/index.md"}:
            raise ValueError(f"docs/{path}: path: reserved for generated site content")
        if file.is_symlink() or not allowed(path) or not file.is_file():
            continue
        if file.suffix == ".md" and path != "knowledge/LIVE.md" and path not in GENERATED_VIEWS:
            pages[path] = file.read_text(encoding="utf-8")
        elif file.suffix.lower() in ASSETS:
            assets.append((path, file))
    pages["knowledge/LIVE.md"] = live_page(snapshot)
    pages["index.md"] = pages.pop("HOME.md")
    # Quartz full-page transclusion inserts its own H1 in addition to LIVE's H1.
    # Inline this generated view under HOME's existing heading in the staged copy.
    pages["index.md"] = pages["index.md"].replace("![[LIVE]]", live_page(snapshot, "").split("\n", 1)[1].lstrip())
    work_views(pages)
    if "architecture/CODE-MAP.md" in pages:
        pages["architecture/CODE-MAP.md"] = CODE_MAP["inventory"](root)
    decide = snapshot.get("decide")
    if decide:
        # One click from the home page. Only the site has this page, so only the staged copy links it.
        title, newline, rest = pages["index.md"].partition("\n")
        pages["index.md"] = (f"{title}{newline}\n> **[Decisions we need to make](decide/index.md)** · "
                             f"{decide['open']} open · post what you think, Chad decides.\n{rest}")
    included = set(pages) | {name for name, _ in assets} | {"decisions/index.md", "decide/index.md"}
    for name, body in pages.items():
        output = destination / name
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(links(plugin_views(body, name, pages), name, included), encoding="utf-8")
    for name, file in assets:
        output = destination / name
        output.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(file, output)
    return {"source_pages": len(pages), "assets": len(assets)}
