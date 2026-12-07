"""Short codes: one per open question, never shared, never moved by a new record."""
import random
import tempfile
import unittest
from pathlib import Path

import codes

CONTRACTS = {"FNS-014": "docs/features/profile/requirements.md",
             "FNS-030": "docs/features/rest-day-activity/requirements.md"}


def record(ident, affects=("FNS-014",), code="", status="open", practice=False):
    return {"id": ident, "status": status, "affects": list(affects), "code": code, "practice": practice}


def codes_of(records):
    return {ident: entry["code"] for ident, entry in codes.assign(records, CONTRACTS).items()}


class AssignTest(unittest.TestCase):
    def test_a_record_whose_id_carries_a_lettered_number_keeps_it(self):
        found = codes_of([record("2026-11-30-s4a-w2-rest-timer-state-sync", ["FNS-005"])])
        self.assertEqual(found, {"2026-11-30-s4a-w2-rest-timer-state-sync": "S4a-W2"})

    def test_every_other_record_is_its_contracts_short_name_and_a_number(self):
        found = codes_of([record("2026-12-05-profile-mission-line"), record("2026-12-05-profile-progress-photos"),
                          record("2026-12-06-rest-day-x", ["FNS-030"]), record("2026-12-06-a-process", ["process"]),
                          record("2026-12-06-alert", ["ADR-0011", "FNS-004"]), record("2026-12-06-adr", ["ADR-0011"])])
        self.assertEqual(found, {"2026-12-05-profile-mission-line": "Profile-Q1",
                                 "2026-12-05-profile-progress-photos": "Profile-Q2",
                                 "2026-12-06-rest-day-x": "Rest-Q1", "2026-12-06-a-process": "Process-Q1",
                                 "2026-12-06-alert": "Workout-Q1", "2026-12-06-adr": "ADR-0011-Q1"})

    def test_a_stored_code_is_kept_and_its_number_is_never_given_again(self):
        found = codes.assign([record("2026-12-01-a", code="Profile-Q7"),
                              record("2026-12-01-b", code="Profile-Q3", status="decided"),
                              record("2026-12-05-c")], CONTRACTS)
        self.assertEqual(found["2026-12-01-a"], {"code": "Profile-Q7", "stored": True, "problem": ""})
        self.assertNotIn("2026-12-01-b", found)                     # only open questions are shown
        self.assertEqual(found["2026-12-05-c"]["code"], "Profile-Q8")
        self.assertFalse(found["2026-12-05-c"]["stored"])

    def test_adding_a_record_renumbers_nothing(self):
        stored = [record("2026-12-01-a", code="Profile-Q1"), record("2026-12-02-b", code="Profile-Q2")]
        waiting = [record("2026-12-03-c"), record("2026-12-04-d")]
        before = codes_of(stored + waiting)
        for added in (record("2026-12-05-e"), record("2026-12-05-f", ["FNS-030"]), record("2026-12-05-s4a-w9-x", ["FNS-005"])):
            after = codes_of(stored + waiting + [added])
            self.assertEqual({k: after[k] for k in before}, before, added["id"])
        # Stored codes stay put even when a record dated earlier than all of them arrives.
        early = codes_of(stored + [record("2026-11-01-z")])
        self.assertEqual((early["2026-12-01-a"], early["2026-12-02-b"]), ("Profile-Q1", "Profile-Q2"))

    def test_closing_an_earlier_record_before_its_code_is_stored_moves_no_other_code(self):
        first, second = record("2026-12-05-profile-first"), record("2026-12-06-profile-second")
        self.assertEqual(codes_of([first, second]), {first["id"]: "Profile-Q1", second["id"]: "Profile-Q2"})
        closed = dict(first, status="decided", decidedOn="2026-12-08")
        self.assertEqual(codes_of([closed, second]), {second["id"]: "Profile-Q2"})

    def test_only_a_stored_code_is_fixed_a_provisional_one_can_move(self):
        # A record that lands later with an earlier date takes the first free number: the code the
        # other record showed moves. That is why an unstored code is shown marked provisional.
        later = record("2026-12-06-profile-later")
        self.assertEqual(codes_of([later]), {later["id"]: "Profile-Q1"})
        earlier = record("2026-12-01-profile-earlier")
        moved = codes.assign([earlier, later], CONTRACTS)
        self.assertEqual((moved[earlier["id"]]["code"], moved[later["id"]]["code"]), ("Profile-Q1", "Profile-Q2"))
        self.assertFalse(moved[later["id"]]["stored"])
        # Once stored, it stays whatever lands after.
        stored = dict(later, code="Profile-Q1")
        kept = codes.assign([earlier, stored], CONTRACTS)
        self.assertEqual((kept[stored["id"]]["code"], kept[earlier["id"]]["code"]), ("Profile-Q1", "Profile-Q2"))

    def test_a_record_closed_before_codes_existed_keeps_no_place(self):
        old = record("2026-11-19-s4a-are-these-yours", ["FNS-005"], status="decided")
        old["decidedOn"] = "2026-11-28"
        self.assertEqual(codes_of([old, record("2026-12-06-terms", ["FNS-005"])]), {"2026-12-06-terms": "S4a-Q1"})

    def test_two_records_never_share_a_code(self):
        rng = random.Random(6)
        for trial in range(200):
            records = []
            for n in range(rng.randint(1, 25)):
                code = rng.choice(["", "", "", "Profile-Q1", "Profile-Q2", "S4a-W2", "Rest-Q1", "Profile-Q9"])
                affects = [rng.choice(["FNS-014", "FNS-030", "FNS-005", "process"])]
                ident = f"2026-12-{rng.randint(1, 28):02d}-" + rng.choice(["s4a-w2-", "x-", "profile-"]) + str(n)
                records.append(record(ident, affects, code, rng.choice(["open", "open", "decided"])))
            shown = [entry["code"] for entry in codes.assign(records, CONTRACTS).values()]
            self.assertEqual(len(shown), len(set(shown)), (trial, shown))
            self.assertTrue(all(codes.CODE.fullmatch(code) for code in shown), shown)

    def test_a_code_two_records_store_stays_with_the_older_and_both_are_reported(self):
        found = codes.assign([record("2026-12-01-older", code="Profile-Q4"),
                              record("2026-12-02-newer", code="Profile-Q4")], CONTRACTS)
        self.assertEqual(found["2026-12-01-older"]["code"], "Profile-Q4")
        self.assertEqual(found["2026-12-02-newer"]["code"], "Profile-Q5")
        self.assertIn("also 2026-12-01-older's", found["2026-12-02-newer"]["problem"])
        # Both are reported; the older one keeps its code and stays stored.
        self.assertTrue(found["2026-12-01-older"]["stored"])
        self.assertIn("also stored by 2026-12-02-newer", found["2026-12-01-older"]["problem"])

    def test_the_practice_question_spends_no_number(self):
        found = codes_of([record("2026-12-02-practice-question", ["process"], practice=True),
                          record("2026-12-05-p", ["process"])])
        self.assertEqual(found, {"2026-12-05-p": "Process-Q1"})


