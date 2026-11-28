#!/usr/bin/env python3
"""Build a read-only docs site using a separate, pinned Quartz checkout."""
from __future__ import annotations

import argparse
from html.parser import HTMLParser
import json
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import time
from urllib.parse import unquote, urljoin, urlsplit

from content import allowed, prepare
from proposals import prepare_proposals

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
    for name, parser in pages.items():
        for raw in parser.urls:
            url = urlsplit(urljoin("https://site.invalid" + SITE_PATH + name, raw))
            if url.netloc != "site.invalid":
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


def build(quartz: Path, snapshot: Path) -> dict:
    start = time.monotonic()
    actual = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=quartz, text=True).strip()
    if actual != QUARTZ_SHA:
        raise ValueError(f"Quartz HEAD must be {QUARTZ_SHA}; found {actual}")
    work = ROOT / "build/docs-site"
    content, output = work / "content", work / "public"
    for folder in (content, output):
        if folder.is_symlink() or folder.resolve().parent != work.resolve():
            raise ValueError("Unsafe generated output path")
        if folder.exists():
            shutil.rmtree(folder)
        folder.mkdir(parents=True)
    data = json.loads(snapshot.read_text(encoding="utf-8"))
    summary = prepare(ROOT, content, data)
    proposals = prepare_proposals(content, data)
    summary["proposed_pages"] = len(proposals)
    config = ROOT / "tooling/site"
    for name in ("quartz.config.ts", "quartz.layout.ts"):
        shutil.copyfile(config / name, quartz / name)
    (quartz / "site").mkdir(exist_ok=True)
    for name in ("Navigation.tsx", "Proposed.tsx", "proposed.test.mjs", "package.json", "package-lock.json"):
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
    run(["node", "quartz/bootstrap-cli.mjs", "build", "--directory", content.as_posix(),
         "--output", output.as_posix(), "--concurrency", "1"], quartz)
    run([sys.executable, "tooling/architecture/build_explorer.py", "--write"])
    # The Atlas is the one exception to the docs-only boundary, but excluded
    # archive/template documents must not reappear inside its embedded catalog.
    atlas_tools = runpy.run_path(str(ROOT / "tooling/architecture/build_explorer.py"))
    data_js = (ROOT / "build/architecture-explorer/data.js").read_text(encoding="utf-8")
    catalog = json.loads(data_js.split("window.FS_ATLAS_DATA = ", 1)[1].rstrip(";\n"))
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
    atlas_tools["write"](ROOT, work / "atlas", catalog)
    (output / "atlas").mkdir(exist_ok=True)
    shutil.copyfile(work / "atlas/Architecture-Atlas.html", output / "atlas/index.html")
    for page in output.rglob("*.html"):
        text = page.read_text(encoding="utf-8")
        if "</head>" not in text:
            raise ValueError(f"No head in {page}")
        page.write_text(text.replace("</head>", ROBOTS + "</head>", 1), encoding="utf-8")
    summary.update(audit(output))
    summary.update({"quartz_sha": actual, "build_seconds": round(time.monotonic() - start, 2)})
    (work / "report.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(summary, indent=2))
    return summary


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--quartz", type=Path, required=True)
    parser.add_argument("--snapshot", type=Path, required=True)
    args = parser.parse_args()
    build(args.quartz.resolve(), args.snapshot.resolve())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
