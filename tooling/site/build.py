#!/usr/bin/env python3
"""Build a read-only docs site using a separate, pinned Quartz checkout."""
from __future__ import annotations

import argparse
import copy
from html.parser import HTMLParser
import json
import os
from pathlib import Path
import posixpath
import re
import runpy
import shutil
import subprocess
import sys
import time
import tempfile
from urllib.parse import unquote, urljoin, urlsplit

from content import allowed, prepare
from proposals import prepare_proposals
from decisions import write_register
import decide
from security import check_canaries, check_output, write_canaries

ROOT = Path(__file__).resolve().parents[2]
QUARTZ_SHA = "4923affa7722dfc751f1074348e6dad214fe0c08"  # v4.5.2
SITE_PATH = "/ForgedAndSentFitness/"
ROBOTS = '<meta name="robots" content="noindex, nofollow">'


def run(args: list[str], cwd: Path = ROOT) -> None:
    print("RUN " + " ".join(args), flush=True)
    subprocess.run(args, cwd=cwd, check=True)


class Links(HTMLParser):
    def __init__(self):
        super().__init__()
        self.urls: list[str] = []
        self.ids: set[str] = set()

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if "id" in attrs:
            self.ids.add(attrs["id"])
        if tag in {"a", "link", "img", "script", "iframe", "source"}:
            url = attrs.get("href") if tag in {"a", "link"} else attrs.get("src")
            if url:
                self.urls.append(url)


def audit(output: Path) -> dict:
    pages = {}
    for file in sorted(output.rglob("*.html")):
        parser = Links()
        parser.feed(file.read_text(encoding="utf-8"))
        pages[file.relative_to(output).as_posix()] = parser
    broken = []
    documents = dict(pages)
    for stylesheet in output.rglob("*.css"):
        parser = Links()
        parser.urls = re.findall(r"url\([\"']?([^\s)\"']+)", stylesheet.read_text(encoding="utf-8"))
        documents[stylesheet.relative_to(output).as_posix()] = parser
    for name, parser in documents.items():
        for raw in parser.urls:
            url = urlsplit(urljoin("https://site.invalid" + SITE_PATH + name, raw))
            if url.netloc not in {"site.invalid", "forged-sent.github.io"} or url.scheme not in {"http", "https"}:
                continue
            if url.path == SITE_PATH.rstrip("/"):
                target = ""
            elif url.path.startswith(SITE_PATH):
                target = unquote(url.path[len(SITE_PATH):])
            else:
                broken.append({"page": name, "link": raw, "reason": "outside base path"})
                continue
            candidates = [target, target + ".html", target.rstrip("/") + "/index.html"] if target else ["index.html"]
            resolved = next((p for p in candidates if (output / p).is_file()), None)
            if resolved is None:
                broken.append({"page": name, "link": raw, "reason": "missing file"})
            elif url.fragment and resolved in pages and unquote(url.fragment) not in pages[resolved].ids:
                broken.append({"page": name, "link": raw, "reason": "missing anchor"})
    return {"html_pages": len(pages), "broken_internal_links": broken}


def portable_fonts(output: Path) -> None:
    """Quartz self-hosts fonts but emits production-absolute CSS URLs."""
    for stylesheet in output.rglob("*.css"):
        prefix = posixpath.relpath(".", stylesheet.relative_to(output).parent.as_posix()) + "/"
        text = stylesheet.read_text(encoding="utf-8")
        stylesheet.write_text(text.replace("https://forged-sent.github.io" + SITE_PATH, prefix), encoding="utf-8")


def reset_generated(folder: Path, work: Path) -> None:
    if folder.is_symlink() or folder.resolve().parent != work.resolve():
        raise ValueError("Unsafe generated output path")
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True)


def answers_shown(view: dict) -> int:
    """Answers to real questions. The practice question is left out of every count, this one too."""
    return sum(len(card["answers"]) for card in view["cards"] if not card["practice"])


