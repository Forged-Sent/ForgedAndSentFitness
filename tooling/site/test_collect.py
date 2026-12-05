from pathlib import Path
import json
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import collect
from content import RESUME_QUERIES
from proposals import prepare_proposals
from test_proposals import pull


def blob(text="# New"):
    return {"oid": "b" * 40, "byteSize": len(text.encode("utf-8")),
            "isBinary": False, "isTruncated": False, "text": text}


def response(blobs):
    return {"data": {"repository": {f"b{i}": value for i, value in enumerate(blobs)}}}


class CollectionTests(unittest.TestCase):
    def setUp(self):
        # Answers are read through their own client; these tests are about pull requests.
        answers = patch.object(collect, "collect_answers", return_value=[])
        answers.start()
        self.addCleanup(answers.stop)
        people = patch.object(collect, "collect_people", return_value={"states": {}})
        people.start()
        self.addCleanup(people.stop)

    def test_renames_out_of_published_docs_become_removals_without_blob_fetches(self):
        for target in ("docs/knowledge/archive/moved.md", "outside/moved.md", "docs/.hidden/moved.md",
                       "docs/knowledge/handoffs/TEMPLATE.md"):
            with self.subTest(target=target):
                file = {"filename": target, "previous_filename": "docs/old.md", "status": "renamed"}
                with patch.object(collect, "gh", side_effect=[[pull()], [[file]]]) as gh:
                    result = collect.collect()["pull_requests"][0]
                    self.assertEqual(result["changed_docs"], [{"path": "docs/old.md", "status": "removed"}])
                    self.assertEqual(result["documents"], {})
                    self.assertEqual(gh.call_count, 2)
        # A copy into an excluded directory leaves the original in place.
        file["status"] = "copied"
        with patch.object(collect, "gh", side_effect=[[pull()], [[file]]]):
            self.assertEqual(collect.collect()["pull_requests"][0]["changed_docs"], [])

    def test_collected_renames_remove_old_decision_and_handoff_from_proposal_overlay(self):
        record = json.loads(Path(__file__).with_name("fixtures.json").read_text(encoding="utf-8"))[1]["text"]
        resume = "# Resume\n" + "\n".join(f"```{language}\n{query}\n```" for language, query in RESUME_QUERIES.items())
        files = [
            {"filename": "docs/knowledge/archive/old.md", "previous_filename": "docs/decisions/old.md", "status": "renamed"},
            {"filename": "outside/old.md", "previous_filename": "docs/knowledge/handoffs/old.md", "status": "renamed"},
            {"filename": "docs/decisions/replacement.md", "status": "added", "sha": "b" * 40},
            {"filename": "docs/knowledge/RESUME.md", "status": "modified", "sha": "b" * 40},
        ]
        pr = pull()
        pr["changedFiles"] = len(files)
        with patch.object(collect, "gh", side_effect=[[pr], [files], response([blob(record), blob(resume)])]):
            snapshot = collect.collect()
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "decisions").mkdir()
            (root / "decisions/old.md").write_text(record, encoding="utf-8")
            (root / "knowledge/handoffs").mkdir(parents=True)
            for name in ("old", "untouched"):
                (root / f"knowledge/handoffs/{name}.md").write_text(
                    "---\nstatus: active\nowner: Ada\n---\n# Task\n- [ ] Work\n", encoding="utf-8")
            entries = prepare_proposals(root, snapshot)
            self.assertNotIn("proposal_error", snapshot["pull_requests"][0])
            self.assertEqual(len(entries), 2)  # Replacement no longer duplicates the removed ID.
            text = (root / "proposed/pr-100/knowledge/RESUME.md").read_text(encoding="utf-8")
            self.assertIn("untouched.md", text)
            self.assertNotIn("old.md", text)
            self.assertTrue((root / "decisions/old.md").is_file())  # Main is unchanged.

    def test_many_documents_use_bounded_pinned_batches(self):
        pr = pull()
        count = 61
        pr["changedFiles"] = count
        files = [{"filename": f"docs/file-{i}.md", "status": "added", "sha": "b" * 40} for i in range(count)]
        responses = [[pr], [files]] + [response([blob()] * min(collect.BLOB_BATCH_SIZE, count - start))
                                     for start in range(0, count, collect.BLOB_BATCH_SIZE)]
        with patch.object(collect, "gh", side_effect=responses) as gh:
            result = collect.collect()["pull_requests"][0]
            self.assertEqual(len(result["documents"]), count)
            self.assertEqual(gh.call_count, 5)  # list + paginated files + three text batches
            for call in gh.call_args_list[2:]:
                query = call.args[-1]
                self.assertIn('object(expression: "' + "a" * 40 + ':docs/file-', query)
                self.assertLessEqual(query.count("object(expression:"), collect.BLOB_BATCH_SIZE)

    def test_races_binary_truncated_oversized_and_missing_text_are_isolated(self):
        file = {"filename": "docs/new.md", "status": "added", "sha": "b" * 40}
        for change in ({"oid": "c" * 40}, {"isBinary": True}, {"isTruncated": True},
                       {"byteSize": collect.MAX_PAGE_BYTES + 1}, {"text": None}, {"byteSize": 0}):
            with self.subTest(change=change):
                invalid = blob() | change
                with patch.object(collect, "gh", side_effect=[[pull()], [[file]], response([invalid])]):
                    pr = collect.collect()["pull_requests"][0]
                    self.assertEqual(pr["documents"], {})
                    self.assertIn("docs/new.md", pr["proposal_error"])

    def test_incomplete_pr_does_not_block_other_prs(self):
        valid = pull(101)
        files = [[{"filename": "docs/new.md", "status": "added", "sha": "b" * 40}]]
        with patch.object(collect, "gh", side_effect=[[pull(), valid], [[]], files, response([blob()])]):
            invalid, valid = collect.collect()["pull_requests"]
            self.assertIn("incomplete", invalid["proposal_error"])
            self.assertEqual(valid["documents"], {"docs/new.md": "# New"})

    def test_request_errors_are_visible_but_do_not_echo_stderr(self):
        error = subprocess.CalledProcessError(1, ["gh", "private response"], stderr="sensitive")
        with patch.object(collect, "gh", side_effect=[[pull()], error]):
            pr = collect.collect()["pull_requests"][0]
            self.assertEqual(pr["proposal_error"], "GitHub document request failed")

    def test_failure_to_list_prs_still_fails_snapshot(self):
        with patch.object(collect, "gh", side_effect=subprocess.CalledProcessError(1, "gh")):
            with self.assertRaises(subprocess.CalledProcessError):
                collect.collect()


if __name__ == "__main__":
    unittest.main()
