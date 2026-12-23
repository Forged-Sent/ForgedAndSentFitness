"""Plain words: each glossary term is spelled out the first time a card uses it."""
import unittest
from pathlib import Path

import glossary

ROOT = Path(__file__).resolve().parents[2]


class GlossaryTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.terms = glossary.load(ROOT)

    def test_the_glossary_has_the_terms_the_cards_use(self):
        names = {t["term"] for t in self.terms}
        for term in ("PR", "PRs", "RIR", "S4a", "S4b", "FNS-000", "the Board", "the campaign"):
            self.assertIn(term, names)

    def test_the_first_use_is_spelled_out_and_the_rest_are_not(self):
        used: set[str] = set()
        title = glossary.expand("Does a PR earn points?", self.terms, used)
        option = glossary.expand("A PR shows on the Board.", self.terms, used)
        self.assertEqual(title, "Does a personal record (PR) earn points?")
        self.assertEqual(option, "A PR shows on the group's scoreboard (the Board).")

    def test_plurals_ids_and_terms_already_spelled_out(self):
        expand = lambda text: glossary.expand(text, self.terms, set())  # noqa: E731
        # "personal records" already spells out the later PR.
        self.assertEqual(expand("His PRs, then a PR."), "His personal records (PRs), then a PR.")
        self.assertEqual(expand("FNS-005 says so"), "feature contract FNS-005 says so")
        self.assertEqual(expand("the feature contract FNS-005 says so"), "the feature contract FNS-005 says so")
        self.assertEqual(expand("A personal record (PR) is kept."), "A personal record (PR) is kept.")
        self.assertEqual(expand("S4a waits; RIR 2"), "the sign-in build (S4a) waits; reps in reserve (RIR) 2")
        self.assertEqual(expand("PRO and APR and S4ab"), "PRO and APR and S4ab")

    def test_a_record_that_uses_a_term_without_spelling_it_out_is_listed(self):
        self.assertEqual(glossary.misses("Does a PR earn points?", ["Yes.", "No."], self.terms), ["PR"])
        self.assertEqual(glossary.misses("Does a personal record (PR) earn points?", ["Yes."], self.terms), [])
        self.assertEqual(glossary.misses("Which build?", ["In S4b.", "In feature contract FNS-006."], self.terms), ["S4b"])

    def test_rule_r2_is_named_as_a_rule_and_acronyms_are_spelled_out(self):
        expand = lambda text: glossary.expand(text, self.terms, set())  # noqa: E731
        self.assertEqual(expand("What rule R2 does"), "What rule R2 does")
        self.assertEqual(expand("Under R2 as written"), "Under rule R2 as written")
        self.assertEqual(expand("an id that is not a lowercase UUID"),
                         "an id that is not a lowercase universally unique identifier (UUID)")
        self.assertEqual(expand("K30 of FNS-005"), "known problem K30 of feature contract FNS-005")
        self.assertEqual(expand("review finding R5"), "review finding R5")
        self.assertEqual(glossary.misses("What R2 does", ["Yes."], self.terms), ["R2"])
        self.assertEqual(glossary.misses("What rule R2 does", ["Yes."], self.terms), [])

    def test_every_term_a_text_uses_is_listed_with_what_it_means(self):
        found = glossary.used_in("What rule R2 does with an id that is not a lowercase UUID, under R2 and K30", self.terms)
        self.assertEqual([(f["shown"], f["spelled"]) for f in found],
                         [("R2", "rule R2"), ("UUID", "universally unique identifier"), ("K30", "known problem")])
        self.assertTrue(all(f["means"] for f in found))
        self.assertEqual(glossary.used_in("Nothing here.", self.terms), [])

    def test_no_glossary_file_means_nothing_is_changed(self):
        self.assertEqual(glossary.load(Path("/nonexistent-folder")), [])
        self.assertEqual(glossary.expand("A PR", [], set()), "A PR")


if __name__ == "__main__":
    unittest.main()
