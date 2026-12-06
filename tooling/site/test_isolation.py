import html
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build import audit, exclude_proposals, reset_generated, stage_content
from test_proposals import pull


class IsolationTests(unittest.TestCase):
    def test_invalid_proposals_leave_main_valid_proposals_and_explicit_errors(self):
        for name, text, error in (
                ("docs/new.md", "---\n# Thematic break\n", "frontmatter"),
                ("docs/decisions/broken.md", "# Not a record\n", "kind"),
                ("docs/new.md", "```dataview\nunknown query\n```", "unsupported dataview")):
            with self.subTest(error=error), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                (root / "docs").mkdir()
                (root / "docs/HOME.md").write_text("# Home\n![[LIVE]]\n", encoding="utf-8")
                invalid = pull(101)
                invalid["title"] = "# Résumé metadata [test]"
                invalid["documents"] = {"docs/first.md": "# Partial page\n", name: text}
                invalid["changed_docs"] = [{"path": p, "status": "added"} for p in invalid["documents"]]
                data = {"generated_at": "now", "pull_requests": [pull(), invalid]}
                content = root / "content"
                result = stage_content(root, content, data)
                self.assertEqual(result["proposed_pages"], 1)
                self.assertIn(error, result["proposal_errors"]["101"])
                self.assertTrue((content / "proposed/pr-100/new.md").is_file())
                self.assertFalse((content / "proposed/pr-101").exists())
                for page in ("index.md", "knowledge/LIVE.md", "proposed/index.md"):
                    body = html.unescape((content / page).read_text(encoding="utf-8")).replace("\u2060", "")
                    self.assertIn("Preview unavailable", body)
                    self.assertIn(error, body)
                    self.assertIn("101", body)

    def test_bad_main_decision_still_stops_publication(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "docs/decisions").mkdir(parents=True)
            (root / "docs/HOME.md").write_text("# Home\n", encoding="utf-8")
            (root / "docs/decisions/broken.md").write_text("# Bad record\n", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "decisions/broken.md: kind"):
                stage_content(root, root / "content", {"generated_at": "now", "pull_requests": [pull()]})

    def test_rendered_anchor_error_excludes_only_its_pr_and_restages_indexes(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "docs").mkdir()
            (root / "docs/HOME.md").write_text("# Home\n![[LIVE]]\n", encoding="utf-8")
            data = {"generated_at": "now", "pull_requests": [pull(100), pull(101)]}
            content, output = root / "content", root / "public"
            stage_content(root, content, data)
            (output / "proposed/pr-101").mkdir(parents=True)
            (output / "index.html").write_text('<h1 id="home">Home</h1>', encoding="utf-8")
            (output / "proposed/pr-101/new.html").write_text('<a href="../../index#missing">Bad</a>', encoding="utf-8")
            self.assertTrue(exclude_proposals(data, audit(output)["broken_internal_links"]))
            reset_generated(content, root)
            stage_content(root, content, data)
            self.assertTrue((content / "proposed/pr-100/new.md").exists())
            self.assertFalse((content / "proposed/pr-101").exists())
            self.assertIn("missing anchor", (content / "knowledge/LIVE.md").read_text(encoding="utf-8"))
            self.assertFalse(exclude_proposals(data, [{"page": "index.html", "link": "bad", "reason": "missing file"}]))

    def test_controls_are_rejected_and_unicode_titles_use_ascii_frontmatter(self):
        from proposals import prepare_proposals
        for code in (0, 0x7f, 0x80, 0x9f):
            with self.subTest(code=code), tempfile.TemporaryDirectory() as folder:
                pr = pull()
                pr["documents"] = {"docs/new.md": "# Heading " + chr(code) + "\n"}
                entries = prepare_proposals(Path(folder), {"pull_requests": [pr]})
                self.assertEqual(entries, [])
                self.assertIn(f"U+{code:04X}", pr["proposal_error"])
                self.assertFalse((Path(folder) / "proposed/pr-100").exists())
        with tempfile.TemporaryDirectory() as folder:
            pr = pull()
            pr["documents"] = {"docs/new.md": "# Résumé 日本語\n"}
            prepare_proposals(Path(folder), {"pull_requests": [pr]})
            text = (Path(folder) / "proposed/pr-100/new.md").read_text(encoding="utf-8")
            self.assertTrue(text.split("---")[1].isascii())
            self.assertIn("# Résumé 日本語", text)

    def test_main_cannot_occupy_generated_namespaces(self):
        for name in ("proposed/index.md", "proposed/pr-5/new.md", "atlas/index.md", "proposed.md", "atlas.md", "index.md",
                     "Proposed/index.md", "ATLAS.md", "Index.md", "decisions/INDEX.md",
                     "prototype/index.md", "prototype/app.html", "prototype.md", "Prototype/notes.md"):
            with self.subTest(name=name), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                page = root / "docs" / name
                page.parent.mkdir(parents=True)
                page.write_text("# Collision\n", encoding="utf-8")
                (root / "docs/HOME.md").write_text("# Home\n", encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "reserved for generated"):
                    stage_content(root, root / "content", {"generated_at": "now", "pull_requests": []})

    def test_nonportable_proposal_filenames_are_rejected_before_writing(self):
        from proposals import prepare_proposals
        for name in ('why?.md', 'a*b.md', 'a<b.md', 'a>b.md', 'a"b.md', 'a|b.md', 'CON.md', 'aux/new.md',
                     'space /new.md', 'trailing./new.md', 'nul.txt.md', 'com1.md'):
            with self.subTest(name=name), tempfile.TemporaryDirectory() as folder:
                pr = pull()
                pr["documents"] = {"docs/first.md": "# First", "docs/" + name: "# Invalid"}
                pr["changed_docs"] = [{"path": p, "status": "added"} for p in pr["documents"]]
                self.assertEqual(prepare_proposals(Path(folder), {"pull_requests": [pr]}), [])
                self.assertIn("not portable", pr["proposal_error"])
                self.assertFalse((Path(folder) / "proposed/pr-100").exists())

    def test_colon_paths_are_excluded_by_collection_and_staging(self):
        from collect import doc_path
        from proposals import prepare_proposals
        pr = pull()
        pr["documents"] = {"docs/a:b.md": "# Invalid"}
        pr["changed_docs"] = [{"path": "docs/a:b.md", "status": "added"}]
        self.assertFalse(doc_path("docs/a:b.md"))
        with tempfile.TemporaryDirectory() as folder:
            self.assertEqual(prepare_proposals(Path(folder), {"pull_requests": [pr]}), [])
            self.assertFalse((Path(folder) / "proposed/pr-100").exists())

    def test_case_and_file_directory_collisions_omit_the_whole_pr(self):
        from proposals import prepare_proposals
        for first, second in (("New.md", "new.md"), ("Folder/one.md", "folder/two.md"),
                              ("new.md", "new.md/child.md")):
            with self.subTest(paths=(first, second)), tempfile.TemporaryDirectory() as folder:
                pr = pull()
                pr["documents"] = {"docs/AAA.md": "# Would be partial", "docs/" + first: "# One", "docs/" + second: "# Two"}
                pr["changed_docs"] = [{"path": p, "status": "added"} for p in pr["documents"]]
                self.assertEqual(prepare_proposals(Path(folder), {"pull_requests": [pr]}), [])
                self.assertIn("not portable: collides with", pr["proposal_error"])
                self.assertFalse((Path(folder) / "proposed/pr-100").exists())
        with tempfile.TemporaryDirectory() as folder:
            pr = pull()
            pr["documents"] = {"docs/folder/one.md": "# One", "docs/folder/two.md": "# Two"}
            pr["changed_docs"] = [{"path": p, "status": "added"} for p in pr["documents"]]
            self.assertEqual(len(prepare_proposals(Path(folder), {"pull_requests": [pr]})), 2)

    def test_staged_titles_are_escaped_in_every_metadata_view_including_forks(self):
        fork = pull(101)
        fork.update(isCrossRepository=True,
                    title="FORK [x](javascript:x) <img onerror=x> | ![[LIVE]] https://evil.example/x www.evil.example")
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "docs").mkdir()
            (root / "docs/HOME.md").write_text("# Home\n![[LIVE]]\n", encoding="utf-8")
            content = root / "content"
            stage_content(root, content, {"generated_at": "now", "pull_requests": [pull(), fork]})
            for name in ("index.md", "knowledge/LIVE.md", "proposed/index.md"):
                with self.subTest(page=name):
                    text = (content / name).read_text(encoding="utf-8")
                    self.assertNotIn("<unsafe>", text)
                    self.assertIn("&#60;unsafe&#62;", text)
                    for active in ("<img", "[x](javascript:x)", "![[LIVE]]", "| ![[", "https://evil", "www.evil"):
                        self.assertNotIn(active, text)
                    if name == "proposed/index.md":
                        self.assertNotIn("FORK", text)
                    else:
                        visible = html.unescape(text).replace("\u2060", "")
                        self.assertIn(fork["title"], visible)
                        self.assertIn("&#124;", text)
            self.assertFalse((content / "proposed/pr-101").exists())


if __name__ == "__main__":
    unittest.main()
