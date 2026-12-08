#!/usr/bin/env python3
"""Build a preview of the HTML prototype that can be opened at one screen.

The preview is the prototype file exactly as it is in git, with three things
added around it and nothing changed inside it:

1. the recipe list (recipes.js), copied from the one recipe file;
2. the stand-in for the claude.ai runtime (dev/mock-claude.js);
3. the driver (driver.js), which presses, types and scrolls as a recipe says.

The prototype file is read from the commit pinned in the recipe file, never
from a branch name and never from the working tree.

    python3 tooling/prototype/preview.py --out build/prototype-preview

That is the preview the pictures are taken from. The docs site publishes a
second form of it under /prototype/ (`--published`, or build_published()):
the same prototype file, with what is listed at PUBLISHED_HEAD added in
front, inside a page that carries a strip saying what it is.

Python 3.11+ standard library only.
"""
from __future__ import annotations

import argparse
import html as html_text
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import recipes as recipe_file  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
MOCK = "dev/mock-claude.js"
DRIVER = "tooling/prototype/driver.js"
STORAGE = "tooling/prototype/memory-storage.js"
FRAME_SCRIPT = "tooling/prototype/frame.js"
FRAME_STYLE = "tooling/prototype/frame.css"
# Every file of the published preview. The site build publishes these names and no others.
PUBLISHED_FILES = ("index.html", "app.html", "recipes.js", "mock-claude.js", "driver.js",
                   "memory-storage.js", "frame.js", "frame.css")

# What is put in front of the prototype file, and what is put behind it. The
# prototype file has no <head> of its own: it is the body of a claude.ai
# artifact. The tags below are the whole difference between the two.
HEAD = """<head>
<meta charset="utf-8">
<script src="recipes.js"></script>
<script src="mock-claude.js"></script>
<script src="driver.js"></script>
<script>window.FS_PROTOTYPE_DRIVER.before();</script>
</head>
"""
TAIL = """
<script>window.FS_PROTOTYPE_DRIVER.after();</script>
"""

# ---- the published form ---------------------------------------------------
# What the browser is told the prototype's page may load and where it may
# send. The prototype needs its own inline script and styles, Google Fonts,
# and pictures and clips it makes itself (data: and blob:) or asks this site
# for (/_blob/..., which is not there). Nothing else is allowed: no request to
# any other site, no form sent anywhere, no frame, no plugin.
APP_POLICY = ("default-src 'none'; script-src 'self' 'unsafe-inline'; "
              "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; "
              "font-src https://fonts.gstatic.com data:; img-src 'self' data: blob:; "
              "media-src 'self' data: blob:; connect-src 'self'; form-action 'none'; base-uri 'none'")
# The page around it loads its own two files and the frame.
FRAME_POLICY = ("default-src 'none'; script-src 'self'; style-src 'self'; frame-src 'self'; "
                "img-src data:; form-action 'none'; base-uri 'none'")

# Everything the published page has that the prototype file does not, in
# order. Each line is one injection:
#   1. the character set, as in the capture preview;
#   2. the content policy above;
#   3. a line that sends a reader who opened app.html by itself to the page
#      with the strip, so the prototype is never shown without it;
#   4. memory-storage.js: nothing is written to the browser's storage;
#   5. recipes.js, 6. mock-claude.js, 7. driver.js, 8. the driver's first call;
# and, behind the prototype file, TAIL: the driver's second call.
PUBLISHED_HEAD = """<head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="{policy}">
<script>if (window.top === window) location.replace("./" + location.hash);</script>
<script src="memory-storage.js"></script>
<script src="recipes.js"></script>
<script src="mock-claude.js"></script>
<script src="driver.js"></script>
<script>window.FS_PROTOTYPE_DRIVER.before();</script>
</head>
""".format(policy=APP_POLICY)

