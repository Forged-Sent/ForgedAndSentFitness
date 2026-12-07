"""The recipe file is the one list three tools read. Its shape is checked here, in one place."""
import argparse
import copy
import importlib.util
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from unittest import mock
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import preview  # noqa: E402
import recipes  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SHA = "0123456789abcdef0123456789abcdef01234567"


def minimal() -> dict:
    return {
        "schema": 1,
        "source": {"version": "v254", "commit": SHA, "blob": SHA[::-1], "path": "versions/app-v254.html"},
        "size": {"width": 390, "height": 844},
        "recipes": [
            {"id": "today", "screen": "today", "label": "Today as it opens", "tab": "today", "scroll": "top",
             "expect": {"page": "today"}, "shown": "2026-12-02",
             "pictures": {"dark": "docs/design/reference/s1-today/v254-today-dark.png"},
             "golden": {"dark": "mobile/test/features/today/goldens/today_dark.png"}},
            {"id": "today-boxes", "screen": "today", "state": "the-day", "label": "The boxes", "tab": "today",
             "steps": [{"click": "#tasks", "text": "^read"}, {"type": "input", "value": "5", "nth": 1}, {"wait": 200},
                       {"scroll": "end"}],
             "expect": {"see": "#tasks", "text": "boxes"}, "shown": "2026-11-09", "date": "2026-11-09",
             "pictures": {"dark": "docs/design/reference/s1-today/v254-boxes-dark.png",
                          "light": "docs/design/reference/s1-today/v254-boxes-light.png"}},
        ],
        "without": [{"screen": "sign-in", "why": "from-contract", "reason": "It comes from the sign-in contract."}],
    }


class ShapeTests(unittest.TestCase):
    def refused(self, message, change):
        data = minimal()
        change(data)
        with self.assertRaisesRegex(ValueError, message):
            recipes.check(data)

    def test_a_well_formed_file_passes(self):
        recipes.check(minimal())

    def test_the_file_in_the_repository_passes(self):
        data = recipes.load(ROOT)
        recipes.check(data)
        self.assertEqual(data["size"], {"width": 390, "height": 844})

    def test_the_prototype_is_pinned_by_a_full_commit_id_and_never_a_branch(self):
        self.refused("source: commit", lambda d: d["source"].update(commit="origin/app/v241-bold"))
        self.refused("source: commit", lambda d: d["source"].update(commit=SHA[:12]))
        self.refused("source: blob", lambda d: d["source"].update(blob="a0405dee"))

    def test_the_prototype_file_is_a_version_file(self):
        self.refused("source: path", lambda d: d["source"].update(path="index.html"))
        self.refused("source: path", lambda d: d["source"].update(path="../versions/app-v254.html"))

    def test_ids_are_unique_and_one_recipe_opens_one_place(self):
        self.refused("duplicate recipe id", lambda d: d["recipes"][1].update(id="today"))
        self.refused("already opens", lambda d: d["recipes"].append({**copy.deepcopy(d["recipes"][1]), "id": "again"}))
        self.refused("a state or a view, not both", lambda d: d["recipes"][1].update(view="boxes"))

    def test_a_step_is_one_known_thing(self):
        self.refused("exactly one of click, type, scroll, wait", lambda d: d["recipes"][1]["steps"].append({"run": "go('fuel')"}))
        self.refused("exactly one of", lambda d: d["recipes"][1]["steps"].append({"click": "a", "type": "b"}))
        self.refused("unknown field", lambda d: d["recipes"][1]["steps"].append({"click": "a", "script": "x"}))
        self.refused("type needs the value", lambda d: d["recipes"][1]["steps"].append({"type": "input"}))
        self.refused("text is not a pattern", lambda d: d["recipes"][1]["steps"].append({"click": "a", "text": "("}))

    def test_whether_the_preview_is_published_is_true_or_false_and_nothing_else(self):
        for good in ({"publish": True}, {"publish": False}, {"publish": True, "note": "why"}, {}):
            data = minimal()
            data["preview"] = good
            recipes.check(data)
        for bad in ({"publish": "yes"}, {"publish": 1}, {"publish": True, "to": "https://elsewhere.example"}, [True], "true"):
            with self.subTest(bad=bad):
                self.refused("preview must be an object", lambda d: d.update(preview=bad))

    def test_a_reason_of_the_wrong_kind_is_refused_as_a_fault_in_the_file(self):
        for why in (["from-contract"], {"a": 1}, None, 3, "because"):
            with self.subTest(why=why):
                self.refused("why must be one of", lambda d: d["without"][0].update(why=why))

    def test_text_must_be_a_pattern_a_browser_can_run(self):
        # The driver runs it as a JavaScript regular expression. These are Python only.
        for pattern in ("(?P<name>Today)", "(?P=name)", "(?i)today", "(?#note)today", r"\Atoday", r"today\Z", "(?(1)a|b)",
                        # Possessive quantifiers and atomic groups: Python 3.11 runs them, JavaScript does not.
                        "a++", "amen*+", "a?+b", "a{2}+", "(?>amen)"):
            with self.subTest(pattern=pattern):
                self.refused("must be a JavaScript pattern", lambda d: d["recipes"][1]["steps"].append({"click": "a", "text": pattern}))
                self.refused("must be a JavaScript pattern", lambda d: d["recipes"][1]["expect"].update(text=pattern))
        for pattern in ("^not now$", "(?:a|b)", "(?=a)", "(?!a)b", r"\bamen\b", "a+?", r"1\+\+", "[*+]+", "[+]+b", r"\{2\}+"):
            data = minimal()
            data["recipes"][1]["steps"].append({"click": "a", "text": pattern})
            recipes.check(data)
        self.refused("wait is a number", lambda d: d["recipes"][1]["steps"].append({"wait": 60000}))

    def test_every_recipe_says_how_to_tell_it_landed(self):
        self.refused("expect must name", lambda d: d["recipes"][0].pop("expect"))
        self.refused("expect text needs see", lambda d: d["recipes"][0].update(expect={"page": "today", "text": "x"}))

    def test_a_recipe_can_name_only_pictures_and_only_in_the_two_picture_folders(self):
        def path(kind, value):
            return lambda d: d["recipes"][0][kind].update(dark=value)
        self.refused("pictures must be a PNG file", path("pictures", "docs/design/reference/s1-today/notes.md"))
        self.refused("pictures must be a PNG file", path("pictures", "mobile/lib/main.dart"))
        self.refused("pictures must be a PNG file", path("pictures", "docs/design/reference/../../../secret.png"))
        self.refused("pictures must be a PNG file", path("pictures", "/etc/passwd.png"))
        self.refused("golden must be a PNG file", path("golden", "docs/design/reference/s1-today/v254-today-dark.png"))
        self.refused("golden must be a PNG file", path("golden", "mobile/test/features/today/today_test.dart"))
        self.refused("at least the dark picture", lambda d: d["recipes"][0].update(pictures={"light": "docs/design/reference/a/b.png"}))
        self.refused("already the picture of recipe today",
                     lambda d: d["recipes"][1]["pictures"].update(dark=d["recipes"][0]["pictures"]["dark"]))

    def test_a_dated_recipe_shows_its_own_date(self):
        self.refused("shown must be the recipe's own date", lambda d: d["recipes"][1].update(shown="2026-12-02"))
        self.refused("date is not allowed", lambda d: d["recipes"][1].update(date="Monday"))

    def test_a_day_is_a_day_in_the_calendar(self):
        self.refused("shown is not a day in the calendar", lambda d: d["recipes"][0].update(shown="2026-02-30"))
        self.refused("date is not a day in the calendar", lambda d: d["recipes"][1].update(date="2026-02-30", shown="2026-02-30"))
        self.refused("shown is not a day in the calendar", lambda d: d["recipes"][0].update(shown="2026-13-01"))
        self.refused("shown is not a day in the calendar", lambda d: d["recipes"][0].update(shown="2027-02-29"))
        data = minimal()
        data["recipes"][0]["shown"] = "2028-02-29"           # a leap day
        data["recipes"][1].update(date="2028-02-29", shown="2028-02-29")
        recipes.check(data)

    def test_the_two_amen_recipes_can_tell_locked_from_unlocked(self):
        # Both land on the devotional page. What tells them apart is the Amen control, so each says its state:
        # a reading whose end no longer unlocks Amen is a miss, not a picture of the locked page under the wrong name.
        real = {recipe["id"]: recipe for recipe in recipes.load(ROOT)["recipes"]}
        self.assertEqual(real["devotional"]["expect"], {"page": "devo", "see": "#devo-read:disabled"})
        self.assertEqual(real["devotional-end"]["expect"], {"page": "devo", "see": "#devo-read:not(:disabled)", "text": "^amen$"})

    def test_a_screen_without_a_recipe_gives_one_of_the_known_reasons(self):
        self.refused("why must be one of", lambda d: d["without"][0].update(why="later"))
        self.refused("missing reason", lambda d: d["without"][0].pop("reason"))
        self.refused("has a recipe and a reason for having none", lambda d: d["without"][0].update(screen="today"))
        self.refused("listed twice", lambda d: d["without"].append(dict(d["without"][0])))

    def test_unknown_fields_are_refused(self):
        self.refused("unknown field", lambda d: d["recipes"][0].update(patch="window.go = null"))
        self.refused("unknown field", lambda d: d.update(scripts=[]))


