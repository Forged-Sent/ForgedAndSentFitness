from pathlib import Path
import subprocess
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import collect
from test_proposals import pull


def blob(text="# New"):
    return {"oid": "b" * 40, "byteSize": len(text.encode("utf-8")),
            "isBinary": False, "isTruncated": False, "text": text}


def response(blobs):
    return {"data": {"repository": {f"b{i}": value for i, value in enumerate(blobs)}}}


class CollectionTests(unittest.TestCase):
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