def stage_content(root: Path, content: Path, data: dict, fixtures: Path | None = None,
                  answer_fixtures: bool = False) -> dict:
    # Worked out first: the home page and Needs your attention both show its counts.
    data["decide"] = decide.view(root, data)
    summary = prepare(root, content, data)
    proposals = prepare_proposals(content, data, root / "docs")
    # Per-PR validation may have discovered errors. Refresh both LIVE and the
    # dashboard from that result, without touching source files.
    prepare(root, content, data)
    write_register(root / "docs", content, proposals, fixtures)
    decide.write(content, data["decide"], root, answer_fixtures)
    summary.update(proposed_pages=len(proposals), open_questions=data["decide"]["open"],
                   answers_shown=answers_shown(data["decide"]),
                   proposal_errors={str(pr["number"]): pr["proposal_error"] for pr in data["pull_requests"]
                                    if pr.get("proposal_error")})
    return summary


def exclude_proposals(data: dict, broken: list[dict]) -> bool:
    """Attribute rendered validation failures to a PR; main failures stay fatal."""
    errors = {}
    for item in broken:
        match = re.match(r"^proposed/pr-(\d+)(?:/|\.html$)", item["page"])
        if not match and item["page"] in {"proposed/index.html", "decisions/index.html"}:
            # These generated indexes link to PR-controlled filenames. Attribute
            # their broken links by destination, using the audit's URL base.
            url = urlsplit(urljoin("https://site.invalid" + SITE_PATH + item["page"], item["link"]))
            if url.netloc in {"site.invalid", "forged-sent.github.io"} and url.scheme in {"http", "https"}:
                match = re.match(re.escape(SITE_PATH) + r"proposed/pr-(\d+)(?:/|\.html$)", unquote(url.path))
        if match:
            errors.setdefault(int(match[1]), []).append(
                f"{item['page']}: {item['reason']}: {item['link']}")
    excluded = False
    for pr in data["pull_requests"]:
        if pr["number"] in errors and not pr.get("proposal_error"):
            pr["proposal_error"] = "; ".join(errors[pr["number"]])
            excluded = True
    return excluded


def configure_quartz(quartz: Path) -> None:
    config = ROOT / "tooling/site"
    for name in ("quartz.config.ts", "quartz.layout.ts"):
        shutil.copyfile(config / name, quartz / name)
    (quartz / "site").mkdir(exist_ok=True)
    for name in ("Navigation.tsx", "Proposed.tsx", "Titles.ts", "Decide.tsx", "decide.inline.js",
                 "proposed.test.mjs", "package.json", "package-lock.json"):
        shutil.copyfile(config / name, quartz / "site" / name)
    npm = shutil.which("npm.cmd" if sys.platform == "win32" else "npm")
    if not npm:
        raise ValueError("npm is required")
    run([npm, "ci", "--no-audit", "--no-fund", "--ignore-scripts"], quartz / "site")
    # Quartz bundles the configuration with npm imports externalized, so its
    # runner resolves packages from Quartz's node_modules, not site/node_modules.
    # Install one isolated package with its own locked dependency tree; never
    # overwrite Quartz's dependencies (including its older type declarations).
    dependencies = quartz / "site/node_modules"
    runtime = quartz / "node_modules/rehype-sanitize"
    shutil.copytree(dependencies / "rehype-sanitize", runtime, dirs_exist_ok=True)
    for package in dependencies.iterdir():
        if package.is_dir() and package.name != "rehype-sanitize" and not package.name.startswith("."):
            shutil.copytree(package, runtime / "node_modules" / package.name, dirs_exist_ok=True)
    run(["node", "--import", "tsx", "--test", "site/proposed.test.mjs"], quartz)


def quartz_build(quartz: Path, content: Path, output: Path) -> None:
    run(["node", "quartz/bootstrap-cli.mjs", "build", "--directory", content.as_posix(),
         "--output", output.as_posix(), "--concurrency", "1"], quartz)


def verify_quartz(quartz: Path, work: Path) -> None:
    # Exercise the real pinned Quartz pipeline, including raw-HTML parsing and
    # search-index emission. Canary content is isolated and never published.
    with tempfile.TemporaryDirectory(prefix="security-", dir=work) as security_dir:
        security_root = Path(security_dir)
        write_canaries(security_root / "content")
        quartz_build(quartz, security_root / "content", security_root / "public")
        check_canaries(security_root / "public")
    print("PASS: actual Quartz security canaries", flush=True)