class AddressTests(unittest.TestCase):
    def test_an_address_names_the_screen_and_then_its_state_or_view(self):
        data = minimal()
        self.assertEqual(recipes.address(data["recipes"][0]), "#screen=today")
        self.assertEqual(recipes.address(data["recipes"][1]), "#screen=today&state=the-day")
        self.assertEqual(recipes.address({"screen": "fuel", "view": "meal-ideas"}), "#screen=fuel&view=meal-ideas")

    def test_the_page_is_given_the_steps_and_nothing_about_files(self):
        given = recipes.for_driver(minimal())
        self.assertEqual(given["source"], {"version": "v254", "commit": SHA, "path": "versions/app-v254.html"})
        self.assertEqual([r["id"] for r in given["recipes"]], ["today", "today-boxes"])
        self.assertFalse({"pictures", "golden", "shown"} & set(given["recipes"][0]))
        self.assertNotIn("without", given)


class PreviewTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.folder = Path(self.temp.name)

    def test_the_page_is_the_prototype_file_with_a_head_in_front_and_one_line_behind(self):
        html = "<style>body{}</style>\n<div id=\"app\"></div>\n<script>var a = 1;</script>\n"
        page = preview.page(html)
        self.assertEqual(page, preview.HEAD + html + preview.TAIL)
        # Nothing inside the prototype file is touched.
        self.assertEqual(page[len(preview.HEAD):len(page) - len(preview.TAIL)], html)
        self.assertEqual(page.count("</head>"), 1)

    def test_the_preview_is_four_files_and_the_recipe_list_cannot_end_its_script(self):
        data = recipes.for_driver(minimal())
        data["recipes"][0]["label"] = "</script><script>alert(1)</script> & more"
        app = preview.write_preview(self.folder, "<p>prototype</p>", data)
        self.assertEqual(sorted(p.name for p in self.folder.iterdir()), ["app.html", "driver.js", "mock-claude.js", "recipes.js"])
        self.assertEqual(app.read_text(encoding="utf-8"), preview.page("<p>prototype</p>"))
        listed = (self.folder / "recipes.js").read_text(encoding="utf-8")
        self.assertNotIn("</script>", listed)
        self.assertNotIn("<", listed.split("window.FS_PROTOTYPE = ", 1)[1])
        self.assertEqual((self.folder / "driver.js").read_bytes(), (ROOT / preview.DRIVER).read_bytes())
        self.assertEqual((self.folder / "mock-claude.js").read_bytes(), (ROOT / preview.MOCK).read_bytes())

    def git(self, *args):
        return subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid", "-c", "commit.gpgsign=false",
                               "-c", "core.autocrlf=false", *args],
                              cwd=self.folder, check=True, capture_output=True, text=True).stdout.strip()

    def test_the_prototype_is_read_from_the_pinned_commit_and_a_different_file_is_refused(self):
        self.git("init", "-q")
        (self.folder / "versions").mkdir()
        (self.folder / "versions/app-v254.html").write_text("<p>pinned</p>\n", encoding="utf-8", newline="")
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "pinned")
        commit, blob = self.git("rev-parse", "HEAD"), self.git("rev-parse", "HEAD:versions/app-v254.html")
        # The working tree moves on. What is read does not.
        (self.folder / "versions/app-v254.html").write_text("<p>edited on a branch</p>\n", encoding="utf-8")
        source = {"commit": commit, "blob": blob, "path": "versions/app-v254.html"}
        self.assertEqual(preview.read_source(self.folder, source, fetch=False), "<p>pinned</p>\n")
        with self.assertRaisesRegex(ValueError, "the recipe file pins"):
            preview.read_source(self.folder, {**source, "blob": SHA}, fetch=False)
        with self.assertRaisesRegex(ValueError, "is not in this clone"):
            preview.read_source(self.folder, {**source, "commit": SHA}, fetch=False)

    # ---- the form the docs site publishes --------------------------------

    def test_the_published_page_is_the_prototype_file_with_what_is_listed_in_front_and_one_line_behind(self):
        html = "<style>body{}</style>\n<div id=\"app\"></div>\n<script>var a = 1;</script>\n"
        page = preview.page(html, published=True)
        self.assertEqual(page, preview.PUBLISHED_HEAD + html + preview.TAIL)
        self.assertEqual(page[len(preview.PUBLISHED_HEAD):len(page) - len(preview.TAIL)], html)
        self.assertEqual(page.count("</head>"), 1)
        head = preview.PUBLISHED_HEAD
        # The order matters: the policy and the storage guard are there before any script of the prototype's.
        order = ["Content-Security-Policy", "window.top === window", "memory-storage.js", "recipes.js", "mock-claude.js",
                 "driver.js", "FS_PROTOTYPE_DRIVER.before()"]
        self.assertEqual(sorted(order, key=head.index), order)
        # Every script the head loads is one of the preview's own files, by its plain name.
        self.assertEqual(re.findall(r'<script src="([^"]+)"', head), ["memory-storage.js", "recipes.js", "mock-claude.js", "driver.js"])

    def test_the_policy_lets_the_prototype_send_nothing_to_another_site(self):
        policy = dict(part.strip().split(" ", 1) for part in preview.APP_POLICY.split(";"))
        self.assertEqual(policy["default-src"], "'none'")
        self.assertEqual(policy["connect-src"], "'self'")
        self.assertEqual(policy["form-action"], "'none'")
        self.assertEqual(policy["base-uri"], "'none'")
        elsewhere = sorted(set(re.findall(r"https?://[^\s;']+", preview.APP_POLICY)))
        self.assertEqual(elsewhere, ["https://fonts.googleapis.com", "https://fonts.gstatic.com"])
        self.assertNotIn("*", preview.APP_POLICY)
        self.assertNotIn("unsafe-eval", preview.APP_POLICY)
        # The page around it runs no inline script at all.
        self.assertIn("script-src 'self';", preview.FRAME_POLICY)
        self.assertNotIn("unsafe", preview.FRAME_POLICY)
        self.assertNotIn("http", preview.FRAME_POLICY)

    def test_the_published_preview_is_eight_files_and_the_strip_is_in_the_page_a_reader_opens(self):
        data = recipes.for_driver(minimal())
        data["source"]["version"] = 'v254"><script>alert(1)</script>'
        written = preview.write_published(self.folder, "<p>prototype</p>", data)
        self.assertEqual(written, sorted(preview.PUBLISHED_FILES))
        self.assertEqual(sorted(p.name for p in self.folder.iterdir()), sorted(preview.PUBLISHED_FILES))
        self.assertEqual((self.folder / "index.html").read_text(encoding="utf-8").count(preview.MARKER), 1)
        self.assertEqual((self.folder / "app.html").read_text(encoding="utf-8"), preview.page("<p>prototype</p>", published=True))
        for name, source in (("memory-storage.js", preview.STORAGE), ("frame.js", preview.FRAME_SCRIPT),
                             ("frame.css", preview.FRAME_STYLE), ("driver.js", preview.DRIVER), ("mock-claude.js", preview.MOCK)):
            self.assertEqual((self.folder / name).read_bytes(), (ROOT / source).read_bytes(), name)
        index = (self.folder / "index.html").read_text(encoding="utf-8")
        self.assertIn("This is the prototype, with made-up data. It is not the app.", index)
        self.assertIn(preview.FRAME_POLICY, index)
        self.assertEqual(index.count("</head>"), 1)
        # Its only script is its own file, and a version that is not a version stays text.
        self.assertEqual(re.findall(r"<script[^>]*>", index), ['<script src="frame.js">'])
        self.assertNotIn("<script>alert(1)</script>", index)
        # The sentence about saving is not in the page. frame.js writes it when the prototype's page has reported.
        self.assertNotIn("saved or sent", index)
        self.assertIn("Nothing typed here is saved or sent.", (ROOT / preview.FRAME_SCRIPT).read_text(encoding="utf-8"))
        # A file that should not be there stops the build.
        (self.folder / "extra.html").write_text("x", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "unexpected files"):
            preview.write_published(self.folder, "<p>prototype</p>", data)

    def repository(self, publish=True):
        """A small repository with a pinned prototype file and this repository's preview files."""
        self.git("init", "-q")
        (self.folder / "versions").mkdir()
        (self.folder / "versions/app-v254.html").write_text("<p>pinned</p>\n", encoding="utf-8", newline="")
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "pinned")
        data = minimal()
        data["source"].update(commit=self.git("rev-parse", "HEAD"), blob=self.git("rev-parse", "HEAD:versions/app-v254.html"))
        if publish is not None:
            data["preview"] = {"publish": publish}
        for source in (preview.MOCK, preview.DRIVER, preview.STORAGE, preview.FRAME_SCRIPT, preview.FRAME_STYLE):
            (self.folder / source).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / source, self.folder / source)
        self.save(data)
        # The checkout moves on. What is published does not.
        (self.folder / "versions/app-v254.html").write_text("<p>edited on a branch</p>\n", encoding="utf-8")
        return data

    def save(self, data):
        (self.folder / recipes.PATH).parent.mkdir(parents=True, exist_ok=True)
        (self.folder / recipes.PATH).write_text(json.dumps(data), encoding="utf-8")

    def test_the_site_gets_the_preview_built_from_the_pinned_commit(self):
        data = self.repository()
        result = preview.build_published(self.folder, self.folder / "out", fetch=False)
        self.assertEqual(result, {"published": True, "version": "v254", "commit": data["source"]["commit"],
                                  "path": "versions/app-v254.html", "recipes": 2, "files": sorted(preview.PUBLISHED_FILES)})
        app = (self.folder / "out/app.html").read_text(encoding="utf-8")
        self.assertEqual(app, preview.PUBLISHED_HEAD + "<p>pinned</p>\n" + preview.TAIL)
        self.assertNotIn("edited on a branch", app)

    def test_turned_off_or_left_out_nothing_is_built_and_the_result_says_why(self):
        for publish in (False, None):
            with self.subTest(publish=publish):
                self.repository(publish) if not (self.folder / ".git").exists() else None
                data = recipes.load(self.folder)
                data.pop("preview", None)
                if publish is False:
                    data["preview"] = {"publish": False}
                self.save(data)
                self.older_preview(self.folder / "out")
                result = preview.build_published(self.folder, self.folder / "out", fetch=False)
                self.assertFalse(result["published"])
                self.assertIn("turned off", result["reason"])
                self.assertFalse((self.folder / "out").exists(), "an older build is not left to be published")

    def older_preview(self, folder):
        """A preview an earlier run of this tool wrote."""
        folder.mkdir(exist_ok=True)
        (folder / "index.html").write_text("<head>" + preview.MARKER + "</head> its strip", encoding="utf-8")
        (folder / "app.html").write_text("an older build", encoding="utf-8")

    def tree(self, folder):
        return sorted((p.relative_to(folder).as_posix(), p.read_bytes() if p.is_file() else b"") for p in folder.rglob("*"))

    def test_a_folder_that_only_looks_like_a_preview_is_never_deleted(self):
        data = self.repository()
        out = self.folder / "out"
        cases = {"published": dict(data), "turned off": {**data, "preview": {"publish": False}},
                 "commit cannot be had": {**data, "source": {**data["source"], "commit": SHA}}}
        for name, saved in cases.items():
            with self.subTest(case=name):
                # Somebody's own folder with a page called index.html in it, and nothing else.
                shutil.rmtree(out, ignore_errors=True)
                out.mkdir()
                (out / "index.html").write_text("<h1>My own site</h1>", encoding="utf-8")
                before = self.tree(out)
                self.save(saved)
                with self.assertRaisesRegex(ValueError, "It is not replaced"):
                    preview.build_published(self.folder, out, fetch=False)
                self.assertEqual(self.tree(out), before)
                # An empty folder holds nothing to lose: it may be used.
                shutil.rmtree(out)
                out.mkdir()
                result = preview.build_published(self.folder, out, fetch=False)
                self.assertEqual(result["published"], name == "published")

    def test_a_link_to_a_folder_is_never_followed(self):
        data = self.repository()
        target, link = self.folder / "elsewhere", self.folder / "out"
        self.older_preview(target)               # even a real older preview, when it is reached through a link
        try:
            link.symlink_to(target, target_is_directory=True)
        except OSError:
            self.skipTest("this machine does not let the test make symbolic links")
        before = self.tree(target)
        cases = {"published": dict(data), "turned off": {**data, "preview": {"publish": False}},
                 "commit cannot be had": {**data, "source": {**data["source"], "commit": SHA}}}
        for name, saved in cases.items():
            with self.subTest(case=name):
                self.save(saved)
                with self.assertRaisesRegex(ValueError, "is a link to another folder"):
                    preview.build_published(self.folder, link, fetch=False)
                self.assertTrue(link.is_symlink())
                self.assertEqual(self.tree(target), before)
        # The command line hands the path on as it was typed: the link is still a link when it is looked at.
        self.save(data)
        with mock.patch.object(preview, "ROOT", self.folder), \
                mock.patch.object(sys, "argv", ["preview.py", "--published", "--out", str(link)]), \
                redirect_stdout(io.StringIO()) as said:
            self.assertEqual(preview.main(), 1)
        self.assertIn("is a link to another folder", said.getvalue())
        self.assertEqual(self.tree(target), before)
        # The place it stages in is looked at too, before the older preview is touched.
        link.unlink()
        self.older_preview(link)
        older = self.tree(link)
        (self.folder / "out.new").symlink_to(target, target_is_directory=True)
        with self.assertRaisesRegex(ValueError, "is a link to another folder"):
            preview.build_published(self.folder, link, fetch=False)
        self.assertEqual((self.tree(link), self.tree(target)), (older, before))

    def test_a_folder_that_holds_anything_else_is_never_deleted(self):
        data = self.repository()
        out = self.folder / "out"
        cases = {"published": dict(data), "turned off": {**data, "preview": {"publish": False}},
                 "commit cannot be had": {**data, "source": {**data["source"], "commit": SHA}}}
        for name, saved in cases.items():
            for holds in ("a note", "a folder", "a preview and a note"):
                with self.subTest(case=name, holds=holds):
                    shutil.rmtree(out, ignore_errors=True)
                    out.mkdir()
                    if holds == "a folder":
                        (out / "src").mkdir()
                        (out / "src/work.py").write_text("months of work", encoding="utf-8")
                    else:
                        (out / "notes.txt").write_text("months of work", encoding="utf-8")
                    if holds == "a preview and a note":
                        self.older_preview(out)
                    before = sorted((p.relative_to(out).as_posix(), p.read_bytes() if p.is_file() else b"") for p in out.rglob("*"))
                    self.save(saved)
                    with self.assertRaisesRegex(ValueError, "It is not replaced"):
                        preview.build_published(self.folder, out, fetch=False)
                    after = sorted((p.relative_to(out).as_posix(), p.read_bytes() if p.is_file() else b"") for p in out.rglob("*"))
                    self.assertEqual(after, before)
                    self.assertFalse((self.folder / "out.new").exists())

    def test_an_older_preview_left_aside_by_a_killed_run_is_put_back_first(self):
        # A run killed after setting the older preview aside, before the new one was in place, leaves
        # out.old as the only whole copy. The next run puts it back before anything else.
        self.repository()
        self.older_preview(self.folder / "out.old")
        older = self.tree(self.folder / "out.old")
        out = self.folder / "out"
        with mock.patch.object(preview, "write_published", side_effect=OSError("no space left")), self.assertRaises(OSError):
            preview.build_published(self.folder, out, fetch=False)
        self.assertEqual(self.tree(out), older)
        self.assertFalse((self.folder / "out.old").exists())
        self.assertTrue(preview.build_published(self.folder, out, fetch=False)["published"])
        self.assertFalse((self.folder / "out.old").exists())

    def test_the_older_preview_stays_when_the_final_swap_fails(self):
        self.repository()
        out = self.folder / "out"
        self.older_preview(out)
        older = self.tree(out)
        real = os.replace

        def refused(source, target):
            # The whole new preview is written; only moving it into place fails.
            if Path(source).name == "out.new":
                raise OSError("the folder is in use")
            return real(source, target)

        with mock.patch.object(preview.os, "replace", refused), self.assertRaises(OSError):
            preview.build_published(self.folder, out, fetch=False)
        self.assertEqual(self.tree(out), older)
        self.assertFalse((self.folder / "out.new").exists())
        self.assertFalse((self.folder / "out.old").exists())
        # And the next run, with the swap working, replaces it whole.
        self.assertTrue(preview.build_published(self.folder, out, fetch=False)["published"])
        self.assertIn("<p>pinned</p>", (out / "app.html").read_text(encoding="utf-8"))
        self.assertFalse((self.folder / "out.old").exists())

    def test_an_older_preview_is_replaced_only_by_a_whole_new_one(self):
        self.repository()
        out = self.folder / "out"
        self.older_preview(out)
        older = self.tree(out)
        # Writing the new one fails: the older one is as it was, and nothing is left beside it.
        with mock.patch.object(preview, "write_published", side_effect=OSError("no space left")), self.assertRaises(OSError):
            preview.build_published(self.folder, out, fetch=False)
        self.assertEqual(self.tree(out), older)
        self.assertFalse((self.folder / "out.new").exists())
        # A run that is killed half way leaves the page with the marker, which is written first...
        real = preview.write_preview

        def killed(*args, **kwargs):
            raise KeyboardInterrupt

        with mock.patch.object(preview, "write_preview", killed), mock.patch.object(preview, "remove_preview", lambda _: None), \
                self.assertRaises(KeyboardInterrupt):
            preview.build_published(self.folder, out, fetch=False)
        self.assertEqual([p.name for p in (self.folder / "out.new").iterdir()], ["index.html"])
        self.assertEqual(self.tree(out), older)
        self.assertIs(preview.write_preview, real)
        # ...so the next run knows that folder as its own, clears it, and publishes a whole one.
        result = preview.build_published(self.folder, out, fetch=False)
        self.assertTrue(result["published"])
        self.assertEqual(sorted(p.name for p in out.iterdir()), sorted(preview.PUBLISHED_FILES))
        self.assertIn("<p>pinned</p>", (out / "app.html").read_text(encoding="utf-8"))
        self.assertFalse((self.folder / "out.new").exists())
        # Something else in the place it stages in: nothing is touched.
        (self.folder / "out.new").mkdir()
        (self.folder / "out.new/notes.txt").write_text("mine", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "It is not replaced"):
            preview.build_published(self.folder, out, fetch=False)
        self.assertEqual((self.folder / "out.new/notes.txt").read_text(encoding="utf-8"), "mine")
        self.assertEqual(sorted(p.name for p in out.iterdir()), sorted(preview.PUBLISHED_FILES))

    def test_a_commit_that_cannot_be_had_leaves_the_site_without_the_preview(self):
        data = self.repository()
        data["source"]["commit"] = SHA
        self.save(data)
        result = preview.build_published(self.folder, self.folder / "out", fetch=False)
        self.assertEqual((result["published"], result["commit"]), (False, SHA))
        self.assertIn("is not in this clone", result["reason"])
        self.assertFalse((self.folder / "out").exists())
        # With fetching allowed and nowhere to fetch from, the same: no preview, and a reason.
        result = preview.build_published(self.folder, self.folder / "out", fetch=True)
        self.assertFalse(result["published"])
        self.assertIn("could not be fetched", result["reason"])

    def test_a_prototype_file_that_is_not_the_pinned_one_stops_the_build(self):
        data = self.repository()
        data["source"]["blob"] = SHA
        self.save(data)
        with self.assertRaisesRegex(ValueError, "the recipe file pins"):
            preview.build_published(self.folder, self.folder / "out", fetch=False)
        self.assertFalse((self.folder / "out").exists())