# The page a reader opens. The strip is fixed above the prototype and is not
# part of it. Its last sentence is filled in by frame.js once the prototype's
# page has reported that the browser's storage is out of its reach.
INDEX = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="{policy}">
{marker}
<title>Prototype {version} · Forged &amp; Sent</title>
<link rel="icon" href="data:,">
<link rel="stylesheet" href="frame.css">
</head>
<body>
<header class="strip" role="note" aria-label="About this page">
<strong>Prototype {version}.</strong>
This is the prototype, with made-up data. It is not the app.
<span id="strip-saved" aria-live="polite"></span>
<span id="strip-where" aria-live="polite"></span>
</header>
<main id="prototype" data-title="Forged &amp; Sent prototype {version}">
<noscript><p>The prototype needs JavaScript.</p></noscript>
</main>
<script src="frame.js"></script>
</body>
</html>
"""


# How this tool knows a folder as a preview it wrote, before it removes one.
MARKER = '<meta name="generator" content="Forged &amp; Sent prototype preview: tooling/prototype/preview.py">'


class Unavailable(ValueError):
    """The pinned commit could not be fetched. Nothing is wrong with what is pinned."""


# A desktop browser will not make a window as narrow as a phone, so a capture
# shows the prototype in a phone-sized frame at the top left of the window and
# the screenshot, which is cut to that size, shows exactly that frame. The
# frame also repeats what the driver reported, where a DOM dump can read it.
CAPTURE_FRAME = """<!doctype html><meta charset="utf-8"><body style="margin:0;background:#000">
<iframe id="phone" style="border:0;display:block;width:{width}px;height:{height}px"></iframe>
<script>
window.addEventListener("message", function (event) {{
  var note = event.data && event.data.fsPrototype;
  if (!note) return;
  document.body.setAttribute("data-fs-recipe", note.status);
  document.body.setAttribute("data-fs-message", note.message || "");
}});
document.getElementById("phone").src = "app.html" + location.hash;
</script>
"""


def git(root: Path, *args: str) -> bytes:
    done = subprocess.run(["git", *args], cwd=root, capture_output=True)
    if done.returncode:
        raise ValueError(f"git {' '.join(args)}: {done.stderr.decode(errors='replace').strip()}")
    return done.stdout


def read_source(root: Path, source: dict, fetch: bool = True) -> str:
    """The prototype file at the pinned commit. Fetches that one commit, read-only, if it is not here yet."""
    commit, path = source["commit"], source["path"]
    try:
        git(root, "cat-file", "-e", commit + "^{commit}")
    except ValueError:
        if not fetch:
            raise Unavailable(f"Prototype commit {commit} is not in this clone. Run: git fetch origin {commit}") from None
        # A full commit id and nothing else: no branch, no tag, no pull request head.
        # One commit deep where the clone is already shallow (a workflow's checkout).
        # A full clone stays a full clone: a depth there would mark it shallow.
        shallow = git(root, "rev-parse", "--is-shallow-repository").decode().strip() == "true"
        try:
            git(root, "fetch", "--no-tags", *(("--depth", "1") if shallow else ()), "origin", commit)
        except ValueError as exc:
            raise Unavailable(f"Prototype commit {commit} could not be fetched: {exc}") from None
    blob = git(root, "rev-parse", f"{commit}:{path}").decode().strip()
    if blob != source["blob"]:
        raise ValueError(f"{path} at {commit} is blob {blob}, and the recipe file pins {source['blob']}")
    return git(root, "cat-file", "blob", blob).decode("utf-8")


def read_revision(root: Path, revision: str) -> str:
    """Another prototype file, named as git names it (for example origin/main:index.html)."""
    return git(root, "show", revision).decode("utf-8")


def page(html: str, published: bool = False) -> str:
    """The prototype file with a head in front of it and one line behind it. Nothing inside it changes."""
    return (PUBLISHED_HEAD if published else HEAD) + html + TAIL


def write_preview(folder: Path, html: str, driver_data: dict, root: Path = ROOT) -> Path:
    """Write app.html and the three files it loads. Returns the path of app.html."""
    folder.mkdir(parents=True, exist_ok=True)
    data = json.dumps(driver_data, ensure_ascii=False, separators=(",", ":"), sort_keys=True)
    # The list is data inside a script: keep a recipe from ending the script early.
    data = data.replace("<", "\\u003c").replace(">", "\\u003e").replace("&", "\\u0026")
    (folder / "recipes.js").write_text(
        "/* Generated from docs/architecture/explorer/prototype-recipes.json. Do not edit. */\n"
        "window.FS_PROTOTYPE = " + data + ";\n", encoding="utf-8")
    shutil.copyfile(root / MOCK, folder / "mock-claude.js")
    shutil.copyfile(root / DRIVER, folder / "driver.js")
    app = folder / "app.html"
    app.write_text(page(html), encoding="utf-8", newline="")
    return app


def write_published(folder: Path, html: str, driver_data: dict, root: Path = ROOT) -> list[str]:
    """Write the published preview: the page with the strip, and the prototype's page for its frame."""
    # The page with the marker is written first: a run that is killed half way
    # leaves a folder this tool can still tell is its own.
    folder.mkdir(parents=True, exist_ok=True)
    version = html_text.escape(driver_data["source"]["version"], quote=True)
    (folder / "index.html").write_text(INDEX.format(policy=FRAME_POLICY, version=version, marker=MARKER),
                                       encoding="utf-8", newline="")
    write_preview(folder, html, driver_data, root)
    (folder / "app.html").write_text(page(html, published=True), encoding="utf-8", newline="")
    for source in (STORAGE, FRAME_SCRIPT, FRAME_STYLE):
        shutil.copyfile(root / source, folder / Path(source).name)
    written = sorted(p.name for p in folder.iterdir())
    if written != sorted(PUBLISHED_FILES):
        raise ValueError(f"Prototype preview: unexpected files in {folder}: {written}")
    return written


def is_link(path: Path) -> bool:
    """A symbolic link, or on Windows a junction: a name for a folder that is somewhere else."""
    return path.is_symlink() or getattr(path, "is_junction", lambda: False)()