def filter_atlas_catalog(source: dict) -> dict:
    catalog = copy.deepcopy(source)
    # The Atlas is the one exception to the docs-only boundary, but excluded
    # archive/template documents must not reappear inside its embedded catalog.
    def visible(path):
        return not path.startswith("docs/") or allowed(path[5:])
    catalog["documents"] = [d for d in catalog["documents"] if visible(d["path"])]
    catalog["files"] = [f for f in catalog["files"] if visible(f["path"])]
    for file in catalog["files"]:
        file["deps"] = [d for d in file["deps"] if visible(d["target"])]
        file["usedBy"] = [p for p in file["usedBy"] if visible(p)]
    catalog["stats"].update(files=len(catalog["files"]), documents=len(catalog["documents"]),
                            symbols=sum(len(f["symbols"]) for f in catalog["files"]),
                            links=sum(len(f["deps"]) for f in catalog["files"]))
    return catalog


def add_robots(page: Path) -> None:
    """Put the robots tag in a page's head, and change nothing else in the file.

    Line endings are read and written as they are. The prototype preview's page
    is the pinned prototype file with a few lines around it, and it stays that
    on every system: a build on Windows must not rewrite its line endings.
    """
    with open(page, encoding="utf-8", newline="") as file:
        text = file.read()
    if "</head>" not in text:
        raise ValueError(f"No head in {page}")
    with open(page, "w", encoding="utf-8", newline="") as file:
        file.write(text.replace("</head>", ROBOTS + "</head>", 1))


def link_prototype(catalog: dict, prototype: dict) -> dict:
    """Tell the Atlas where the live prototype is, only when this build publishes it.

    The Atlas shows its "Open in prototype" buttons when the page flow carries
    this address, and none when it does not. The address is relative, from
    /atlas/ to /prototype/, so it holds on the hosted site and on a local copy.
    """
    if catalog.get("pageFlow") is not None:
        catalog["pageFlow"]["prototypePreview"] = "../prototype/" if prototype.get("published") else None
    return catalog


def build_prototype(work: Path) -> dict:
    """Build the prototype preview into <work>/prototype. Returns what was done, for the report.

    The prototype file comes from the commit pinned in the recipe file of this
    checkout and from nowhere else; the build step and the driver are this
    checkout's own. See tooling/prototype/preview.py.
    """
    tools = runpy.run_path(str(ROOT / "tooling/prototype/preview.py"))
    result = tools["build_published"](ROOT, work / "prototype")
    if not result["published"]:
        # The site is still built. Say so where a person will see it.
        prefix = "::warning title=Prototype preview not published::" if os.environ.get("GITHUB_ACTIONS") else "WARNING: "
        print(f"{prefix}The prototype preview is not in this build: {result['reason']}", flush=True)
    return result


def publish_prototype(preview: Path, published: Path, files: list[str]) -> int:
    """Copy the prototype preview's files, by name, to where the site serves them.

    What is to be copied is checked first. A preview with a file too many, a
    file missing or a link in it stops here, with what was published before
    still as it was.
    """
    found = sorted(p.name for p in preview.iterdir())
    if found != sorted(files) or any((preview / name).is_symlink() or not (preview / name).is_file() for name in found):
        raise ValueError(f"Not the prototype preview's files: {found}")
    if published.exists():
        shutil.rmtree(published)
    published.mkdir(parents=True)
    for name in found:
        shutil.copyfile(preview / name, published / name)
    return len(found)


def build_atlas(work: Path, prototype: dict | None = None) -> None:
    run([sys.executable, "tooling/architecture/build_explorer.py", "--write"])
    atlas_tools = runpy.run_path(str(ROOT / "tooling/architecture/build_explorer.py"))
    data_js = (ROOT / "build/architecture-explorer/data.js").read_text(encoding="utf-8")
    catalog = filter_atlas_catalog(json.loads(data_js.split("window.FS_ATLAS_DATA = ", 1)[1].rstrip(";\n")))
    atlas_tools["write"](ROOT, work / "atlas", link_prototype(catalog, prototype or {}))