class CapturePlanTests(unittest.TestCase):
    """dev/capture_prototype_reference.py: which pictures a run takes, and what they are called."""

    @classmethod
    def setUpClass(cls):
        spec = importlib.util.spec_from_file_location("capture", ROOT / "dev/capture_prototype_reference.py")
        cls.capture = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(cls.capture)

    def plan(self, known=None, root=ROOT, **given):
        args = argparse.Namespace(**{"recipes": None, "pages": None, "themes": None, "prefix": "v254", "date": "",
                                     "out": None, "source": None, **given})
        return self.capture.plan(args, known or {}, root)

    def names(self, **given):
        jobs, _, out = self.plan(**given)
        return [path.relative_to(out).as_posix() for _, _, path in jobs]

    def test_the_older_form_keeps_the_file_names_of_the_first_pictures(self):
        self.assertEqual(self.names(), ["v254-today-dark.png", "v254-today-light.png", "v254-walk-dark.png", "v254-walk-light.png"])
        self.assertEqual(self.names(pages="today,today@#tasks,today+devo,today+devo@end", themes="dark"),
                         ["v254-today-dark.png", "v254-today-tasks-dark.png", "v254-today-devo-dark.png", "v254-today-devo-end-dark.png"])
        self.assertEqual(self.names(pages="today+devo", date="2026-02-07", themes="light"), ["v254-today-devo-2026-02-07-light.png"])

    # No test here looks for the picture files themselves. A picture that was
    # renamed or deleted is drift: the Atlas lists it under "Needs attention"
    # (tooling/architecture/test_page_flow.py) and ci-gate stays green.
    # `capture_prototype_reference.py --list` says which files are not there
    # and which pictures no recipe names.

    def test_a_recipe_that_shows_the_day_it_is_taken_has_its_pictures_taken_together(self):
        # One "shown" date covers a recipe's pictures. Taking only one of them
        # in place would leave the other showing another day under that date.
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            known = {r["id"]: r for r in minimal()["recipes"]}
            del known["today-boxes"]["date"]
            there = root / known["today-boxes"]["pictures"]["dark"]
            there.parent.mkdir(parents=True)
            there.write_bytes(b"png")
            both = [("today-boxes", "dark", "docs/design/reference/s1-today/v254-boxes-dark.png"),
                    ("today-boxes", "light", "docs/design/reference/s1-today/v254-boxes-light.png")]
            for given in ({"recipes": "missing"}, {"recipes": "today-boxes", "themes": "light"}):
                notes = []
                args = argparse.Namespace(**{"recipes": None, "pages": None, "themes": None, "prefix": "v254", "date": "",
                                             "out": None, "source": None, **given})
                jobs, _, _ = self.capture.plan(args, known, root, notes)
                self.assertEqual([(i, t, p.relative_to(root).as_posix()) for i, t, p in jobs if i == "today-boxes"], both, given)
                self.assertEqual(len(notes), 1, given)
                self.assertIn("today-boxes: also taking dark", notes[0])
            # Into another folder nothing in the repository changes, so one theme alone is fine.
            jobs, _, out = self.plan(known, root, recipes="today-boxes", themes="light", out="check")
            self.assertEqual([p.relative_to(out).as_posix() for _, _, p in jobs], ["s1-today/v254-boxes-light.png"])

    def test_a_retake_that_fails_leaves_the_pictures_that_were_there(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            dark, light, other = root / "area/boxes-dark.png", root / "area/boxes-light.png", root / "area/today-dark.png"
            dark.parent.mkdir()
            for file in (dark, light, other):
                file.write_bytes(b"old " + file.name.encode())
            jobs = [("boxes", "dark", dark), ("boxes", "light", light), ("today", "dark", other)]
            said = []

            def shoot(ident, theme, shot, number):
                shot.parent.mkdir(parents=True, exist_ok=True)
                shot.write_bytes(b"new " + f"{ident} {theme}".encode())
                if (ident, theme) == ("boxes", "light"):
                    shot.unlink()
                    raise self.capture.Missed("boxes (light) did not land where it should: missed: nothing to press")

            written, taken, missed = self.capture.take(jobs, shoot, root / "scratch", said.append)
            # The recipe that missed keeps both of its old pictures, the dark one too, though its retake landed.
            self.assertEqual(dark.read_bytes(), b"old boxes-dark.png")
            self.assertEqual(light.read_bytes(), b"old boxes-light.png")
            self.assertEqual(other.read_bytes(), b"new today dark")
            self.assertEqual((written, taken, len(missed)), ([other], {"today"}, 1))
            self.assertTrue(said[0].startswith("MISSED boxes (light)"))
            self.assertEqual(sorted(p.name for p in dark.parent.iterdir()), ["boxes-dark.png", "boxes-light.png", "today-dark.png"])

            # A browser that fails outright stops the run. Nothing that was there is touched.
            def broken(ident, theme, shot, number):
                raise SystemExit("Browser did not write the picture")

            for file in (dark, light):
                file.write_bytes(b"old " + file.name.encode())
            with self.assertRaises(SystemExit):
                self.capture.take(jobs[:2], broken, root / "scratch", said.append)
            self.assertEqual((dark.read_bytes(), light.read_bytes()), (b"old boxes-dark.png", b"old boxes-light.png"))

    def test_each_recipe_is_finished_before_the_next_starts(self):
        # A browser that fails on the second recipe must not leave the first one's
        # new pictures under an old date: `done` is told as each recipe lands.
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            one, two = root / "area/one-dark.png", root / "area/two-dark.png"
            one.parent.mkdir()
            for file in (one, two):
                file.write_bytes(b"old")
            finished = []

            def shoot(ident, theme, shot, number):
                if ident == "two":
                    raise SystemExit("Browser did not write the picture")
                shot.parent.mkdir(parents=True, exist_ok=True)
                shot.write_bytes(b"new")

            with self.assertRaises(SystemExit):
                self.capture.take([("one", "dark", one), ("two", "dark", two)], shoot, root / "scratch",
                                  lambda _: None, finished.append)
            self.assertEqual(finished, ["one"])
            self.assertEqual((one.read_bytes(), two.read_bytes()), (b"new", b"old"))

    def test_a_recipe_whose_pictures_cross_midnight_keeps_none_of_them(self):
        # An undated recipe shows the day it is taken: dark before midnight and light after would disagree.
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            dark, light = root / "area/boxes-dark.png", root / "area/boxes-light.png"
            dark.parent.mkdir()
            dark.write_bytes(b"old dark")
            light.write_bytes(b"old light")
            days = iter(["2026-12-06", "2026-12-07", "2026-12-07", "2026-12-07"])
            finished, said = [], []

            def shoot(ident, theme, shot, number):
                shot.parent.mkdir(exist_ok=True)
                shot.write_bytes(b"new " + theme.encode())

            jobs = [("boxes", "dark", dark), ("boxes", "light", light)]
            written, taken, missed = self.capture.take(jobs, shoot, root / "scratch", said.append,
                                                       lambda ident, day: finished.append((ident, day)), clock=lambda: next(days))
            self.assertEqual((written, taken, finished), ([], set(), []))
            self.assertEqual(len(missed), 1)
            self.assertIn("the day changed from 2026-12-06 to 2026-12-07", missed[0])
            self.assertEqual((dark.read_bytes(), light.read_bytes()), (b"old dark", b"old light"))
            # Taken again within one day, it is kept and recorded under that day.
            written, taken, missed = self.capture.take(jobs, shoot, root / "scratch2", said.append,
                                                       lambda ident, day: finished.append((ident, day)), clock=lambda: "2026-12-07")
            self.assertEqual((taken, missed, finished), ({"boxes"}, [], [("boxes", "2026-12-07")]))
            self.assertEqual((dark.read_bytes(), light.read_bytes()), (b"new dark", b"new light"))

    def test_two_captures_in_one_checkout_never_run_at_once(self):
        # Same recipe or different ones: a second capture waits on nothing and refuses to start.
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            with self.capture.only_capture(root):
                for recipes in ("boxes", "fuel"):
                    with self.subTest(recipes=recipes), self.assertRaisesRegex(SystemExit, "Another capture is running"):
                        with self.capture.only_capture(root):
                            self.fail("a second capture started")
                # Another checkout is another place: it may capture at the same time.
                with tempfile.TemporaryDirectory() as other, self.capture.only_capture(Path(other)):
                    pass
            # Once the first has finished, the next may start.
            with self.capture.only_capture(root):
                pass

    def test_a_recipes_pictures_are_replaced_together_or_not_at_all(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            dark, light = root / "area/boxes-dark.png", root / "area/boxes-light.png"
            dark.parent.mkdir()
            dark.write_bytes(b"old dark")
            light.write_bytes(b"old light")
            (root / "scratch").mkdir()
            staged = []
            for name, target in (("1.png", dark), ("2.png", light)):
                (root / "scratch" / name).write_bytes(b"new " + target.name.encode())
                staged.append((root / "scratch" / name, target))
            real = self.capture.os.replace

            def fails_on_light(source, target):
                if Path(target) == light and Path(source).name.endswith(".part"):
                    raise OSError("the disk said no")
                return real(source, target)

            with mock.patch.object(self.capture.os, "replace", fails_on_light), self.assertRaises(OSError):
                self.capture.keep(staged)
            # The dark picture had already been swapped in. It is put back.
            self.assertEqual((dark.read_bytes(), light.read_bytes()), (b"old dark", b"old light"))
            self.assertEqual(sorted(p.name for p in dark.parent.iterdir()), ["boxes-dark.png", "boxes-light.png"])
            self.capture.keep(staged)
            self.assertEqual((dark.read_bytes(), light.read_bytes()), (b"new boxes-dark.png", b"new boxes-light.png"))
            self.assertEqual(sorted(p.name for p in dark.parent.iterdir()), ["boxes-dark.png", "boxes-light.png"])

    def staged(self, root):
        dark, light = root / "area/boxes-dark.png", root / "area/boxes-light.png"
        dark.parent.mkdir()
        dark.write_bytes(b"old dark")
        light.write_bytes(b"old light")
        (root / "scratch").mkdir()
        staged = []
        for name, target in (("1.png", dark), ("2.png", light)):
            (root / "scratch" / name).write_bytes(b"new " + target.name.encode())
            staged.append((root / "scratch" / name, target))
        return dark, light, staged

    def test_out_cannot_be_the_folder_the_pictures_live_in(self):
        known = {r["id"]: r for r in minimal()["recipes"]}
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            for out in ("docs/design/reference", str(root / "docs/design/reference"), "docs/design/reference/../reference"):
                with self.subTest(out=out), self.assertRaisesRegex(SystemExit, "would write over the repository's own pictures"):
                    self.plan(known, root, recipes="today", out=out)
            # Another folder is what --out is for. So is a folder inside it: no recipe's own file is there.
            jobs, _, _ = self.plan(known, root, recipes="today", out="build/check")
            self.assertEqual([path for _, _, path in jobs], [(root / "build/check/s1-today/v254-today-dark.png").resolve()])
            self.plan(known, root, recipes="today", out="docs/design/reference/scratch")

    def test_a_recipe_named_twice_is_refused_before_anything_is_taken(self):
        known = {r["id"]: r for r in minimal()["recipes"]}
        with self.assertRaisesRegex(SystemExit, "today is named more than once"):
            self.plan(known, recipes="today,today-boxes,today")
        # Two recipes that would write one file under --out are refused too.
        twins = {"a": {"pictures": {"dark": "docs/design/reference/s1-today/x.png"}, "shown": "2026-12-02"},
                 "b": {"pictures": {"dark": "docs/design/other/s1-today/x.png"}, "shown": "2026-12-02"}}
        with tempfile.TemporaryDirectory() as temp, self.assertRaisesRegex(SystemExit, "would be written to the same file"):
            self.plan(twins, Path(temp), recipes="all", out="build/check")

    def test_one_place_named_twice_in_a_swap_loses_nothing(self):
        with tempfile.TemporaryDirectory() as temp:
            dark, light, staged = self.staged(Path(temp))
            with self.assertRaisesRegex(ValueError, "named twice in one capture"):
                self.capture.keep([staged[0], (staged[1][0], dark)])
            self.assertEqual((dark.read_bytes(), light.read_bytes()), (b"old dark", b"old light"))
            self.assertEqual(sorted(p.name for p in dark.parent.iterdir()), ["boxes-dark.png", "boxes-light.png"])

    def test_pictures_go_back_when_what_is_recorded_about_them_cannot_be_saved(self):
        with tempfile.TemporaryDirectory() as temp:
            dark, light, staged = self.staged(Path(temp))

            def cannot_save():
                # Both new pictures are in place when the day they show is recorded.
                self.assertEqual((dark.read_bytes(), light.read_bytes()), (b"new boxes-dark.png", b"new boxes-light.png"))
                raise OSError("the recipe file is held open")

            with self.assertRaisesRegex(OSError, "held open"):
                self.capture.keep(staged, cannot_save)
            self.assertEqual((dark.read_bytes(), light.read_bytes()), (b"old dark", b"old light"))
            self.assertEqual(sorted(p.name for p in dark.parent.iterdir()), ["boxes-dark.png", "boxes-light.png"])

            # The same through a whole run: the recipe's pictures and its record stay as they were, and the run stops.
            def shoot(ident, theme, shot, number):
                shot.parent.mkdir(exist_ok=True)
                shot.write_bytes(b"newer " + theme.encode())

            def record(ident):
                raise OSError("the recipe file is held open")

            with self.assertRaisesRegex(OSError, "held open"):
                self.capture.take([("boxes", "dark", dark), ("boxes", "light", light)], shoot, Path(temp) / "shots",
                                  lambda _: None, record)
            self.assertEqual((dark.read_bytes(), light.read_bytes()), (b"old dark", b"old light"))

    def test_a_swap_stopped_just_after_the_old_picture_is_moved_aside_puts_it_back(self):
        with tempfile.TemporaryDirectory() as temp:
            dark, light, staged = self.staged(Path(temp))
            real = self.capture.os.replace

            def stopped(source, target):
                # The old dark picture has just been moved to .old. The person presses Ctrl+C here.
                if Path(source).name == "boxes-dark.png.part":
                    raise KeyboardInterrupt
                return real(source, target)

            with mock.patch.object(self.capture.os, "replace", stopped), self.assertRaises(KeyboardInterrupt):
                self.capture.keep(staged)
            self.assertEqual((dark.read_bytes(), light.read_bytes()), (b"old dark", b"old light"))
            self.assertEqual(sorted(p.name for p in dark.parent.iterdir()), ["boxes-dark.png", "boxes-light.png"])

    def test_an_old_picture_that_cannot_be_put_back_is_kept_and_the_next_capture_waits_for_it(self):
        with tempfile.TemporaryDirectory() as temp:
            dark, light, staged = self.staged(Path(temp))
            real = self.capture.os.replace

            def nothing_goes_back(source, target):
                if Path(target) == light and Path(source).name.endswith(".part"):
                    raise OSError("the disk said no")
                if Path(source).name.endswith(".old"):
                    raise OSError("and it said no again")
                return real(source, target)

            errors = io.StringIO()
            with mock.patch.object(self.capture.os, "replace", nothing_goes_back), redirect_stderr(errors), \
                    self.assertRaisesRegex(OSError, "the disk said no"):
                self.capture.keep(staged)
            # Neither old picture could be put back. Both are still on the disk, under the name they waited under.
            folder = dark.parent
            self.assertEqual((folder / "boxes-dark.png.old").read_bytes(), b"old dark")
            self.assertEqual((folder / "boxes-light.png.old").read_bytes(), b"old light")
            self.assertIn("Could not put back", errors.getvalue())
            self.assertIn("boxes-dark.png.old", errors.getvalue())
            self.assertFalse(list(folder.glob("*.part")))
            # The next capture of these pictures does not start, and deletes nothing.
            with self.assertRaisesRegex(SystemExit, "may be the only copy"):
                self.capture.keep(staged)
            self.assertEqual((folder / "boxes-dark.png.old").read_bytes(), b"old dark")
            self.assertEqual((folder / "boxes-light.png.old").read_bytes(), b"old light")

    def test_a_picture_with_none_before_it_is_taken_away_again_when_the_swap_fails(self):
        with tempfile.TemporaryDirectory() as temp:
            dark, light, staged = self.staged(Path(temp))
            dark.unlink()                       # the recipe is new in this theme
            real = self.capture.os.replace

            def fails_on_light(source, target):
                if Path(target) == light and Path(source).name.endswith(".part"):
                    raise OSError("the disk said no")
                return real(source, target)

            with mock.patch.object(self.capture.os, "replace", fails_on_light), self.assertRaises(OSError):
                self.capture.keep(staged)
            self.assertEqual(sorted(p.name for p in dark.parent.iterdir()), ["boxes-light.png"])
            self.assertEqual(light.read_bytes(), b"old light")

    def test_the_recipe_file_is_written_whole_or_left_as_it_was(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "prototype-recipes.json"
            path.write_text('{"schema": 1, "was": "here"}\n', encoding="utf-8")
            self.capture.save(path, {"schema": 1, "now": "caf\u00e9"})
            self.assertEqual(json.loads(path.read_text(encoding="utf-8")), {"schema": 1, "now": "caf\u00e9"})
            self.assertEqual(path.read_bytes()[-2:], b"}\n")
            self.assertEqual([p.name for p in path.parent.iterdir()], ["prototype-recipes.json"])
            before = path.read_bytes()
            # The write fails half way: the file that was there is still there, whole.
            real = Path.write_text

            def half(self_path, text, *args, **kwargs):
                real(self_path, text[:10], *args, **kwargs)
                raise OSError("no space left")

            with mock.patch.object(Path, "write_text", half), self.assertRaises(OSError):
                self.capture.save(path, {"schema": 1, "lost": True})
            self.assertEqual(path.read_bytes(), before)
            json.loads(path.read_text(encoding="utf-8"))
            self.assertEqual([p.name for p in path.parent.iterdir()], ["prototype-recipes.json"])
            # The move into place fails: the same.
            with mock.patch.object(self.capture.os, "replace", side_effect=OSError("held open")), self.assertRaises(OSError):
                self.capture.save(path, {"schema": 1, "lost": True})
            self.assertEqual(path.read_bytes(), before)
            self.assertEqual([p.name for p in path.parent.iterdir()], ["prototype-recipes.json"])

    def test_the_older_form_becomes_a_recipe_the_driver_runs(self):
        _, extra, _ = self.plan(pages="today+devo@end", date="2026-02-07")
        self.assertEqual(extra, [{"id": "page-0", "screen": "page", "label": "today", "tab": "today", "date": "2026-02-07",
                                  "steps": [{"click": "#tasks li.item .hit"}], "scroll": "end", "expect": {"see": ".tabbar"}}])
        with self.assertRaises(SystemExit):
            self.plan(pages="today+fuel")

    def test_a_recipe_run_writes_each_recipes_own_files_and_missing_takes_nothing_twice(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            known = {r["id"]: r for r in minimal()["recipes"]}
            there = root / known["today-boxes"]["pictures"]["dark"]
            there.parent.mkdir(parents=True)
            there.write_bytes(b"png")
            jobs, _, out = self.plan(known, root, recipes="missing")
            self.assertIsNone(out)
            # today-boxes has a date of its own, so its dark picture, which is there, is left alone.
            self.assertEqual([(i, t, p.relative_to(root).as_posix()) for i, t, p in jobs], [
                ("today", "dark", "docs/design/reference/s1-today/v254-today-dark.png"),
                ("today-boxes", "light", "docs/design/reference/s1-today/v254-boxes-light.png")])
            jobs, _, out = self.plan(known, root, recipes="all", out="check", themes="dark")
            self.assertEqual([p.relative_to(out).as_posix() for _, _, p in jobs],
                             ["s1-today/v254-today-dark.png", "s1-today/v254-boxes-dark.png"])
            with self.assertRaises(SystemExit):
                self.plan(known, root, recipes="today,nowhere")


if __name__ == "__main__":
    unittest.main()
