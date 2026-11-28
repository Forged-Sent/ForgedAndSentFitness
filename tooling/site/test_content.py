"""Site fixture tests: stdlib only, portable across all three runner OSes."""
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from content import allowed, links, live_page, plugin_views, prepare
from build import audit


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
        self.assertIn("ci-gate: FAILURE", page)
        self.assertIn("&lt;b&gt;", page)

    def test_plugin_fallbacks_are_real_data(self):
        note = "---\nstatus: active\nowner: Ada\nnext_action: Read\nupdated: 2026-11-28\n---\n- [ ] Check it\n"
        result = plugin_views("```dataview\nquery\n```\n```tasks\nquery\n```", "knowledge/RESUME.md",
                              {"knowledge/handoffs/task.md": note})
        self.assertIn("Ada", result)
        self.assertIn("Check it", result)
        self.assertNotIn("```", result)
        with self.assertRaisesRegex(ValueError, "unknown.md"):
            plugin_views("```tasks\nquery\n```", "unknown.md", {})

    def test_prepare_does_not_change_sources_or_copy_code(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "docs/knowledge/archive").mkdir(parents=True)
            (root / "docs/HOME.md").write_text("# Home\n![[LIVE]]", encoding="utf-8")
            (root / "docs/knowledge/archive/old.md").write_text("excluded")
            (root / "docs/unsafe.js").write_text("executable")
            prepare(root, root / "content", {"generated_at": "now", "pull_requests": []})
            self.assertTrue((root / "content/index.md").exists())
            self.assertFalse((root / "content/unsafe.js").exists())
            self.assertFalse((root / "content/knowledge/archive").exists())
            self.assertEqual((root / "docs/HOME.md").read_text(), "# Home\n![[LIVE]]")

    def test_audit_checks_subpath_files_and_anchors(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "index.html").write_text('<a href="./other#good">ok</a><a href="/bad">bad</a>')
            (root / "other.html").write_text('<h1 id="good">Yes</h1><a href="./missing">bad</a>')
            result = audit(root)
            self.assertEqual(result["html_pages"], 2)
            self.assertEqual(len(result["broken_internal_links"]), 2)


if __name__ == "__main__":
    unittest.main()
