"""A question written into a contract or a prompt without an open record beside it is reported."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import unrecorded

OPEN = "2026-12-05-what-is-kept"
RECORD = f"""---
kind: decision
decision_id: {OPEN}
title: What is kept?
status: open
decided_on:
decided_by: maintainer
recorded_from: test
affects: FNS-010
supersedes: none
---

## Question
Q
## Answer
## Consequences
## Source
"""
BEFORE = "# Contract\n\nOld line. **BLOCKED** on the maintainer (record `2026-01-01-old`).\n"


class AddedTests(unittest.TestCase):
    def test_a_new_marker_with_no_open_record_beside_it_is_reported(self):
        after = BEFORE + "\nA new rule. **BLOCKED** until he says.\n\n- Your call: the colour of the box.\n"
        found = unrecorded.added(BEFORE, after, {OPEN})
        self.assertEqual([entry["line"] for entry in found], [5, 7])

    def test_a_marker_that_names_an_open_record_in_its_paragraph_row_or_item_is_not(self):
        after = (BEFORE + f"\nA new rule. **BLOCKED**:\nthe open record is `{OPEN}`.\n"
                 f"\n| Kept | **BLOCKED** | [{OPEN}](../../decisions/{OPEN}.md) |\n"
                 f"\n- Your call, recorded as {OPEN}\n  in the decisions folder.\n")
        self.assertEqual(unrecorded.added(BEFORE, after, {OPEN}), [])

    def test_a_record_that_is_not_open_does_not_count(self):
        after = BEFORE + "\nNew. BLOCKED, see `2026-11-28-decided-one`.\n"
        found = unrecorded.added(BEFORE, after, {OPEN})
        self.assertEqual(found[0]["named"], ["2026-11-28-decided-one"])

    def test_a_line_already_there_is_not_reported_and_neither_is_an_example_in_a_fence(self):
        after = BEFORE + "\n```text\nMark every item BLOCKED.\n```\n"
        self.assertEqual(unrecorded.added(BEFORE, after, set()), [])
        # A row in another table does not borrow the record of the row beside it.
        self.assertEqual(len(unrecorded.added("", f"| a | BLOCKED |\n| b | {OPEN} |\n", {OPEN})), 1)

    def test_only_contracts_and_prompts_are_watched(self):
        self.assertTrue(unrecorded.watched("docs/features/fuel/requirements.md"))
        self.assertTrue(unrecorded.watched("docs/reviews/2026-11-10-prototype-to-flutter/prompts/P15-next-app-screen-task.md"))
        for path in ("docs/features/TEMPLATE-HIGH-RISK.md", "docs/features/README.md", "docs/knowledge/WORK.md",
                     "docs/decisions/README.md", "docs/features/fuel/TEMPLATE.md", "README.md"):
            self.assertFalse(unrecorded.watched(path), path)


class PullRequestTests(unittest.TestCase):
    def test_a_record_the_pull_request_adds_counts_and_the_base_is_this_checkout(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "docs/features/fuel").mkdir(parents=True)
            (root / "docs/decisions").mkdir(parents=True)
            (root / "docs/features/fuel/requirements.md").write_text(BEFORE, encoding="utf-8")
            documents = {"docs/features/fuel/requirements.md": BEFORE + f"\nNew. BLOCKED on `{OPEN}`.\n\nAlso BLOCKED.\n"}
            found = unrecorded.for_pull_request(root, documents)
            self.assertEqual([entry["line"] for entry in found], [5, 7])
            documents[f"docs/decisions/{OPEN}.md"] = RECORD
            found = unrecorded.for_pull_request(root, documents)
            self.assertEqual([(entry["path"], entry["line"]) for entry in found], [("docs/features/fuel/requirements.md", 7)])


if __name__ == "__main__":
    unittest.main()