RECORD = """---
kind: decision
decision_id: {ident}
title: A question
status: open
decided_on:
decided_by: maintainer
recorded_from: conversation of 2026-12-06
affects: FNS-014
supersedes: none
---

## Question

Is it this?

- **A.** Yes. Claude's pick.
- **B.** No.

## Answer

Not answered yet.

## Consequences

None.

## Source

Here.
"""


class FillTest(unittest.TestCase):
    def test_fill_writes_each_missing_code_once_and_changes_nothing_else(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "docs/decisions").mkdir(parents=True)
            (root / "docs/features/profile").mkdir(parents=True)
            (root / "docs/features/profile/requirements.md").write_text("---\nfeature_id: FNS-014\n---\n", encoding="utf-8")
            first = root / "docs/decisions/2026-12-05-profile-one.md"
            first.write_bytes(RECORD.format(ident="2026-12-05-profile-one").replace("\n", "\r\n").encode("utf-8"))
            second = root / "docs/decisions/2026-12-06-profile-two.md"
            second.write_text(RECORD.format(ident="2026-12-06-profile-two").replace("status: open\n", "status: open\ncode: Profile-Q4\n"),
                              encoding="utf-8")
            (root / "docs/decisions/README.md").write_text("# Not a record\n", encoding="utf-8")
            before = first.read_bytes()
            self.assertEqual(codes.fill(root), [("docs/decisions/2026-12-05-profile-one.md", "Profile-Q5")])
            after = first.read_bytes()
            self.assertEqual(after.replace(b"\r\ncode: Profile-Q5", b""), before)    # one line, same line endings
            self.assertIn(b"supersedes: none\r\ncode: Profile-Q5\r\n---\r\n", after)
            self.assertEqual(codes.fill(root), [])                                    # a second run writes nothing
            loaded = {r["id"]: r["code"] for r in codes.load(root)}
            self.assertEqual(loaded, {"2026-12-05-profile-one": "Profile-Q5", "2026-12-06-profile-two": "Profile-Q4"})

    def test_a_record_that_already_has_a_code_is_never_given_another(self):
        with self.assertRaises(ValueError):
            codes.set_code("---\nkind: decision\ncode: Profile-Q1\n---\n", "Profile-Q2")


if __name__ == "__main__":
    unittest.main()