def replaceable(folder: Path) -> None:
    """Raise unless `folder` may be removed: it is not there, is empty, or is a preview this tool wrote.

    `--out` is whatever path was typed, so this looks before anything is
    deleted. A link is never followed: what it points at is somebody's folder.
    A folder is this tool's own only when its index.html carries the marker
    this tool writes and everything in it is one of the preview's files, by
    name, as a plain file. A folder that merely has an index.html in it is not.
    """
    if is_link(folder):
        raise ValueError(f"{folder} is a link to another folder. It is not replaced. Name the folder itself.")
    if not folder.exists():
        return
    entries = list(folder.iterdir()) if folder.is_dir() else None
    if entries == []:
        return
    index = folder / "index.html"
    ours = (entries is not None
            and all(p.name in PUBLISHED_FILES and p.is_file() and not is_link(p) for p in entries)
            and index.is_file() and MARKER in index.read_text(encoding="utf-8", errors="replace"))
    if not ours:
        raise ValueError(f"{folder} holds something that is not a prototype preview this tool wrote. "
                         "It is not replaced. Name another folder, or empty this one yourself.")


def remove_preview(folder: Path) -> None:
    """Remove a published preview this tool wrote, and nothing else (see replaceable)."""
    replaceable(folder)
    if folder.exists():
        shutil.rmtree(folder)


def build_published(root: Path, folder: Path, fetch: bool = True) -> dict:
    """Build the published preview into `folder`. Returns what was done, for the site's report.

    Turned off in the recipe file, or the pinned commit cannot be fetched: the
    site is built without it, and the result says why. A prototype file that
    is not the pinned one is a fault, and stops the build.

    An older preview in `folder` is replaced only when the new one is whole:
    it is written beside it first, and the older one is set aside whole
    (`<folder>.old`) until the new one is in its place, and put back if the
    move fails. Where there is to be no preview, the older
    one is removed, so it cannot be published in its place. Neither happens to
    a folder that holds anything else (remove_preview).
    """
    data = recipe_file.load(root)
    recipe_file.check(data)
    source = data["source"]
    result = {"published": False, "version": source["version"], "commit": source["commit"], "path": source["path"]}
    # All three places are looked at before any is touched: the preview, where the new one is
    # written, and where the older one is set aside until the new one is in its place.
    staging = folder.with_name(folder.name + ".new")
    aside = folder.with_name(folder.name + ".old")
    replaceable(folder)
    replaceable(staging)
    replaceable(aside)
    # A run killed after setting the older preview aside, and before the new one was in its place,
    # leaves it there whole: it is the preview until a new one replaces it, so it goes back first.
    if not folder.exists() and aside.is_dir() and any(aside.iterdir()):
        folder.parent.mkdir(parents=True, exist_ok=True)
        os.replace(aside, folder)
    if not data.get("preview", {}).get("publish", False):
        remove_preview(folder)
        return {**result, "reason": f"turned off: preview.publish is not true in {recipe_file.PATH}"}
    try:
        html = read_source(root, source, fetch)
    except Unavailable as exc:
        remove_preview(folder)
        return {**result, "reason": str(exc)}
    remove_preview(staging)
    remove_preview(aside)
    try:
        files = write_published(staging, html, recipe_file.for_driver(data), root)
        folder.parent.mkdir(parents=True, exist_ok=True)
        # The older preview is set aside whole, not deleted, until the new one is in its place.
        if folder.exists():
            os.replace(folder, aside)
        try:
            os.replace(staging, folder)
        except BaseException:
            if aside.exists() and not folder.exists():
                os.replace(aside, folder)
            raise
        remove_preview(aside)
    finally:
        if staging.exists():
            remove_preview(staging)
    return {**result, "published": True, "recipes": len(data["recipes"]), "files": files}


def write_capture_frame(folder: Path, size: dict) -> Path:
    frame = folder / "frame.html"
    frame.write_text(CAPTURE_FRAME.format(**size), encoding="utf-8", newline="")
    return frame


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, required=True, help="folder to write the preview into")
    parser.add_argument("--published", action="store_true",
                        help="write the form the docs site publishes: index.html with the strip, around app.html. "
                             "Serve the folder over http to look at it; it is not made to be opened as a file")
    args = parser.parse_args()
    try:
        if args.published:
            # The path as typed, made absolute. It is not resolved: a link must still be seen to be a link.
            result = build_published(ROOT, Path(os.path.abspath(args.out)))
            if not result["published"]:
                print(f"Prototype preview not written: {result['reason']}")
                return 1
            print(f"wrote {len(result['files'])} files to {args.out} from {result['path']} at {result['commit']}")
            return 0
        data = recipe_file.load(ROOT)
        recipe_file.check(data)
        html = read_source(ROOT, data["source"])
        app = write_preview(args.out.resolve(), html, recipe_file.for_driver(data))
    except (OSError, ValueError) as exc:
        print(f"Prototype preview ERROR: {exc}")
        return 1
    print(f"wrote {app} from {data['source']['path']} at {data['source']['commit']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
