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
