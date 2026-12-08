#!/usr/bin/env python3
"""Screenshot the HTML prototype at phone size, as a visual reference.

Used to compare Flutter golden images with the prototype by eye, and to give
every screen in the Architecture Atlas its prototype picture. It reads one
prototype file out of git, adds the local stand-in for the claude.ai runtime
(dev/mock-claude.js) and the driver that presses the buttons
(tooling/prototype/driver.js), then asks a headless Chrome or Edge for a
screenshot.

There are two ways to say what to capture.

Recipes. A recipe says how to reach one Atlas screen, or one state of it: the
tab, then what to press and type, then where to scroll. They are all in
docs/architecture/explorer/prototype-recipes.json, which also pins the
prototype file by commit. Each recipe names its own picture files.

    python3 dev/capture_prototype_reference.py --list
    python3 dev/capture_prototype_reference.py --recipes missing
    python3 dev/capture_prototype_reference.py --recipes fuel,board
    python3 dev/capture_prototype_reference.py --recipes all --out build/prototype-check

The last form takes every picture again into another folder (as
<folder>/<area>/<file>), to check the recipes without touching the pictures
in the repository.

Pages, the older form, for a picture no recipe names:

    python3 dev/capture_prototype_reference.py
    python3 dev/capture_prototype_reference.py --source origin/main:index.html --pages today,fuel
    python3 dev/capture_prototype_reference.py --out docs/design/reference/s1-today \
        --pages "today,today@#tasks,today+devo,today+devo@end"
    python3 dev/capture_prototype_reference.py --out docs/design/reference/s1-today \
        --pages today+devo --date 2026-02-07

A page is a tab's data-page name. Two things may follow it:
- "+devo" opens today's reading from Today's devotional box;
- "@where" scrolls before the picture is taken: "@end" to the bottom, or
  "@" and a CSS selector to bring that element to the top.

--date shows the prototype as it would look on another day, by setting the
prototype's own test date (the "fs-test-date" key its Settings page writes).
The date is then part of each file name. A recipe carries its own date.

Nothing in the repository is changed except the PNG files, and the "shown"
date of a recipe whose picture was taken again. The preview is built in a
temporary folder and deleted afterwards.

What the pictures are and are not:
- They show the prototype as it renders today: the date on Today is the day
  the script ran, or the date given, and the mission line changes daily.
- Fonts come from Google Fonts over the network, as in the prototype. Offline,
  the browser falls back to system fonts and the pictures are not a reference.
- The mock runtime is not a backend. These are pictures of layout and color only.
"""
from __future__ import annotations

import argparse
import contextlib
import datetime
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tooling" / "prototype"))
import preview  # noqa: E402
import recipes as recipe_file  # noqa: E402

DEFAULT_OUT = "docs/design/reference/s0-shell"
BROWSERS = (
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "google-chrome", "chromium", "chromium-browser", "msedge",
)
REPORTED = re.compile(r'data-fs-recipe="([^"]*)"(?: data-fs-message="([^"]*)")?')


def find_browser(explicit: str | None) -> str:
    for candidate in ([explicit] if explicit else []) + list(BROWSERS):
        if candidate and (Path(candidate).is_file() or shutil.which(candidate)):
            return candidate if Path(candidate).is_file() else shutil.which(candidate)
    raise SystemExit("No Chrome or Edge found. Pass --browser with the path to one.")


def parse_view(spec: str) -> tuple[str, str, str, str]:
    """Split "today+devo@end" into page, what to open, where to scroll, and a file-name part."""
    rest, _, where = spec.partition("@")
    page, _, opens = rest.partition("+")
    label = "-".join(part for part in (page, opens, re.sub(r"[^a-z0-9]+", "-", where.lower()).strip("-")) if part)
    return page, opens, where, label


def page_recipe(number: int, view: tuple[str, str, str, str], date: str) -> dict:
    """The older "today+devo@end" form, as a recipe the driver can run."""
    page, opens, where, _ = view
    recipe = {"id": f"page-{number}", "screen": "page", "label": page, "tab": page, "steps": [],
              "scroll": where or "top", "expect": {"see": ".tabbar"}}
    if opens == "devo":
        # The devotional box is the first row of Today's list.
        recipe["steps"].append({"click": "#tasks li.item .hit"})
    elif opens:
        raise SystemExit(f'Only "+devo" can follow a page name, not "+{opens}". Write a recipe for anything else.')
    if date:
        recipe["date"] = date
    return recipe


