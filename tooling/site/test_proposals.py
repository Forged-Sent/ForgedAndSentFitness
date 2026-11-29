from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import collect
from proposals import prepare_proposals, proposal_links
from content import RESUME_QUERIES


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
            text = (Path(folder) / "proposed/index.md").read_text(encoding="utf-8")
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
            text = (Path(folder) / "proposed/pr-100/new.md").read_text(encoding="utf-8")
            self.assertIn("  <br>Next: Do it", text)
            self.assertNotIn("%% kanban:settings", text)

    def test_added_and_modified_images_use_pinned_raw_content(self):
        result = proposal_links('![New](images/new.png "Caption") ![Existing](images/old.png) [Source](images/new.png)',
                                "docs/new.md", 100, set(), {"images/old.png"}, "a" * 40)
        base = "https://raw.githubusercontent.com/Forged-Sent/ForgedAndSentFitness/" + "a" * 40
        self.assertIn(f'![New]({base}/docs/images/new.png "Caption")', result)
        self.assertIn(f'![Existing]({base}/docs/images/old.png)', result)
        self.assertIn("[Source](https://github.com/Forged-Sent/ForgedAndSentFitness/blob/", result)

    def test_resume_overlays_unchanged_modified_removed_and_renamed_handoffs(self):
        pr = pull()
        note = "---\nstatus: active\nowner: Ada\n---\n# Task\n- [ ] Check it\n"
        pr["documents"] = {"docs/knowledge/RESUME.md": "# Resume\n" + "\n".join(
            f"```{language}\n{query}\n```" for language, query in RESUME_QUERIES.items()),
            "docs/knowledge/handoffs/edited.md": note.replace("Ada", "Changed owner"),
            "docs/knowledge/handoffs/renamed.md": note}
        pr["changed_docs"] = [{"path": p, "status": "modified"} for p in pr["documents"]]
        pr["changed_docs"] += [{"path": "docs/knowledge/handoffs/removed.md", "status": "removed"},
                               {"path": "docs/knowledge/handoffs/renamed.md", "status": "renamed",
                                "previous_filename": "docs/knowledge/handoffs/old.md"}]
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "knowledge/handoffs").mkdir(parents=True)
            for name in ("untouched", "removed", "old", "edited"):
                (root / f"knowledge/handoffs/{name}.md").write_text(note, encoding="utf-8")
            prepare_proposals(root, {"pull_requests": [pr]})
            text = (root / "proposed/pr-100/knowledge/RESUME.md").read_text(encoding="utf-8")
            self.assertIn("untouched.md", text)
            self.assertIn("Changed owner", text)
            self.assertIn("renamed.md", text)
            self.assertIn("Check it", text)
            self.assertNotIn("removed.md", text)
            self.assertNotIn("old.md", text)
            self.assertNotIn("No active task notes", text)

    def test_fork_content_is_never_requested(self):
        pr = pull()
        pr["isCrossRepository"] = True
        with patch.object(collect, "gh", return_value=[pr]) as gh:
            collect.collect()
            self.assertEqual(gh.call_count, 1)


if __name__ == "__main__":
    unittest.main()
