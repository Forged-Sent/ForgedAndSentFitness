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

Python 3.11+ standard library only.
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import recipes as recipe_file  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
MOCK = "dev/mock-claude.js"
DRIVER = "tooling/prototype/driver.js"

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
            raise ValueError(f"Prototype commit {commit} is not in this clone. Run: git fetch origin {commit}") from None
        # A full commit id and nothing else: no branch, no tag, no pull request head.
        git(root, "fetch", "--no-tags", "--depth", "1", "origin", commit)
    blob = git(root, "rev-parse", f"{commit}:{path}").decode().strip()
    if blob != source["blob"]:
        raise ValueError(f"{path} at {commit} is blob {blob}, and the recipe file pins {source['blob']}")
    return git(root, "cat-file", "blob", blob).decode("utf-8")


def read_revision(root: Path, revision: str) -> str:
    """Another prototype file, named as git names it (for example origin/main:index.html)."""
    return git(root, "show", revision).decode("utf-8")


def page(html: str) -> str:
    return HEAD + html + TAIL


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


def write_capture_frame(folder: Path, size: dict) -> Path:
    frame = folder / "frame.html"
    frame.write_text(CAPTURE_FRAME.format(**size), encoding="utf-8", newline="")
    return frame


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, required=True, help="folder to write the preview into")
    args = parser.parse_args()
    try:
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
