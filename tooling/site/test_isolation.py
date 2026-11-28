import html
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build import audit, exclude_broken_proposals, reset_generated, stage_content
from test_proposals import pull


class IsolationTests(unittest.TestCase):
    def test_invalid_proposals_leave_main_valid_proposals_and_explicit_errors(self):
        for name, text, error in (
                ("docs/new.md", "---\n# Thematic break\n", "frontmatter"),
                ("docs/decisions/README.md", "# Not a record\n", "kind"),
                ("docs/new.md", "```dataview\nunknown query\n```", "unsupported dataview")):
            with self.subTest(error=error), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                (root / "docs").mkdir()
                (root / "docs/HOME.md").write_text("# Home\n![[LIVE]]\n")
                invalid = pull(101)
                invalid["documents"] = {"docs/first.md": "# Partial page\n", name: text}
                data = {"generated_at": "now", "pull_requests": [pull(), invalid]}
                content = root / "content"
                result = stage_content(root, content, data)
                self.assertEqual(result["proposed_pages"], 1)
                self.assertIn(error, result["proposal_errors"]["101"])
                self.assertTrue((content / "proposed/pr-100/new.md").is_file())
                self.assertFalse((content / "proposed/pr-101").exists())
                for page in ("index.md", "knowledge/LIVE.md", "proposed/index.md"):
                    body = html.unescape((content / page).read_text()).replace("\u2060", "")
                    self.assertIn("Preview unavailable", body)
                    self.assertIn(error, body)
                    self.assertIn("101", body)

    def test_bad_main_decision_still_stops_publication(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "docs/decisions").mkdir(parents=True)
            (root / "docs/HOME.md").write_text("# Home\n")
            (root / "docs/decisions/broken.md").write_text("# Bad record\n")
            with self.assertRaisesRegex(ValueError, "decisions/broken.md: kind"):
                stage_content(root, root / "content", {"generated_at": "now", "pull_requests": [pull()]})

    def test_rendered_anchor_error_excludes_only_its_pr_and_restages_indexes(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "docs").mkdir()
            (root / "docs/HOME.md").write_text("# Home\n![[LIVE]]\n")
            data = {"generated_at": "now", "pull_requests": [pull(100), pull(101)]}
            content, output = root / "content", root / "public"
            stage_content(root, content, data)
            (output / "proposed/pr-101").mkdir(parents=True)
            (output / "index.html").write_text('<h1 id="home">Home</h1>')
            (output / "proposed/pr-101/new.html").write_text('<a href="../../index#missing">Bad</a>')
            self.assertTrue(exclude_broken_proposals(data, audit(output)["broken_internal_links"]))
            reset_generated(content, root)
            stage_content(root, content, data)
            self.assertTrue((content / "proposed/pr-100/new.md").exists())
            self.assertFalse((content / "proposed/pr-101").exists())
            self.assertIn("missing anchor", (content / "knowledge/LIVE.md").read_text(encoding="utf-8"))
            self.assertFalse(exclude_broken_proposals(data, [{"page": "index.html", "link": "bad", "reason": "missing file"}]))


if __name__ == "__main__":
    unittest.main()
