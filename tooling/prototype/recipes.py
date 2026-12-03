"""The one list of prototype recipes: how to reach each Atlas screen in the HTML prototype.

A recipe is data: the tab, then what to press and type, then where to scroll.
Three things read this one list, so a picture and a link cannot show
different things:

* dev/capture_prototype_reference.py takes the pictures;
* tooling/architecture/page_flow.py shows them in the Atlas;
* tooling/prototype/preview.py gives the driver (driver.js) the same steps.

This module checks the shape of the file and nothing else. Whether a recipe
names a real Atlas screen, and whether its picture files exist, is checked
where the Atlas is built (page_flow.py), because that is where a missing
picture has to be drift and an unknown screen has to be a fault.

Python 3.11+ standard library only.
"""
from __future__ import annotations

import datetime
import json
import re
from pathlib import Path, PurePosixPath
from urllib.parse import quote

PATH = "docs/architecture/explorer/prototype-recipes.json"
SCHEMA = 1
IDENTIFIER = re.compile(r"[a-z][a-z0-9-]*\Z")
SHA = re.compile(r"[0-9a-f]{40}\Z")
DAY = re.compile(r"\d{4}-\d{2}-\d{2}\Z")
# Only pictures may be named, and only from these two places: the Atlas build
# copies every file a recipe names, so a recipe must not be able to name anything else.
PICTURE = re.compile(r"docs/design/reference/[a-z0-9-]+/[A-Za-z0-9._-]+\.png\Z")
GOLDEN = re.compile(r"mobile/test/(?:[A-Za-z0-9_-]+/)+goldens/[A-Za-z0-9._-]+\.png\Z")
SOURCE_PATH = re.compile(r"versions/app-v\d+\.html\Z")
THEMES = ("dark", "light")
FIRST_RUN = ("skip", "agree", "none")
TABS = ("today", "fuel", "train", "walk", "board", "checkin")
WITHOUT = {
    "new-in-app": "New in the Flutter app",
    "from-contract": "Comes from a contract",
    "cannot-reach": "Cannot be reached in the prototype",
}
STEP_KEYS = {"click": {"click", "text", "nth"}, "type": {"type", "value", "text", "nth"},
             "scroll": {"scroll", "in"}, "wait": {"wait"}}


def load(root: Path) -> dict:
    return json.loads((root / PATH).read_text(encoding="utf-8"))


def address(recipe: dict) -> str:
    """The part of a link after the page: #screen=...&state=...

    A screen's first recipe in the list is the screen as it opens, and
    "#screen=<id>" alone opens that one.
    """
    parts = [("screen", recipe["screen"])]
    parts += [(key, recipe[key]) for key in ("state", "view") if recipe.get(key)]
    return "#" + "&".join(f"{key}={quote(value, safe='')}" for key, value in parts)


# Python spellings JavaScript has no meaning for: named groups and their
# references, comments, flags and conditionals in the pattern, atomic groups,
# \A and \Z.
PYTHON_ONLY = re.compile(r"\(\?P|\(\?#|\(\?[aiLmsux-]+[:)]|\(\?\(|\(\?>|\\[AZ]")


def possessive(pattern: str) -> bool:
    """True for a possessive quantifier: a++, a*+, a?+, a{2}+.

    Python 3.11 runs these and JavaScript refuses them. An escaped character
    or a character class ("\\++", "[*+]+") is not one.
    """
    bare = re.sub(r"\\.", "", pattern)                 # escaped characters
    bare = re.sub(r"\[\^?\]?[^\]]*\]", "", bare)        # character classes
    return bool(re.search(r"[*+?}]\+", bare))