class Missed(Exception):
    """A recipe did not reach the place it describes."""


def capture(browser: str, frame: Path, recipe_id: str, theme: str, target: Path, profile: Path, size: dict) -> None:
    """Take one picture into the file `target`, which is a scratch file: see `keep`."""
    url = f"{frame.as_uri()}#recipe={recipe_id}&theme={theme}"
    target.parent.mkdir(parents=True, exist_ok=True)
    if target.exists():
        target.unlink()
    command = [
        browser, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--no-first-run",
        "--no-default-browser-check", f"--user-data-dir={profile}",
        f"--window-size={size['width']},{size['height']}", "--force-device-scale-factor=1",
        # The page's own timers (splash, first-run screens) run on this clock.
        "--virtual-time-budget=90000", f"--screenshot={target}", "--dump-dom", url,
    ]
    try:
        done = subprocess.run(command, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=240)
    except subprocess.TimeoutExpired:
        raise SystemExit(f"The browser took more than four minutes on {recipe_id} ({theme}). No picture was changed.")
    if done.returncode or not target.is_file():
        raise SystemExit(f"Browser did not write the picture for {recipe_id} ({theme}): {done.stderr.strip()[-400:]}")
    # The driver says whether it reached the place the recipe describes. A
    # picture of the wrong screen is worse than no picture.
    said = REPORTED.search(done.stdout)
    status, message = (said.group(1), said.group(2) or "") if said else ("silent", "the driver reported nothing")
    if status != "ok":
        target.unlink()
        raise Missed(f"{recipe_id} ({theme}) did not land where it should: {status}: {message}")


def keep(staged: list[tuple[Path, Path]], commit=None) -> None:
    """Put a recipe's finished pictures in their places.

    `commit`, if given, is called when every picture is in place and the old
    ones can still be put back. It records what is said about the pictures
    (the day they show). If it fails, the old pictures are put back, so the
    pictures and what is recorded about them never disagree.

    All of them are copied beside their places first. Then each is swapped
    in. If a swap fails or is interrupted, every picture is put back, so the
    recipe's pictures are all new or all as they were.

    The picture that was there waits as `<name>.old` during the swap. It is
    deleted only when every picture is in place. If it cannot be put back, it
    is left where it is and named, and the next capture of that picture
    refuses to start until someone has dealt with it: it may be the only copy.
    """
    part = lambda target: target.with_name(target.name + ".part")   # noqa: E731
    old = lambda target: target.with_name(target.name + ".old")     # noqa: E731
    places = [os.path.normcase(str(target)) for _, target in staged]
    if len(set(places)) != len(places):
        # Two pictures for one place would share one .part and one .old, and the second would lose the first's backup.
        raise ValueError("The same picture file is named twice in one capture: " + ", ".join(str(t) for _, t in staged))
    waiting = [old(target) for _, target in staged if old(target).exists()]
    if waiting:
        raise SystemExit("An earlier capture could not put these back, and they may be the only copy of the picture. "
                         "Rename each to its picture's name, or delete it, then capture again: "
                         + ", ".join(str(path) for path in waiting))
    had: dict[Path, bool] = {}       # per place, written before it is touched: was a picture there
    whole = False
    try:
        for taken, target in staged:
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(taken, part(target))
        for _, target in staged:
            had[target] = target.exists()
            if had[target]:
                os.replace(target, old(target))
            os.replace(part(target), target)
        if commit:
            commit()
        whole = True
    except BaseException:
        stuck = []
        for target, there in had.items():
            try:
                if old(target).exists():
                    os.replace(old(target), target)
                elif not there and target.exists():
                    target.unlink()      # there was no picture here before
            except OSError:
                stuck.append(old(target))
        if stuck:
            print("Could not put back: " + ", ".join(str(path) for path in stuck)
                  + ". Each is the picture that was there before; it is kept under that name.", file=sys.stderr)
        raise
    finally:
        for _, target in staged:
            part(target).unlink(missing_ok=True)
            if whole:
                old(target).unlink(missing_ok=True)


