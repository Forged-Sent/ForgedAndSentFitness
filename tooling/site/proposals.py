"""Project same-repository PR documents into isolated read-only namespaces."""
from __future__ import annotations

import json
from pathlib import Path, PurePosixPath
import posixpath
import re
from urllib.parse import quote, unquote, urlsplit

from collect import doc_path, same_repository
from content import REPO_URL, cell, plugin_views


def strip_metadata(text: str) -> tuple[str, str]:
    text = text.replace("\r\n", "\n").lstrip("\ufeff")
    if text.startswith("---\n"):
        header, sep, body = text[4:].partition("\n---\n")
        if not sep:
            raise ValueError("frontmatter: missing closing delimiter")
        return header, body
    return "", text


def proposal_links(text: str, source: str, number: int, changed: set[str], main: set[str], sha: str) -> str:
    folder = f"proposed/pr-{number}/" + posixpath.dirname(source[5:])

    def destination(raw: str) -> str:
        if raw.startswith(("#", "https:", "http:", "mailto:", "//")):
            return raw
        parsed = urlsplit(raw)
        if parsed.scheme:
            return raw  # the HTML sanitizer removes dangerous protocols
        target = posixpath.normpath(posixpath.join(posixpath.dirname(source), unquote(parsed.path)))
        suffix = "#" + parsed.fragment if parsed.fragment else ""
        if target in changed:
            # The sanitizer prefixes heading IDs on the target proposed page.
            fragment = "#user-content-" + parsed.fragment if parsed.fragment else ""
            return quote(posixpath.relpath(f"proposed/pr-{number}/" + target[5:], folder), safe="/.-") + fragment
        canonical = target[5:] if target.startswith("docs/") else ""
        if canonical == "HOME.md":
            canonical = "index.md"
        if canonical in main:
            return quote(posixpath.relpath(canonical, folder), safe="/.-") + suffix
        return f"{REPO_URL}/blob/{sha}/{quote(target, safe='/')}" + suffix

    def wiki(match: re.Match) -> str:
        embed, name, anchor, label = match.groups()
        suffix = ".md" if not PurePosixPath(name).suffix else ""
        target = posixpath.normpath(posixpath.join(posixpath.dirname(source), name + suffix))
        candidates = sorted(p for p in changed | {"docs/" + p for p in main}
                            if p == target or p.endswith("/" + name + suffix))
        if target not in candidates and len(candidates) == 1:
            target = candidates[0]
        # Expand to an ordinary Markdown link, avoiding cross-PR transclusions.
        link = destination(posixpath.relpath(target, posixpath.dirname(source)) + (anchor or ""))
        return f"[{cell((label or name).lstrip('|'))}]({link})"

    parts = re.split(r"(?m)(^```[^\n]*\n[\s\S]*?^```[^\n]*$)", text)
    return "".join(part if i % 2 else re.sub(r"(!?)\[\[([^#|\]]+)(#[^|\]]*)?(\|[^\]]*)?\]\]", wiki,
        re.sub(r"\]\(([^\s)]+)\)", lambda m: "](" + destination(m[1]) + ")", part))
        for i, part in enumerate(parts))


def prepare_proposals(destination: Path, snapshot: dict) -> list[dict]:
    main = {p.relative_to(destination).as_posix() for p in destination.rglob("*") if p.is_file()}
    entries = []
    index = ["# Proposed", "", "Open pull requests from this repository, newest first. These pages are not on main and are not approved.", ""]
    for pr in sorted(snapshot["pull_requests"], key=lambda p: (p.get("createdAt", ""), p["number"]), reverse=True):
        if not same_repository(pr) or not pr.get("changed_docs"):
            continue
        number = int(pr["number"])
        if number <= 0 or not re.fullmatch(r"[0-9a-f]{40}", pr["headRefOid"]):
            raise ValueError("Invalid proposal number or headRefOid")
        documents = {p: b for p, b in pr.get("documents", {}).items() if doc_path(p) and p.endswith(".md")}
        index += [f"## [#{number}: {cell(pr['title'])}]({REPO_URL}/pull/{number})", "",
                  f"By {cell(pr['author']['login'])} · opened {cell(pr.get('createdAt', ''))} · source `{pr['headRefOid']}`", ""]
        names = set(documents)
        for name, original in sorted(documents.items()):
            try:
                header, body = strip_metadata(original)
            except ValueError as error:
                raise ValueError(f"PR #{number} {name}: {error}") from error
            slug = f"proposed/pr-{number}/" + name[5:]
            title = next((line[2:].strip() for line in body.splitlines() if line.startswith("# ")), PurePosixPath(name).stem)
            # No PR-controlled frontmatter participates in Quartz configuration,
            # aliases, title markup, redirects, CSS classes or resource loading.
            metadata = ""
            if header:
                metadata = "\n## Source metadata\n\n" + "\n".join("    " + line for line in header.splitlines()) + "\n"
            body = plugin_views(body, name[5:], {p[5:]: b for p, b in documents.items()},
                                kanban="kanban-plugin: board" in header)
            body = proposal_links(body, name, number, names, main, pr["headRefOid"])
            output = destination / slug
            output.parent.mkdir(parents=True, exist_ok=True)
            output.write_text("---\ntitle: " + json.dumps(title, ensure_ascii=False) + "\n---\n\n" + body + metadata, encoding="utf-8")
            index.append(f"- [{cell(title)}](pr-{number}/{quote(name[5:], safe='/')})")
            removed = [change["path"][5:] for change in pr["changed_docs"] if change["status"] == "removed"]
            removed += [change["previous_filename"][5:] for change in pr["changed_docs"]
                        if change["status"] == "renamed" and change.get("previous_filename", "").startswith("docs/")]
            entries.append({"path": name, "text": original, "number": number, "slug": slug,
                            "removed_paths": removed})
        if not documents:
            index.append("No added or changed Markdown pages; this PR changes only assets or removes documents.")
        index.append("")
    if len(index) == 4:
        index += ["No open same-repository documentation pull requests.", ""]
    (destination / "proposed").mkdir(exist_ok=True)
    (destination / "proposed/index.md").write_text("\n".join(index), encoding="utf-8")
    return entries