def check(data: object) -> None:
    """Raise ValueError on the first thing wrong with the shape of the recipe file."""

    def fail(message: str):
        raise ValueError("Prototype recipes: " + message)

    def text(item: dict, key: str, where: str, pattern: re.Pattern | None = None, optional: bool = False) -> str:
        if key not in item:
            if optional:
                return ""
            fail(f"{where}: missing {key}")
        value = item[key]
        if not isinstance(value, str) or not value.strip():
            fail(f"{where}: {key} must be a nonempty string")
        if pattern and not pattern.fullmatch(value):
            fail(f"{where}: {key} is not allowed: {value!r}")
        return value

    def day(item: dict, key: str, where: str) -> str:
        # The shape, then the calendar: 2026-02-30 has the shape and is not a day.
        value = text(item, key, where, DAY)
        try:
            datetime.date.fromisoformat(value)
        except ValueError:
            fail(f"{where}: {key} is not a day in the calendar: {value!r}")
        return value

    def unknown_keys(item: dict, allowed: set[str], where: str) -> None:
        extra = sorted(set(item) - allowed)
        if extra:
            fail(f"{where}: unknown field {', '.join(extra)}")

    def pattern_ok(value: str, where: str) -> None:
        # The driver runs "text" as a JavaScript regular expression. Python cannot
        # compile JavaScript, so this refuses what Python allows and JavaScript
        # does not; dev/test_prototype_driver.cjs compiles every pattern for real.
        if PYTHON_ONLY.search(value) or possessive(value):
            fail(f"{where}: text must be a JavaScript pattern; this is Python only: {value!r}")
        try:
            re.compile(value)
        except re.error:
            fail(f"{where}: text is not a pattern: {value!r}")

    if not isinstance(data, dict):
        fail("expected an object")
    unknown_keys(data, {"schema", "about", "source", "size", "preview", "recipes", "without"}, "file")
    preview = data.get("preview", {})
    if not isinstance(preview, dict) or set(preview) - {"publish", "note"} or not isinstance(preview.get("publish", False), bool):
        fail("preview must be an object with publish: true or false")
    if data.get("schema") != SCHEMA:
        fail("unsupported schema")

    source = data.get("source")
    if not isinstance(source, dict):
        fail("missing source")
    unknown_keys(source, {"version", "commit", "blob", "path", "branch", "note"}, "source")
    text(source, "version", "source", re.compile(r"v\d+\Z"))
    # A branch name moves. Only a full commit id pins what is read.
    text(source, "commit", "source", SHA)
    text(source, "blob", "source", SHA)
    text(source, "path", "source", SOURCE_PATH)

    size = data.get("size")
    if (not isinstance(size, dict) or set(size) != {"width", "height"}
            or any(type(size[k]) is not int or not 200 <= size[k] <= 2000 for k in size)):
        fail("size must give a width and a height in whole points")

    recipes = data.get("recipes")
    if not isinstance(recipes, list) or not recipes:
        fail("recipes must be a nonempty list")
    ids: set[str] = set()
    places: set[tuple[str, str, str]] = set()
    pictures: dict[str, str] = {}
    for recipe in recipes:
        if not isinstance(recipe, dict):
            fail("a recipe must be an object")
        ident = text(recipe, "id", "recipe", IDENTIFIER)
        where = f"recipe {ident}"
        unknown_keys(recipe, {"id", "screen", "state", "view", "label", "firstRun", "date", "tab", "steps", "scroll",
                              "expect", "pictures", "shown", "golden", "differs"}, where)
        if ident in ids:
            fail(f"duplicate recipe id: {ident}")
        ids.add(ident)
        screen = text(recipe, "screen", where, IDENTIFIER)
        state = text(recipe, "state", where, IDENTIFIER, optional=True)
        view = text(recipe, "view", where, IDENTIFIER, optional=True)
        if state and view:
            fail(f"{where}: name a state or a view, not both")
        if (screen, state, view) in places:
            fail(f"{where}: another recipe already opens {screen} {state or view or 'as it opens'}")
        places.add((screen, state, view))
        text(recipe, "label", where)
        text(recipe, "differs", where, optional=True)
        if recipe.get("firstRun", "skip") not in FIRST_RUN:
            fail(f"{where}: firstRun must be one of {', '.join(FIRST_RUN)}")
        if "date" in recipe:
            day(recipe, "date", where)
        if "tab" in recipe and recipe["tab"] not in TABS:
            fail(f"{where}: tab must be one of {', '.join(TABS)}")
        if "scroll" in recipe:
            text(recipe, "scroll", where)

        steps = recipe.get("steps", [])
        if not isinstance(steps, list):
            fail(f"{where}: steps must be a list")
        for number, step in enumerate(steps, start=1):
            at = f"{where} step {number}"
            kinds = [kind for kind in STEP_KEYS if isinstance(step, dict) and kind in step]
            if len(kinds) != 1:
                fail(f"{at}: a step is exactly one of click, type, scroll, wait")
            kind = kinds[0]
            unknown_keys(step, STEP_KEYS[kind], at)
            if kind == "wait":
                if type(step["wait"]) is not int or not 0 < step["wait"] <= 10000:
                    fail(f"{at}: wait is a number of milliseconds, at most 10000")
                continue
            text(step, kind, at)
            if kind == "type" and not isinstance(step.get("value"), str):
                fail(f"{at}: type needs the value to type, as text")
            if "text" in step:
                pattern_ok(text(step, "text", at), at)
            if "in" in step:
                text(step, "in", at)
            if "nth" in step and (type(step["nth"]) is not int or step["nth"] < 0):
                fail(f"{at}: nth counts from 0")

        # Every recipe says how to tell it landed, so a link that opens the wrong screen can be caught.
        expect = recipe.get("expect")
        if not isinstance(expect, dict) or not ({"page", "see"} & set(expect)):
            fail(f"{where}: expect must name the page that shows, or something to see on it")
        unknown_keys(expect, {"page", "see", "text"}, f"{where} expect")
        for key in expect:
            text(expect, key, f"{where} expect")
        if "text" in expect:
            if "see" not in expect:
                fail(f"{where}: expect text needs see")
            pattern_ok(expect["text"], f"{where} expect")

        shots = recipe.get("pictures")
        if not isinstance(shots, dict) or "dark" not in shots:
            fail(f"{where}: pictures must name at least the dark picture")
        for kind, pattern, label in (("pictures", PICTURE, "docs/design/reference/<area>/"),
                                     ("golden", GOLDEN, "a goldens folder under mobile/test/")):
            group = recipe.get(kind, {})
            if not isinstance(group, dict):
                fail(f"{where}: {kind} must be an object")
            unknown_keys(group, set(THEMES), f"{where} {kind}")
            for theme, path in group.items():
                if not isinstance(path, str) or not pattern.fullmatch(path) or ".." in PurePosixPath(path).parts:
                    fail(f"{where}: {kind} must be a PNG file in {label}: {path!r}")
        for theme, path in shots.items():
            if path in pictures:
                fail(f"{where}: {path} is already the picture of recipe {pictures[path]}")
            pictures[path] = ident
        day(recipe, "shown", where)
        if "date" in recipe and recipe["shown"] != recipe["date"]:
            fail(f"{where}: shown must be the recipe's own date")

    without = data.get("without", [])
    if not isinstance(without, list):
        fail("without must be a list")
    listed: set[str] = set()
    for entry in without:
        if not isinstance(entry, dict):
            fail("a without entry must be an object")
        screen = text(entry, "screen", "without", IDENTIFIER)
        where = f"without {screen}"
        unknown_keys(entry, {"screen", "why", "reason"}, where)
        if not isinstance(entry.get("why"), str) or entry["why"] not in WITHOUT:
            fail(f"{where}: why must be one of {', '.join(WITHOUT)}")
        text(entry, "reason", where)
        if screen in listed:
            fail(f"{where}: listed twice")
        if any(place[0] == screen for place in places):
            fail(f"{where}: has a recipe and a reason for having none")
        listed.add(screen)


def for_driver(data: dict, extra: list[dict] | None = None) -> dict:
    """What the page is given: the steps, and nothing about files in the repository."""
    keep = ("id", "screen", "state", "view", "label", "firstRun", "date", "tab", "steps", "scroll", "expect")
    return {"source": {key: data["source"][key] for key in ("version", "commit", "path")},
            "recipes": [{key: recipe[key] for key in keep if key in recipe}
                        for recipe in list(data["recipes"]) + list(extra or [])]}