def publish_atlas_pictures(atlas: Path, published: Path) -> int:
    """Put the pictures the Atlas shows beside its page, and say how many.

    The Atlas build wrote <atlas>/assets with the files its page flow names and
    nothing else: tracked PNG files from docs/design/reference and from the
    golden-image folders under mobile/test. This copies that folder as it is,
    and refuses anything in it that is not a picture.
    """
    source = atlas / "assets"
    if not source.is_dir():
        return 0
    count = 0
    for file in sorted(source.rglob("*")):
        if file.is_symlink() or (not file.is_dir() and file.suffix != ".png"):
            raise ValueError(f"Not a picture the Atlas may publish: {file.relative_to(source).as_posix()}")
        if file.is_file():
            target = published / "assets" / file.relative_to(source)
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(file, target)
            count += 1
    return count


def use_answer_fixtures(data: dict, fixtures: Path) -> None:
    """Made-up answers for a local look at the page. They replace whatever the snapshot read,
    and with it the mark that says the real answers could not be read."""
    data["answers"] = decide.expand_fixtures(json.loads(fixtures.read_text(encoding="utf-8")), ROOT)
    data.pop("answers_error", None)


def build(quartz: Path, snapshot: Path, decision_fixtures: Path | None = None,
          answer_fixtures: Path | None = None) -> dict:
    start = time.monotonic()
    actual = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=quartz, text=True).strip()
    if actual != QUARTZ_SHA:
        raise ValueError(f"Quartz HEAD must be {QUARTZ_SHA}; found {actual}")
    work = ROOT / "build/docs-site"
    content, output = work / "content", work / "public"
    for folder in (content, output):
        reset_generated(folder, work)
    data = json.loads(snapshot.read_text(encoding="utf-8"))
    if (decision_fixtures or answer_fixtures) and os.environ.get("GITHUB_ACTIONS"):
        raise ValueError("Decision fixtures are local verification only; forbidden in Actions")
    if answer_fixtures:
        use_answer_fixtures(data, answer_fixtures)
    summary = stage_content(ROOT, content, data, decision_fixtures, bool(answer_fixtures))
    configure_quartz(quartz)
    verify_quartz(quartz, work)
    # The preview first: the Atlas links to it only when it is there.
    prototype = build_prototype(work)
    build_atlas(work, prototype)
    while True:
        quartz_build(quartz, content, output)
        (output / "atlas").mkdir(exist_ok=True)
        shutil.copyfile(work / "atlas/Architecture-Atlas.html", output / "atlas/index.html")
        atlas_pictures = publish_atlas_pictures(work / "atlas", output / "atlas")
        if prototype["published"]:
            publish_prototype(work / "prototype", output / "prototype", prototype["files"])
        # After the Atlas and the preview are in: the report is about the tree that is published.
        # (The check reads proposed pages and the search index. It does not read the Atlas or the
        # preview: those are main's own generated files, held to their file lists above.)
        security_errors = check_output(output)
        for page in output.rglob("*.html"):
            add_robots(page)
        portable_fonts(output)
        result = audit(output)
        result["security_errors"] = security_errors
        if exclude_proposals(data, result["broken_internal_links"] + security_errors):
            # Rebuild indexes too, so excluded pages cannot survive in search,
            # folder listings, the register or the downloadable artifact.
            # Each retry excludes at least one new PR: at most N + 1 renders.
            for folder in (content, output):
                reset_generated(folder, work)
            summary = stage_content(ROOT, content, data, decision_fixtures, bool(answer_fixtures))
            continue
        summary.update(result, atlas_pictures=atlas_pictures, prototype=prototype)
        break
    summary.update({"quartz_sha": actual, "build_seconds": round(time.monotonic() - start, 2)})
    (work / "report.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(summary, indent=2))
    if summary["broken_internal_links"] or summary["security_errors"]:
        raise ValueError("Rendered output validation failed; see build/docs-site/report.json")
    return summary


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--quartz", type=Path, required=True)
    parser.add_argument("--snapshot", type=Path, required=True)
    parser.add_argument("--decision-fixtures", type=Path, help="local screenshot fixtures; never used by CI")
    parser.add_argument("--answer-fixtures", type=Path, help="made-up answers for a local look at the Decide page; never used by CI")
    args = parser.parse_args()
    build(args.quartz.resolve(), args.snapshot.resolve(), args.decision_fixtures, args.answer_fixtures)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
