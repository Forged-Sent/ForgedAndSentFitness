"""The tolerant record reader. Stdlib only."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import records

ROOT = Path(__file__).resolve().parents[2]
RECORD = """---
kind: decision
decision_id: 2026-12-01-example
title: "Which one: this or that?"
status: open
decided_on:
decided_by: maintainer
recorded_from: a test
affects: FNS-005, FNS-004
supersedes: none
---

## Question

Some words first.

- **A.** The first thing. Claude's pick.
- **B.** The [second](https://example.invalid) `thing`.
- **B.** A repeated letter is ignored.
- not an option

## Answer

Not answered yet.

## Consequences

None yet.

## Source

A test.
"""


class RecordTests(unittest.TestCase):
    def test_reads_fields_options_and_the_recommended_one(self):
        record = records.read(RECORD, "docs/decisions/2026-12-01-example.md")
        self.assertEqual(record["id"], "2026-12-01-example")
        self.assertEqual(record["title"], "Which one: this or that?")
        self.assertEqual(record["affects"], ["FNS-005", "FNS-004"])
        self.assertEqual(record["answer"], "")
        self.assertEqual([(o["key"], o["text"], o["recommended"]) for o in record["options"]],
                         [("A", "The first thing.", True), ("B", "The second thing.", False)])
        self.assertEqual((record["updated"], record["practice"], record["option"], record["atlasItem"]), ([], False, "", ""))

    def test_the_question_keeps_its_prose_apart_from_its_lettered_lines(self):
        record = records.read(RECORD.replace("Some words first.", "Some words first,\nover two lines.\n\nA [second](x.md) `paragraph`."),
                              "x.md")
        self.assertEqual(record["context"], ["Some words first, over two lines.", "A second paragraph.", "- not an option"])
        self.assertEqual(records.context(""), [])
        self.assertEqual(records.context("- **A.** Only options.\n- **B.** Here."), [])

    def test_optional_fields_are_read_when_present(self):
        text = RECORD.replace("supersedes: none\n", "supersedes: none\noption: B\nproposed_by: someone\nanswer_number: 12\n"
                              "updated: FNS-005, docs/knowledge/WORK.md\npractice: yes\natlas_item: c-fuel\n")
        record = records.read(text, "x.md")
        self.assertEqual((record["option"], record["proposedBy"], record["answerNumber"]), ("B", "someone", "12"))
        self.assertEqual(record["updated"], ["FNS-005", "docs/knowledge/WORK.md"])
        self.assertTrue(record["practice"])
        self.assertEqual(record["atlasItem"], "c-fuel")

    def test_never_raises_on_what_is_not_a_record(self):
        for text in ("", "# A page", "---\nkind: note\n---\n", "---\nkind: decision\n", "---\nkind: decision\nstatus: open\n---\n"):
            with self.subTest(text=text):
                result = records.read(text, "x.md")
                self.assertTrue(result is None or result["options"] == [])

    def test_windows_line_endings_read_the_same(self):
        self.assertEqual(records.read(RECORD.replace("\n", "\r\n"), "x.md"), records.read(RECORD, "x.md"))

    def test_every_record_in_this_repository_reads(self):
        found = sorted((ROOT / "docs/decisions").glob("2*.md"))
        self.assertTrue(found)
        for path in found:
            with self.subTest(path=path.name):
                record = records.read(path.read_text(encoding="utf-8"), path.name)
                self.assertEqual(record["id"], path.stem)
                self.assertIn(record["status"], {"open", "decided", "superseded"})


if __name__ == "__main__":
    unittest.main()
