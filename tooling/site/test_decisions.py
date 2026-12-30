import copy
import html
import json
import re
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from decisions import FIELDS, load_records, parse_record, render, write_register

FIXTURES = Path(__file__).with_name("fixtures.json")


class DecisionTests(unittest.TestCase):
    def setUp(self):
        self.fixtures = json.loads(FIXTURES.read_text(encoding="utf-8"))
        self.text = self.fixtures[1]["text"]

    def test_repository_rejects_misnamed_or_dangling_records(self):
        from decisions import validate_repository
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "decisions").mkdir()
            path = root / "decisions/wrong-name.md"
            path.write_text(self.text, encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "expected filename"):
                validate_repository(root)
            path = path.rename(root / self.fixtures[1]["path"])
            path.write_text(self.text.replace("supersedes: none", "supersedes: 2026-11-10-missing"), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "invalid supersedes target"):
                validate_repository(root)

    def test_four_tables_and_proposal_separation(self):
        records = [parse_record(f["text"], f["path"], f.get("proposal")) for f in self.fixtures]
        page = render(records)
        self.assertIn("## Needs your answer", page)
        self.assertIn("## Decided", page)
        self.assertIn("## Superseded", page)
        self.assertIn("## Proposed, waiting for your merge", page)
        main, proposed = page.split("## Proposed, waiting for your merge")
        self.assertNotIn("Unmerged fixture", main)
        self.assertIn("Unmerged fixture", proposed)
        self.assertIn("FNS-005, FNS-006", page)
        self.assertIn("../proposed/pr-999/decisions/", proposed)

    def test_decided_newest_first(self):
        newer = parse_record(self.text, "decisions/new.md")
        older = parse_record(self.text.replace("decided_on: 2026-11-28", "decided_on: 2026-11-27").replace("title: Workout logs", "title: Older workout logs"), "decisions/old.md")
        page = render([older, newer])
        self.assertLess(page.index("](../decisions/new.md)"), page.index("](../decisions/old.md)"))

    def test_no_directory_is_a_valid_empty_register(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            write_register(root / "docs", root / "output", [])
            page = (root / "output/decisions/index.md").read_text(encoding="utf-8")
            self.assertIn("There are no records yet", page)
            self.assertEqual(page.count("| Decision | Affects"), 4)
            self.assertFalse((root / "docs/decisions").exists())

    def test_missing_fields_identify_file_and_field(self):
        for field in FIELDS:
            with self.subTest(field=field):
                lines = [line for line in self.text.splitlines() if not line.startswith(field + ":")]
                with self.assertRaisesRegex(ValueError, "broken.md: " + field):
                    parse_record("\n".join(lines) + "\n", "broken.md")

    def test_invalid_values_and_sections(self):
        for before, after, field in [
            ("status: decided", "status: approved", "status"),
            ("status: decided", "status: open", "decided_on"),
            ("decided_on: 2026-11-28", "decided_on: 2026-02-30", "decided_on"),
            ("decided_on: 2026-11-28", "decided_on:", "decided_on"),
            ("affects: FNS-005, FNS-006", "affects: FNS-005,", "affects"),
            ("affects: FNS-005, FNS-006", "affects: [FNS-005]", "affects"),
            ("## Question", "## Other", "Question"),
            ("title: Workout logs sync in S4a", "title: one\ntitle: two", "title"),
            ("decision_id: 2026-11-28", "decision_id: 2026-99-99", "decision_id"),
        ]:
            with self.subTest(field=field, after=after):
                self.assertIn(before, self.text)
                with self.assertRaisesRegex(ValueError, "bad.md: " + field):
                    parse_record(self.text.replace(before, after), "bad.md")

    def test_a_heading_inside_a_fenced_example_is_not_a_section(self):
        self.assertEqual(self.text.count("\n## Answer\n"), 1)
        for fence in ("```", "~~~", "````"):
            hidden = self.text.replace("\n## Answer\n", f"\n{fence}\n## Answer\n{fence}\n")
            with self.subTest(fence=fence), self.assertRaisesRegex(ValueError, "bad.md: Answer"):
                parse_record(hidden, "bad.md")
        # A fenced example beside the real heading changes nothing, and neither does a fence left open below it.
        parse_record(self.text.replace("\n## Answer\n", "\n```\n## Answer\n```\n\n## Answer\n"), "good.md")
        parse_record(self.text + "\n```\n## Not a section\n", "good.md")
        # A line that only looks like the start of a fence hides nothing below it.
        parse_record(self.text.replace("\n## Answer\n", "\n```not`a fence\n\n## Answer\n"), "good.md")
        with self.assertRaisesRegex(ValueError, "bad.md: Answer"):
            parse_record(self.text.replace("\n## Answer\n", "\n```text\n## Answer\n``` not the end\n"), "bad.md")

    def test_open_empty_date_and_quoted_scalars(self):
        text = self.text.replace("status: decided", "status: open").replace("decided_on: 2026-11-28", 'decided_on: ""')
        self.assertEqual(parse_record(text, "open.md").values["decided_on"], "")
        quoted = self.text.replace("title: Workout logs sync in S4a", "title: 'Title with ''quotes'''")
        self.assertEqual(parse_record(quoted, "quoted.md").values["title"], "Title with 'quotes'")

    def test_ambiguous_plain_yaml_scalars_identify_file_and_field(self):
        for value in ("Use X: the plan", "Use X:\tthe plan", "A # B", "A\t# B", "# comment",
                      "@home", "`literal", "%literal", "]literal", "}literal", ",literal",
                      "- item", "? key", ": value", "Ends with colon:"):
            for field in ("title", "recorded_from"):
                with self.subTest(value=value, field=field):
                    text = "\n".join(field + ": " + value if line.startswith(field + ":") else line
                                     for line in self.text.splitlines()) + "\n"
                    with self.assertRaisesRegex(ValueError, "bad.md: " + field + ": quote scalars"):
                        parse_record(text, "bad.md")

    def test_single_quoted_scalars_require_doubled_apostrophes(self):
        for value in ("'It's fine'", "'Unclosed", "'''", "'End' junk'"):
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, "bad.md: title: invalid quoted scalar"):
                parse_record(self.text.replace("title: Workout logs sync in S4a", "title: " + value), "bad.md")
        valid = self.text.replace("title: Workout logs sync in S4a", "title: 'It''s fine'")
        self.assertEqual(parse_record(valid, "good.md").values["title"], "It's fine")

    def test_quoted_yaml_punctuation_preserves_the_scalar_value(self):
        for value in ("Use X: the plan", "A # B", "@home", "`literal", "%literal", "A user's # choice"):
            for quoted in (json.dumps(value), "'" + value.replace("'", "''") + "'"):
                with self.subTest(quoted=quoted):
                    text = self.text.replace("title: Workout logs sync in S4a", "title: " + quoted)
                    self.assertEqual(parse_record(text, "quoted.md").values["title"], value)
        for value in ("https://example.invalid", "C# language"):
            text = self.text.replace("title: Workout logs sync in S4a", "title: " + value)
            self.assertEqual(parse_record(text, "plain.md").values["title"], value)

    def test_duplicate_ids_fail_within_source_but_pr_may_modify_main(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "decisions").mkdir()
            (root / "decisions/one.md").write_text(self.text, encoding="utf-8")
            proposal = {"path": "docs/decisions/one.md", "slug": "proposed/pr-1/decisions/one.md", "number": 1, "text": self.text}
            self.assertEqual(len(load_records(root, [proposal])), 2)
            moved = {**proposal, "path": "docs/decisions/moved.md", "slug": "proposed/pr-1/decisions/moved.md"}
            with self.assertRaisesRegex(ValueError, "moved.md: decision_id: duplicate"):
                load_records(root, [moved])
            moved["removed_paths"] = ["decisions/one.md"]
            self.assertEqual(len(load_records(root, [moved])), 2)
            (root / "decisions/two.md").write_text(self.text, encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "two.md: decision_id: duplicate"):
                load_records(root, [])

    def test_readme_and_template_at_the_top_are_not_records(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "decisions/nested").mkdir(parents=True)
            (root / "decisions/README.md").write_text("# Decision records\n", encoding="utf-8")
            (root / "decisions/TEMPLATE.md").write_text(self.text.replace("status: decided", "status: open"), encoding="utf-8")
            (root / "decisions/one.md").write_text(self.text, encoding="utf-8")
            proposals = [{"path": f"docs/decisions/{name}", "slug": f"proposed/pr-1/decisions/{name}",
                          "number": 1, "text": "# Not a record\n"} for name in ("README.md", "TEMPLATE.md")]
            records = load_records(root, proposals)
            self.assertEqual([r.path for r in records], ["decisions/one.md"])
            # Only those two names, and only at the top of the folder.
            (root / "decisions/nested/README.md").write_text("# Not a record\n", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "nested/README.md: kind"):
                load_records(root, [])

    def test_malformed_proposal_fails(self):
        with tempfile.TemporaryDirectory() as folder:
            proposal = {"path": "docs/decisions/bad.md", "slug": "proposed/pr-1/decisions/bad.md", "number": 1, "text": "not a record"}
            with self.assertRaisesRegex(ValueError, "pr-1/decisions/bad.md: kind"):
                load_records(Path(folder), [proposal])

    def test_metadata_cannot_inject_register_markup(self):
        title = "<script>alert(1)</script>|evil https://evil.example/x www.evil.example"
        record = parse_record(self.text.replace("title: Workout logs sync in S4a", "title: " + title), "safe.md")
        page = render([record])
        self.assertNotIn("<script>", page)
        self.assertIn("&#124;evil", page)
        self.assertNotIn("|evil", page)
        self.assertIn("|evil", html.unescape(page))
        self.assertIn(title, html.unescape(page).replace("\u2060", ""))
        self.assertNotIn("https://evil", page)
        self.assertNotIn("www.evil", page)
        plain = render([parse_record(self.text, "safe.md")])
        row = next(line for line in page.splitlines() if "](../safe.md)" in line)
        plain_row = next(line for line in plain.splitlines() if "](../safe.md)" in line)
        separators = lambda text: len(re.findall(r"(?<!\\)\|", text))
        self.assertEqual(separators(row), separators(plain_row))
        self.assertEqual(separators(row), 6)

    def test_optional_fields_are_optional_and_checked_when_present(self):
        extra = ("option: A\nproposed_by: some-one\nanswer_number: 142\nupdated: FNS-005, docs/knowledge/WORK.md, P08\n"
                 "practice: no\natlas_item: c-fuel\n")
        record = parse_record(self.text.replace("supersedes:", extra + "supersedes:"), "full.md")
        self.assertEqual((record.values["option"], record.values["answer_number"]), ("A", "142"))
        self.assertEqual(parse_record(self.text.replace("supersedes:", "option: note\nsupersedes:"), "note.md").values["option"], "note")
        for line, field in [("option: AB", "option"), ("option: a", "option"), ("option:", "option"),
                            ("proposed_by: not a name", "proposed_by"), ("proposed_by: ../x", "proposed_by"),
                            ("answer_number: 0", "answer_number"), ("answer_number: 1e3", "answer_number"),
                            ("updated:", "updated"), ("updated: FNS-005,, P08", "updated"),
                            ("practice: maybe", "practice"), ("atlas_item: C Fuel", "atlas_item")]:
            with self.subTest(line=line):
                with self.assertRaisesRegex(ValueError, "bad.md: " + field):
                    parse_record(self.text.replace("supersedes:", line + "\nsupersedes:"), "bad.md")

    def test_ask_names_people_and_teams_and_nothing_else(self):
        for value in ("Chadillac12", "Forged-Sent/app-reviewers, anders", "a,b"):
            with self.subTest(value=value):
                record = parse_record(self.text.replace("supersedes:", f"ask: {value}\nsupersedes:"), "ask.md")
                self.assertEqual(record.values["ask"], value)
        for value in ("", "@anders", "anders,", "anders, , bjorn", "-anders", "anders-", "a--b x", "org/team/extra",
                      "anders; bjorn", "https://example.invalid", "a" * 40):
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, "bad.md: ask"):
                parse_record(self.text.replace("supersedes:", f"ask: {value}\nsupersedes:"), "bad.md")

    def test_every_record_in_this_repository_is_valid(self):
        docs = Path(__file__).resolve().parents[2] / "docs"
        records = load_records(docs, [])
        self.assertGreaterEqual(len(records), 3)
        self.assertTrue(all(r.values["decided_by"] == "maintainer" for r in records))

    def test_practice_record_is_valid_and_listed_nowhere(self):
        practice = parse_record(self.text.replace("supersedes:", "practice: yes\nsupersedes:")
                                .replace("title: Workout logs", "title: Practice lunch"), "decisions/practice.md")
        page = render([practice, parse_record(self.text, "decisions/real.md")])
        self.assertNotIn("Practice lunch", page)
        self.assertIn("](../decisions/real.md)", page)


if __name__ == "__main__":
    unittest.main()
