import base64
import copy
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import collect
from proposals import prepare_proposals, proposal_links


def pull(number=100):
    return {"number": number, "title": "Proposal <unsafe>", "author": {"login": "author"},
            "createdAt": "2026-11-28T00:00:00Z", "headRefOid": "a" * 40,
            "isCrossRepository": False, "headRepositoryOwner": {"login": "Forged-Sent"},
            "headRepository": {"name": "ForgedAndSentFitness"}, "changedFiles": 1,
            "changed_docs": [{"path": "docs/new.md", "status": "added"}],
            "documents": {"docs/new.md": "---\naliases: ../../index\ncssclasses: hidden\n---\n# New\nBody"}}


class ProposalTests(unittest.TestCase):
    def test_forks_and_missing_origin_are_excluded(self):
        for modify in ({"isCrossRepository": True}, {"headRepository": None},
                       {"headRepositoryOwner": {"login": "someone"}}):
            pr = pull()
            pr.update(modify)
            self.assertFalse(collect.same_repository(pr))
            with tempfile.TemporaryDirectory() as folder:
                self.assertEqual(prepare_proposals(Path(folder), {"pull_requests": [pr]}), [])

    def test_paths_cannot_escape_docs(self):
        for path in ("docs/../tooling/x.md", "docs/.obsidian/x.md", "/docs/x.md", "docs/C:/x.md",
                     "docs/a\\x.md", "docs/knowledge/archive/x.md", "docs/knowledge/handoffs/TEMPLATE.md"):
            self.assertFalse(collect.doc_path(path), path)

    def test_frontmatter_is_displayed_only_as_code(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            entries = prepare_proposals(root, {"pull_requests": [pull()]})
            text = (root / "proposed/pr-100/new.md").read_text(encoding="utf-8")
            self.assertEqual(text.split("---")[1].strip(), 'title: "New"')
            self.assertIn("    aliases: ../../index", text)
            self.assertEqual(entries[0]["text"], pull()["documents"]["docs/new.md"])
            self.assertFalse((root / "index.md").exists())

    def test_newest_first(self):
        with tempfile.TemporaryDirectory() as folder:
            prepare_proposals(Path(folder), {"pull_requests": [pull(99), pull(100)]})
            text = (Path(folder) / "proposed/index.md").read_text()
            self.assertLess(text.index("#100"), text.index("#99"))

    def test_changed_links_stay_in_namespace_other_links_use_main(self):
        text = "[Next](next.md) [Main](../../architecture/SYSTEM.md) ![[next]]"
        result = proposal_links(text, "docs/features/new/requirements.md", 100,
                                {"docs/features/new/next.md"}, {"architecture/SYSTEM.md"}, "a" * 40)
        self.assertIn("](next.md)", result)
        self.assertIn("](../../../../architecture/SYSTEM.md)", result)
        self.assertNotIn("![[", result)
        anchored = proposal_links("[Next](next.md#target)", "docs/requirements.md", 100,
                                  {"docs/next.md"}, set(), "a" * 40)
        self.assertIn("next.md#user-content-target", anchored)

    def test_proposed_kanban_retains_plain_list_fallback(self):
        pr = pull()
        pr["documents"] = {"docs/new.md": "---\nkanban-plugin: board\n---\n# Board\n- [ ] Task\n\tNext: Do it\n%% kanban:settings\n{}\n%%"}
        with tempfile.TemporaryDirectory() as folder:
            prepare_proposals(Path(folder), {"pull_requests": [pr]})
            text = (Path(folder) / "proposed/pr-100/new.md").read_text()
            self.assertIn("  <br>Next: Do it", text)
            self.assertNotIn("%% kanban:settings", text)

    def test_collector_pins_content_and_rejects_races(self):
        pr = pull()
        file = {"filename": "docs/new.md", "status": "added", "sha": "b" * 40}
        blob = {"type": "file", "encoding": "base64", "sha": "b" * 40, "size": 5,
                "content": base64.b64encode(b"# New").decode()}
        with patch.object(collect, "gh", side_effect=[[pr], [[file]], blob]) as gh:
            result = collect.collect()
            self.assertEqual(result["pull_requests"][0]["documents"], {"docs/new.md": "# New"})
            self.assertIn("ref=" + "a" * 40, gh.call_args.args[1])
        blob["sha"] = "c" * 40
        with patch.object(collect, "gh", side_effect=[[pull()], [[file]], blob]):
            with self.assertRaisesRegex(ValueError, "changed during collection"):
                collect.collect()

    def test_fork_content_is_never_requested(self):
        pr = pull()
        pr["isCrossRepository"] = True
        with patch.object(collect, "gh", return_value=[pr]) as gh:
            collect.collect()
            self.assertEqual(gh.call_count, 1)

    def test_incomplete_file_lists_fail(self):
        with patch.object(collect, "gh", side_effect=[[pull()], [[]]]):
            with self.assertRaisesRegex(ValueError, "incomplete"):
                collect.collect()


if __name__ == "__main__":
    unittest.main()
