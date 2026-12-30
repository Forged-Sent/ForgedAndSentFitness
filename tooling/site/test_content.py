"""Site fixture tests: stdlib only, portable across all three runner OSes."""
import json
import html
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from content import RESUME_QUERIES, allowed, cell, links, live_page, plugin_views, prepare
from build import audit, portable_fonts


class ContentTests(unittest.TestCase):
    def test_code_map_is_built_from_source_not_the_vault(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / "docs/architecture").mkdir(parents=True)
            (root / "mobile/lib").mkdir(parents=True)
            (root / "docs/HOME.md").write_text("# Home", encoding="utf-8")
            (root / "docs/architecture/CODE-MAP.md").write_text("entry", encoding="utf-8")
            (root / "docs/architecture/FLUTTER-INVENTORY.md").write_text("old", encoding="utf-8")
            (root / "mobile/lib/main.dart").write_text("class RealApp {}", encoding="utf-8")
            prepare(root, root / "out", {"generated_at": "today", "pull_requests": []})
            result = root / "out/architecture"
            self.assertIn("class RealApp", (result / "CODE-MAP.md").read_text(encoding="utf-8"))
            self.assertFalse((result / "FLUTTER-INVENTORY.md").exists())

    def test_excluded_files(self):
        for path in ("knowledge/archive/old.md", "knowledge/handoffs/TEMPLATE.md", ".obsidian/config.json", "a/../escape.md"):
            self.assertFalse(allowed(path), path)
        self.assertTrue(allowed("features/example/requirements.md"))

    def test_relative_links_and_embeds(self):
        included = {"index.md", "knowledge/LIVE.md", "features/README.md"}
        self.assertEqual(links("![[LIVE]]", "index.md", included), "![[knowledge/LIVE]]")
        self.assertIn("](../index.md)", links("[Home](../HOME.md)", "knowledge/WORK.md", included))
        self.assertIn("/blob/main/README.md", links("[Root](../README.md)", "index.md", included))
        self.assertIn("/blob/main/docs/knowledge/archive/old.md", links(
            "[Old](archive/old.md)", "knowledge/WORK.md", included))

    def test_github_metadata_is_escaped(self):
        page = live_page({"generated_at": "today", "pull_requests": [{
            "number": 12, "title": "<script>alert(1)</script>|[x](javascript:x)",
            "author": {"login": "author"}, "labels": [{"name": "<b>"}],
            "statusCheckRollup": [{"name": "ci-gate", "conclusion": "FAILURE"}]}]})
        self.assertNotIn("<script>", page)
        self.assertIn("ci-gate: FAILURE", html.unescape(page).replace("\u2060", ""))
        self.assertIn("<b>", html.unescape(page))
        self.assertNotIn("%%", cell("a %% b"))
        self.assertNotIn("www.", cell("www.example.com"))

    def test_plugin_fallbacks_are_real_data(self):
        note = "---\nstatus: active\nowner: Ada\nnext_action: Read\nupdated: 2026-11-28\n---\n- [ ] Check it\n"
        queries = "\n".join(f"```{language}\n{query}\n```" for language, query in RESUME_QUERIES.items())
        result = plugin_views(queries, "knowledge/RESUME.md",
                              {"knowledge/handoffs/task.md": note})
        self.assertIn("Ada", result)
        self.assertIn("Check it", result)
        self.assertNotIn("```", result)
        with self.assertRaisesRegex(ValueError, "unknown.md"):
            plugin_views("```tasks\nquery\n```", "unknown.md", {})
        for query in ("```tasks\nquery\n```", "~~~dataviewjs\nquery\n~~~"):
            with self.assertRaisesRegex(ValueError, "unsupported"):
                plugin_views(query, "knowledge/RESUME.md", {})

    def test_prepare_does_not_change_sources_or_copy_code(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "docs/knowledge/archive").mkdir(parents=True)
            (root / "docs/HOME.md").write_text("# Home\n![[LIVE]]", encoding="utf-8")
            (root / "docs/knowledge/archive/old.md").write_text("excluded", encoding="utf-8")
            (root / "docs/unsafe.js").write_text("executable", encoding="utf-8")
            prepare(root, root / "content", {"generated_at": "now", "pull_requests": []})
            self.assertTrue((root / "content/index.md").exists())
            self.assertFalse((root / "content/unsafe.js").exists())
            self.assertFalse((root / "content/knowledge/archive").exists())
            self.assertEqual((root / "docs/HOME.md").read_text(encoding="utf-8"), "# Home\n![[LIVE]]")
            home = (root / "content/index.md").read_text(encoding="utf-8")
            self.assertNotIn("![[", home)
            self.assertIn("GitHub snapshot", home)
            self.assertIn("](decisions/index.md)", home)

    def test_prepare_makes_the_work_views_from_work(self):
        # Decision D1 of 2026-12-06: the board view and HOME's "Do this next" are
        # never committed; the site makes them from WORK.md at every build.
        work = ("# Work\n\n| Step | State | Next action |\n|---|---|---|\n"
                "| Ship it | **In progress** | Open [the prompt](../reviews/P1.md) |\n"
                "| Later thing | **Later** | — |\n")
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "docs/knowledge").mkdir(parents=True)
            (root / "docs/HOME.md").write_text("# Home\n\n## Do this next\n\n![[WORK-FOCUS]]\n\n![[LIVE]]\n",
                                               encoding="utf-8")
            (root / "docs/knowledge/WORK.md").write_text(work, encoding="utf-8")
            # Copies a workstation made: never published.
            (root / "docs/knowledge/WORK-BOARD-VIEW.md").write_text("an old board", encoding="utf-8")
            (root / "docs/knowledge/WORK-FOCUS.md").write_text("an old plan", encoding="utf-8")
            prepare(root, root / "content", {"generated_at": "now", "pull_requests": []})
            home = (root / "content/index.md").read_text(encoding="utf-8")
            self.assertNotIn("WORK-FOCUS", home)
            self.assertNotIn("an old plan", home)
            # Rebased from docs/knowledge to docs/; the fixture has no such page, so it leads to GitHub.
            self.assertIn("> **Open [the prompt](https://github.com/Forged-Sent/ForgedAndSentFitness/blob/main/docs/reviews/P1.md)**", home)
            self.assertIn("Board now: Next 0 · In progress 1 · Waiting 0 · Done 0 · Later 1.", home)
            board = (root / "content/knowledge/WORK-BOARD-VIEW.md").read_text(encoding="utf-8")
            self.assertIn("**Ship it**", board)
            self.assertNotIn("an old board", board)
            self.assertNotIn("kanban:settings", board)
            self.assertFalse((root / "content/knowledge/WORK-FOCUS.md").exists())

    def test_prepare_fills_only_the_live_embed(self):
        work = "| Step | State | Next action |\n|---|---|---|\n| A | **Next** | Go now |\n"
        home = ("# Home\n\n## Do this next\n\n![[WORK-FOCUS]]\n\n## How it works\n\n"
                "```text\n![[WORK-FOCUS]]\n```\n")
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "docs/knowledge").mkdir(parents=True)
            (root / "docs/HOME.md").write_text(home, encoding="utf-8")
            (root / "docs/knowledge/WORK.md").write_text(work, encoding="utf-8")
            prepare(root, root / "content", {"generated_at": "now", "pull_requests": []})
            staged = (root / "content/index.md").read_text(encoding="utf-8")
            self.assertEqual(staged.count("> **Go now**"), 1)
            self.assertIn("```text\n![[WORK-FOCUS]]\n```", staged)

    def test_prepare_stops_on_a_work_board_that_cannot_be_read(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "docs/knowledge").mkdir(parents=True)
            (root / "docs/HOME.md").write_text("# Home\n![[WORK-FOCUS]]\n", encoding="utf-8")
            (root / "docs/knowledge/WORK.md").write_text(
                "| Step | State | Next action |\n|---|---|---|\n| A | **Someday** | Go |\n", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "docs/knowledge/WORK.md: .*Someday"):
                prepare(root, root / "content", {"generated_at": "now", "pull_requests": []})

    def test_prepare_stops_when_home_does_not_show_the_focus_or_has_no_board_to_show(self):
        work = "| Step | State | Next action |\n|---|---|---|\n| A | **Next** | Go |\n"
        for name, home, has_work, message in (
                ("no embed", "# Home\n\n## Do this next\n\nNothing.\n", True, "must show"),
                ("embed in a comment", "# Home\n\n## Do this next\n\n<!-- ![[WORK-FOCUS]] -->\n", True, "must show"),
                ("no work board", "# Home\n\n## Do this next\n\n![[WORK-FOCUS]]\n", False, "WORK.md is missing")):
            with self.subTest(name), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                (root / "docs/knowledge").mkdir(parents=True)
                (root / "docs/HOME.md").write_text(home, encoding="utf-8")
                if has_work:
                    (root / "docs/knowledge/WORK.md").write_text(work, encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "docs/HOME.md: .*" + message):
                    prepare(root, root / "content", {"generated_at": "now", "pull_requests": []})

    def test_audit_checks_subpath_files_and_anchors(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "index.html").write_text('<a href="./other#good">ok</a><a href="/bad">bad</a>', encoding="utf-8")
            (root / "other.html").write_text('<h1 id="good">Yes</h1><a href="./missing">bad</a>', encoding="utf-8")
            result = audit(root)
            self.assertEqual(result["html_pages"], 2)
            self.assertEqual(len(result["broken_internal_links"]), 2)

    def test_fonts_use_local_assets_and_missing_css_urls_are_reported(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "index.html").write_text('<link href="./index.css" rel="stylesheet">', encoding="utf-8")
            css = root / "index.css"
            css.write_text('src:url(https://forged-sent.github.io/ForgedAndSentFitness/static/font.ttf)', encoding="utf-8")
            portable_fonts(root)
            self.assertIn("url(./static/font.ttf)", css.read_text(encoding="utf-8"))
            self.assertEqual(audit(root)["broken_internal_links"][0]["page"], "index.css")
            (root / "static").mkdir()
            (root / "static/font.ttf").write_bytes(b"fixture")
            self.assertEqual(audit(root)["broken_internal_links"], [])


if __name__ == "__main__":
    unittest.main()