@contextlib.contextmanager
def only_capture(root: Path = ROOT):
    """One capture at a time in a checkout, from reading the recipe file to its last save.

    Two captures in one checkout would share each picture's .part and .old
    files, and each would save a recipe file it read before the other wrote
    its own: one could lose the other's backup, or its dates. The lock is a
    file in the system's temporary folder named for the checkout, made only if
    it is not there; another checkout has its own. A capture that was killed
    leaves it behind, and the message says to delete it.
    """
    where = os.path.normcase(str(Path(root).resolve()))
    lock = Path(tempfile.gettempdir()) / f"fs-prototype-capture-{hashlib.sha256(where.encode()).hexdigest()[:16]}.lock"
    try:
        handle = os.open(lock, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
    except FileExistsError:
        raise SystemExit(f"Another capture is running in this checkout. Wait for it to finish. If none is running "
                         f"(one was stopped half way), delete {lock} and capture again.") from None
    try:
        os.write(handle, f"process {os.getpid()}, {where}\n".encode("utf-8"))
        os.close(handle)
        yield lock
    finally:
        lock.unlink(missing_ok=True)


def save(path: Path, data: dict) -> None:
    """Write the recipe file whole, or not at all.

    Three tools read this one file. It is written beside itself and moved
    into place, so a write that fails or is interrupted leaves the file that
    was there, still readable.
    """
    part = path.with_name(path.name + ".part")
    try:
        part.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="")
        os.replace(part, path)
    finally:
        part.unlink(missing_ok=True)


def take(jobs: list[tuple[str, str, Path]], shoot, scratch: Path, say=print,
         done=None, clock=None) -> tuple[list[Path], set[str], list[str]]:
    """Run the jobs one recipe at a time. Returns the files written, the recipes taken and the misses.

    `done` is called with a recipe's id as soon as its pictures are in place,
    before the next recipe starts, so what is recorded about a recipe never
    waits on the recipes after it. It is called while the old pictures can
    still be put back: if it fails, they are, and the run stops.

    A recipe's pictures are taken into `scratch` first and put in place
    together, only when every one of them landed. So a miss, a timeout or a
    browser that fails leaves the pictures that were there as they were, and
    a recipe's dark and light pictures never come from two different runs.

    `clock`, if given, says what day it is. It is read before a recipe's
    first picture and again before its pictures are put in place: a recipe
    that shows the day it is taken must not have a picture from each side of
    midnight, so if the day changed, none of its pictures is kept and it is
    reported as missed, to be taken again. `done` is then called with the
    recipe's id and that day.
    """
    written, taken, missed = [], set(), []
    order = list(dict.fromkeys(ident for ident, _, _ in jobs))
    number = 0
    for ident in order:
        staged = []
        day = clock() if clock else ""
        try:
            for _, theme, target in [job for job in jobs if job[0] == ident]:
                number += 1
                shot = scratch / f"{number}.png"
                shoot(ident, theme, shot, number)
                staged.append((shot, target))
            now = clock() if clock else day
            if now != day:
                raise Missed(f"{ident}: the day changed from {day} to {now} while its pictures were taken, "
                             "so none of them is kept. Take it again.")
        except Missed as exc:
            # No picture is kept for a recipe that missed. The rest are still taken.
            missed.append(str(exc))
            say(f"MISSED {exc}")
            continue
        if done:
            finish = (lambda: done(ident, day)) if clock else (lambda: done(ident))
        keep(staged, finish if done else None)
        taken.add(ident)
        for _, target in staged:
            written.append(target)
            say(f"wrote {shown_as(target)}")
    return written, taken, missed


def shown_as(path: Path, root: Path = ROOT) -> str:
    return path.relative_to(root).as_posix() if path.is_relative_to(root) else str(path)


