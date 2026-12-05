"""Who is asked about a question: the people file, a record's own list, and which names may be mentioned."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import people

ROOT = Path(__file__).resolve().parents[2]
ORG = "Forged-Sent"
FILE = """# a comment
default:
  - Forged-Sent/app-reviewers
always:
  - Chadillac12
by_contract_or_area:
  FNS-005:
    - anders
  c-fuel: []
team_members:
  Forged-Sent/app-reviewers:
    - anders
    - bjorn
"""


class FileTests(unittest.TestCase):
    def test_the_file_on_this_branch_reads_and_holds_no_name_that_can_never_be_mentioned(self):
        config = people.load(ROOT)
        self.assertTrue(config["default"] or config["always"])
        self.assertEqual(people.problems(config, ORG), [])
        text = (ROOT / people.PEOPLE).read_text(encoding="utf-8")
        self.assertIn("EVERY NAME IN THIS FILE IS MENTIONED IN PUBLIC", text)

    def test_reads_lists_and_maps(self):
        config = people.parse(FILE)
        self.assertEqual(config["by_contract_or_area"], {"FNS-005": ["anders"], "c-fuel": []})
        self.assertEqual(config["team_members"], {"Forged-Sent/app-reviewers": ["anders", "bjorn"]})

    def test_refuses_what_it_does_not_take_and_names_the_line(self):
        for text in ("default:\n  - a\nalways:\n  - b\nother:\n  - c\n",          # an unknown key
                     "default:\n  - a\nalways:\n  - b\ndefault:\n  - c\n",        # a key twice
                     "default:\n- a\nalways:\n  - b\n",                           # wrong indent
                     "default: [a]\nalways:\n  - b\n",                            # a flow list
                     "default:\n\t- a\nalways:\n  - b\n",                         # a tab
                     "default:\n  - a\n",                                         # always missing
                     "default: {}\nalways:\n  - b\n",                             # a map where a list goes
                     "default:\n  - a\nalways:\n  - b\nteam_members:\n  - c\n"):  # a list where a map goes
            with self.subTest(text=text), self.assertRaisesRegex(ValueError, r"decision-people\.yml"):
                people.parse(text)

    def test_a_name_that_can_never_be_mentioned_is_a_problem(self):
        config = people.parse("default:\n  - Other-Org/team\n  - -bad\nalways:\n  - ok-name\n"
                              "team_members:\n  plain-user:\n    - x\n  Forged-Sent/t:\n    - Forged-Sent/u\n")
        found = {(p["name"], p["why"]) for p in people.problems(config, ORG)}
        self.assertEqual(found, {("Other-Org/team", people.OTHER_ORGANISATION), ("-bad", people.MALFORMED),
                                 ("plain-user", "not a team"), ("Forged-Sent/u", "a team cannot be a member")})


class RoutingTests(unittest.TestCase):
    def setUp(self):
        self.config = people.parse(FILE)

    def test_default_and_always_for_a_question_that_names_nobody(self):
        self.assertEqual(people.asked(self.config, {"ask": [], "affects": ["FNS-004"], "areas": []}),
                         ["Forged-Sent/app-reviewers", "Chadillac12"])

    def test_a_contract_or_area_adds_its_people(self):
        self.assertEqual(people.asked(self.config, {"ask": [], "affects": ["fns-005"], "areas": []}),
                         ["Forged-Sent/app-reviewers", "anders", "Chadillac12"])

    def test_a_record_that_names_its_own_people_replaces_the_routing_but_not_always(self):
        self.assertEqual(people.asked(self.config, {"ask": ["bjorn", "chadillac12"], "affects": ["FNS-005"], "areas": []}),
                         ["bjorn", "chadillac12"])
        self.assertEqual(people.asked(self.config, {"ask": ["bjorn"], "affects": [], "areas": []}), ["bjorn", "Chadillac12"])


class CheckTests(unittest.TestCase):
    def test_only_a_collaborator_or_a_team_of_this_organisation_is_ok(self):
        asked = []

        def collaborator(login):
            asked.append(login)
            if login == "broken":
                raise RuntimeError("HTTP 502")
            return login in {"anders", "Chadillac12"}

        states = people.check(["anders", "stranger", "Forged-Sent/app-reviewers", "Other/team", "broken", "-x", "ANDERS",
                               "Forged-Sent/everyone"], ORG, collaborator, {"forged-sent/app-reviewers"})
        self.assertEqual(states, {"anders": people.OK, "stranger": people.NOT_COLLABORATOR,
                                  "Forged-Sent/app-reviewers": people.OK, "Other/team": people.OTHER_ORGANISATION,
                                  "broken": people.UNCHECKED, "-x": people.MALFORMED,
                                  "Forged-Sent/everyone": people.UNLISTED_TEAM})
        # A team is never asked about, nor a malformed name; a name is asked once, whatever its case.
        self.assertEqual(asked, ["anders", "stranger", "broken"])

    def test_a_team_with_members_listed_is_mentioned_through_them(self):
        config = people.parse(FILE)
        states = {"Forged-Sent/app-reviewers": people.OK, "anders": people.OK, "bjorn": people.NOT_COLLABORATOR,
                  "Chadillac12": people.OK}
        self.assertEqual(people.to_mention(config, ["Forged-Sent/app-reviewers", "Chadillac12", "anders"], states),
                         ["anders", "Chadillac12"])
        config["team_members"] = {}
        self.assertEqual(people.to_mention(config, ["Forged-Sent/app-reviewers", "Chadillac12"], states),
                         ["Forged-Sent/app-reviewers", "Chadillac12"])

    def test_a_team_listed_among_members_is_never_mentioned_and_the_team_is_not_a_fallback(self):
        config = people.parse("default:\n  - Forged-Sent/app-reviewers\nalways: []\nteam_members:\n"
                              "  Forged-Sent/app-reviewers:\n    - Forged-Sent/everyone\n    - stranger\n")
        states = {"Forged-Sent/app-reviewers": people.OK, "Forged-Sent/everyone": people.OK,
                  "stranger": people.NOT_COLLABORATOR}
        self.assertEqual(people.to_mention(config, ["Forged-Sent/app-reviewers"], states), [])

    def test_a_name_in_another_case_is_the_same_name(self):
        config = people.parse(FILE)
        states = people.check(["Anders", "anders", "CHADILLAC12"], ORG, lambda login: login.casefold() in {"anders", "chadillac12"})
        self.assertEqual(people.to_mention(config, ["anders", "chadillac12"], states), ["anders", "chadillac12"])
        self.assertEqual(people.to_mention(config, ["stranger"], {"stranger": people.NOT_COLLABORATOR}), [])


if __name__ == "__main__":
    unittest.main()
