"""Project same-repository PR documents into isolated read-only namespaces."""
from __future__ import annotations

import json
from pathlib import Path, PurePosixPath
import posixpath
import re
from urllib.parse import quote, unquote, urlsplit

from collect import doc_path, same_repository
from content import ASSETS, REPO_URL, cell, plugin_views
from decisions import load_records
from link_rewrite import repository_path, rewrite_links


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

    def destination(raw: str, image: bool = False) -> str:
        if not raw or raw.startswith(("#", "https:", "http:", "mailto:", "//")):
            return raw
        parsed = urlsplit(raw)
        if parsed.scheme:
            return raw  # the HTML sanitizer removes dangerous protocols
        target = repository_path(source, parsed.path)
        anchor = quote(unquote(parsed.fragment), safe="/-._~")
        suffix = ("?" + parsed.query if parsed.query else "") + ("#" + anchor if anchor else "")
        if image:
            return f"{REPO_URL.replace('github.com', 'raw.githubusercontent.com')}/{sha}/{quote(target, safe='/')}" + suffix
        if target in changed:
            # The sanitizer prefixes heading IDs on the target proposed page.
            fragment = "#user-content-" + anchor if anchor else ""
            return quote(posixpath.relpath(f"proposed/pr-{number}/" + target[5:], folder), safe="/.-") + fragment
        canonical = target[5:] if target.startswith("docs/") else ""
        if canonical == "HOME.md":
            canonical = "index.md"
        if canonical in main:
            return quote(posixpath.relpath(canonical, folder), safe="/.-") + suffix
        return f"{REPO_URL}/blob/{sha}/{quote(target, safe='/')}" + suffix

    def wiki(match: re.Match) -> str:
        embed, name, anchor, label = match.groups()
        suffix = "" if PurePosixPath(name).suffix.lower() in ASSETS | {".md"} else ".md"
        target = repository_path(source, name + suffix)
        candidates = sorted(p for p in changed | {"docs/" + p for p in main}
                            if p == target or p.endswith("/" + name + suffix))
        if target not in candidates and len(candidates) == 1:
            target = candidates[0]
        # Expand to an ordinary Markdown link, avoiding cross-PR transclusions.
        fragment = "#" + quote(unquote(anchor[1:]), safe="/-._~") if anchor else ""
        link = destination(quote(posixpath.relpath(target, posixpath.dirname(source)), safe="/.-") + fragment)
        label = label.lstrip("\\|") if label else name
        return f"[{cell(label)}]({link})"

    return rewrite_links(text, destination, wiki)


def prepare_proposals(destination: Path, snapshot: dict, main_docs: Path | None = None) -> list[dict]:
    main = {p.relative_to(destination).as_posix() for p in destination.rglob("*") if p.is_file()}
    main_pages = {p: (destination / p).read_text(encoding="utf-8") for p in main if p.endswith(".md")}
    # Main errors still stop publication. Validate each PR separately below.
    main_docs = main_docs or destination
    load_records(main_docs, [])
    entries = []
    index = ["# Proposed", "", "Open pull requests from this repository, newest first. These pages are not on main and are not approved.", ""]
    for pr in sorted(snapshot["pull_requests"], key=lambda p: (p.get("createdAt", ""), p["number"]), reverse=True):
        if not same_repository(pr) or not (pr.get("changed_docs") or pr.get("proposal_error")):
            continue
        number = int(pr["number"])
        documents = {p: b for p, b in pr.get("documents", {}).items() if doc_path(p) and p.endswith(".md")}
        index += [f"## [#{number}: {cell(pr['title'])}]({REPO_URL}/pull/{number})", "",
                  f"By {cell(pr['author']['login'])} · opened {cell(pr.get('createdAt', ''))} · source `{pr['headRefOid']}`", ""]
        staged = {}
        pending = []
        try:
            if pr.get("proposal_error"):
                raise ValueError(pr["proposal_error"])
            if number <= 0 or not re.fullmatch(r"[0-9a-f]{40}", pr["headRefOid"]):
                raise ValueError("Invalid proposal number or headRefOid")
            removed = [change["path"][5:] for change in pr["changed_docs"] if change["status"] == "removed"]
            removed += [change["previous_filename"][5:] for change in pr["changed_docs"]
                        if change["status"] == "renamed" and change.get("previous_filename", "").startswith("docs/")]
            effective = {p: b for p, b in main_pages.items() if p not in removed}
            effective.update({p[5:]: b for p, b in documents.items()})
            portable_paths = {}
            for name, original in sorted(documents.items()):
                # Reserve every component, so case-only names and file/folder
                # collisions fail before any pages from this PR are written.
                parts = PurePosixPath(name).parts
                for length in range(1, len(parts) + 1):
                    prefix = "/".join(parts[:length])
                    identity = (prefix, length == len(parts))
                    previous = portable_paths.setdefault(prefix.casefold(), identity)
                    if previous != identity:
                        raise ValueError(f"{name}: filename is not portable: collides with {previous[0]}")
                control = re.search(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f-\x9f]", name + original)
                if control:
                    raise ValueError(f"{ascii(name)}: unsupported control character U+{ord(control[0]):04X}")
                # Reject filenames that cannot be staged on every runner OS.
                # Other Quartz slug/link mismatches are isolated after render.
                if re.search(r'[<>:"|?*]', name) or any(
                        part.endswith((".", " ")) or re.fullmatch(r"(?i)(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\..*)?", part)
                        for part in PurePosixPath(name).parts):
                    raise ValueError(f"{name}: filename is not portable across site runners")
                try:
                    header, body = strip_metadata(original)
                except ValueError as error:
                    raise ValueError(f"{name}: {error}") from error
                slug = f"proposed/pr-{number}/" + name[5:]
                title = next((line[2:].strip() for line in body.splitlines() if line.startswith("# ")), PurePosixPath(name).stem)
                # PR-controlled frontmatter is displayed as code, never config.
                metadata = ""
                if header:
                    metadata = "\n## Source metadata\n\n" + "\n".join("    " + line for line in header.splitlines()) + "\n"
                body = plugin_views(body, name[5:], effective, kanban="kanban-plugin: board" in header)
                body = proposal_links(body, name, number, set(documents), main, pr["headRefOid"])
                staged[slug] = "---\ntitle: " + json.dumps(title, ensure_ascii=True) + "\n---\n\n" + body + metadata
                pending.append({"path": name, "text": original, "number": number, "slug": slug,
                                "title": title, "removed_paths": removed})
            load_records(main_docs, pending)
        except ValueError as error:
            pr["proposal_error"] = str(error)
            index += [f"**Preview unavailable:** {cell(error)}. All pages from this PR are omitted; review the source on GitHub.", ""]
            continue
        # Do not leave partial pages behind if any document failed validation.
        for slug, text in staged.items():
            output = destination / slug
            output.parent.mkdir(parents=True, exist_ok=True)
            output.write_text(text, encoding="utf-8")
        for item in pending:
            index.append(f"- [{cell(item['title'])}]({quote(item['slug'].removeprefix('proposed/'), safe='/')})")
        entries.extend(pending)
        if not documents:
            index.append("No added or changed Markdown pages; this PR changes only assets or removes documents.")
        index.append("")
    if len(index) == 4:
        index += ["No open same-repository documentation pull requests.", ""]
    (destination / "proposed").mkdir(exist_ok=True)
    (destination / "proposed/index.md").write_text("\n".join(index), encoding="utf-8")
    return entries