def plan(args: argparse.Namespace, known: dict[str, dict], root: Path = ROOT, notes: list[str] | None = None):
    """What to capture: (recipe id, theme, picture file) for each picture, any page recipes, and --out.

    A recipe with no date of its own shows the day it is captured, and its
    "shown" is one day for all its pictures. So when such a recipe is retaken
    in place, every picture it names is taken, whatever --themes or "missing"
    asked for. `notes` is told when that adds a picture.
    """
    out = None
    if args.out or not args.recipes:
        out = Path(args.out or DEFAULT_OUT)
        out = out.resolve() if out.is_absolute() else (root / out).resolve()

    jobs: list[tuple[str, str, Path]] = []
    extra: list[dict] = []
    if args.recipes:
        if args.recipes == "all":
            chosen = list(known)
        elif args.recipes == "missing":
            chosen = [i for i, r in known.items() if not all((root / p).is_file() for p in r["pictures"].values())]
        else:
            chosen = [i.strip() for i in args.recipes.split(",") if i.strip()]
            unknown = [i for i in chosen if i not in known]
            if unknown:
                raise SystemExit(f"No recipe is called {', '.join(unknown)}. Run with --list.")
            twice = sorted({i for i in chosen if chosen.count(i) > 1})
            if twice:
                raise SystemExit(f"{', '.join(twice)} is named more than once. Name each recipe once.")
        asked = [t.strip() for t in args.themes.split(",")] if args.themes else None
        for ident in chosen:
            pictures = known[ident]["pictures"]
            wanted = [theme for theme, path in pictures.items()
                      if (not asked or theme in asked)
                      # A picture that is there is not taken again by "missing"...
                      and not (args.recipes == "missing" and not out and (root / path).is_file())]
            if wanted and not out and "date" not in known[ident] and len(wanted) < len(pictures):
                # ...unless it shares a day with one that is being taken.
                if notes is not None:
                    notes.append(f"{ident}: also taking {', '.join(t for t in pictures if t not in wanted)}. "
                                 "This recipe shows the day it is captured, so its pictures are taken together.")
                wanted = list(pictures)
            for theme in wanted:
                # Under --out the area folder is kept: two areas may use one file name.
                path = pictures[theme]
                jobs.append((ident, theme, out.joinpath(*Path(path).parts[-2:]) if out else root / path))
        same = lambda path: os.path.normcase(str(path.resolve()))    # noqa: E731
        if out:
            # --out is a scratch folder: its pictures share no day and update no "shown". Aimed at the
            # folder the pictures live in, it would put such pictures over the repository's own.
            own = {same(root / path) for recipe in known.values() for path in recipe["pictures"].values()}
            over = [path for _, _, path in jobs if same(path) in own]
            if over:
                raise SystemExit(f"--out {args.out} would write over the repository's own pictures, {over[0]} for one. "
                                 "--out is for a scratch folder. To take a picture again in place, leave --out off.")
        places = [same(path) for _, _, path in jobs]
        if len(set(places)) != len(places):
            raise SystemExit("Two pictures in this run would be written to the same file: "
                             + ", ".join(sorted({str(path) for _, _, path in jobs if places.count(same(path)) > 1})))
    else:
        # The older form. The file names are the ones the first 28 pictures were given.
        views = [parse_view(p.strip()) for p in (args.pages or "today,walk").split(",") if p.strip()]
        for number, view in enumerate(views):
            extra.append(page_recipe(number, view, args.date))
            for theme in [t.strip() for t in (args.themes or "dark,light").split(",") if t.strip()]:
                label = f"{view[3]}-{args.date}" if args.date else view[3]
                jobs.append((extra[-1]["id"], theme, out / f"{args.prefix}-{label}-{theme}.png"))
    return jobs, extra, out


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--recipes",
                        help='recipes to capture: "all", "missing" (those whose picture file is not there yet), '
                             "or recipe ids separated by commas")
    parser.add_argument("--list", action="store_true", help="list the recipes and their picture files, and stop")
    parser.add_argument("--source",
                        help="for --pages: git revision and path of another prototype file "
                             "(default: the commit pinned in the recipe file)")
    parser.add_argument("--pages",
                        help="comma-separated data-page names from the prototype's tab bar, each optionally "
                             'followed by "+devo" and "@where" (default: today,walk)')
    parser.add_argument("--themes", help="comma-separated: dark, light (default for --pages: dark,light; "
                                         "for --recipes: the themes each recipe names a picture for)")
    parser.add_argument("--prefix", default="v254", help="for --pages: start of each file name (default: v254)")
    parser.add_argument("--date", default="",
                        help="for --pages: show the prototype as on this day, YYYY-MM-DD (default: the day the script runs)")
    parser.add_argument("--out", help=f"folder for the PNG files (default for --pages: {DEFAULT_OUT}; "
                                      "for --recipes: each recipe's own picture files)")
    parser.add_argument("--browser", help="path to Chrome or Edge, if it is not in a usual place")
    args = parser.parse_args()

    if args.date and not re.fullmatch(r"\d{4}-\d{2}-\d{2}", args.date):
        raise SystemExit("--date must be YYYY-MM-DD.")
    if args.recipes and (args.pages or args.source or args.date):
        raise SystemExit("--recipes takes its prototype file and its dates from the recipe file; "
                         "leave out --pages, --source and --date.")
    if args.list:
        return run(args)
    with only_capture(ROOT):
        return run(args)


def run(args: argparse.Namespace) -> int:
    """The capture itself, or the list. A capture runs inside only_capture."""
    try:
        data = recipe_file.load(ROOT)
        recipe_file.check(data)
    except (OSError, ValueError) as exc:
        raise SystemExit(str(exc))
    size, pinned = data["size"], data["source"]
    known = {recipe["id"]: recipe for recipe in data["recipes"]}
    if args.list:
        for recipe in data["recipes"]:
            place = " / ".join(part for part in (recipe["screen"], recipe.get("state") or recipe.get("view")) if part)
            print(f"{recipe['id']}: {place}: {recipe['label']}")
            for theme, path in recipe["pictures"].items():
                print(f"    {theme}: {path}{'' if (ROOT / path).is_file() else '  (not captured yet)'}")
        named = {path for recipe in data["recipes"] for path in recipe["pictures"].values()}
        for path in sorted(p.relative_to(ROOT).as_posix() for p in (ROOT / "docs/design/reference").rglob("*.png")):
            if path not in named:
                print(f"no recipe names: {path}")
        return 0

    notes: list[str] = []
    jobs, extra, out = plan(args, known, notes=notes)
    for note in notes:
        print(note)
    browser = find_browser(args.browser)
    try:
        html = preview.read_revision(ROOT, args.source) if args.source else preview.read_source(ROOT, pinned)
    except ValueError as exc:
        raise SystemExit(str(exc))
    with tempfile.TemporaryDirectory(prefix="fs-prototype-capture-") as tmp:
        folder = Path(tmp)
        preview.write_preview(folder, html, recipe_file.for_driver(data, extra))
        frame = preview.write_capture_frame(folder, size)

        def shoot(ident: str, theme: str, shot: Path, number: int) -> None:
            # A fresh browser profile each time, so every picture starts from first run.
            capture(browser, frame, ident, theme, shot, folder / f"profile-{number}", size)

        # A recipe's "shown" is the day its pictures show. It is written as soon as
        # the recipe's pictures are in place, so a browser that fails on a later
        # recipe cannot leave new pictures under an old date. The day is read for
        # each recipe, before its first picture, and checked again before its
        # pictures are kept (take), so a batch that runs past midnight mixes no days.
        dated: list[str] = []

        def record(ident: str, today: str) -> None:
            if not args.recipes or out or ident not in known:
                return
            day = known[ident].get("date", today)
            was = known[ident]["shown"]
            if was != day:
                known[ident]["shown"] = day
                try:
                    save(ROOT / recipe_file.PATH, data)
                except BaseException:
                    known[ident]["shown"] = was
                    raise
                dated.append(ident)

        files, taken, missed = take(jobs, shoot, folder / "shots", done=record,
                                    clock=lambda: datetime.date.today().isoformat())
    written = sum(file.stat().st_size for file in files)
    if dated:
        print(f"updated the shown date of {', '.join(dated)} in {recipe_file.PATH}")
    source = args.source or f"{pinned['commit']}:{pinned['path']}"
    print(f"{len(files)} pictures, {written:,} bytes; source: {source}; "
          f"size {size['width']}x{size['height']}; date: {args.date or 'each recipe has its own, or today'}; "
          f"browser: {browser}")
    if missed:
        print(f"{len(missed)} did not land where they should. No picture of those recipes was written or changed.")
    return 1 if missed else 0


if __name__ == "__main__":
    sys.exit(main())
