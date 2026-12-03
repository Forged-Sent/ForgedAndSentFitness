"""The Decide page: what it shows, whose answers count, and that typed words stay words."""
import json
from pathlib import Path
import re
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import collect
import content
import decide

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
FIXTURES = json.loads((HERE / "answer-fixtures.json").read_text(encoding="utf-8"))
W1 = "2026-11-30-s4a-w1-two-phones-change-one-workout"
# Words a colleague who has never used git should not have to read.
GIT_WORDS = re.compile(r"(?i)\b(issues?|pull requests?|merged?|merging|branch(es)?|labels?|commits?|repositor(y|ies))\b")


def card(page: str, ident: str) -> str:
    start = page.index(f'<section id="{ident}">')
    return page[start:page.index("</section>", start)]


class ViewTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.view = decide.view(ROOT, {"answers": FIXTURES})
        cls.page = decide.page(cls.view, fixtures=True)
        cls.empty = decide.view(ROOT, {})

    def test_one_card_per_open_question_with_its_own_address(self):
        cards = self.view["cards"]
        self.assertEqual(self.view["open"], sum(not c["practice"] for c in cards))
        for item in cards:
            self.assertEqual(self.page.count(f'<section id="{item["id"]}">'), 1, item["id"])
        self.assertGreaterEqual(self.view["open"], 3)

    def test_what_holds_up_the_most_comes_first_and_practice_is_last(self):
        real = [c for c in self.view["cards"] if not c["practice"]]
        self.assertEqual([c["weight"] for c in real], sorted((c["weight"] for c in real), reverse=True))
        self.assertTrue(self.view["cards"][-1]["practice"])
        self.assertLess(self.page.index(f'<section id="{real[-1]["id"]}">'), self.page.index("## Try it: a practice question"))

    def test_options_come_from_the_record_and_the_recommended_one_is_marked_once(self):
        text = card(self.page, W1)
        record = (ROOT / "docs/decisions" / (W1 + ".md")).read_text(encoding="utf-8")
        for key in "ABC":
            self.assertIn(f'<li id="opt-{W1}--{key}">', text)
            self.assertIn(f"- **{key}.**", record)
        self.assertEqual(text.count("recommendation</em>"), 1)
        self.assertIn(f'<em id="pick-{W1}--A">', text)
        self.assertNotIn("checked", text)
        self.assertIn("None of these", text)
        self.assertIn("I need more information", text)

    def test_a_question_without_options_still_gets_a_card(self):
        item = next(c for c in self.view["cards"] if not c["options"] and not c["practice"])
        text = card(self.page, item["id"])
        self.assertIn("The choices for this one are not written yet.", text)
        self.assertIn(f'<div id="post-{item["id"]}">', text)
        self.assertNotIn("<ul id=\"options-", text)

    def test_what_waits_names_the_screens(self):
        item = next(c for c in self.view["cards"] if c["id"] == W1)
        self.assertTrue(item["holds"]["screens"])
        self.assertIn(item["holds"]["screens"][0]["label"], card(self.page, W1))

    def test_newest_answer_per_person_wins_and_counts_follow(self):
        item = next(c for c in self.view["cards"] if c["id"] == W1)
        self.assertEqual([a["number"] for a in item["answers"]], [9002, 9003, 9004])
        self.assertEqual(item["tally"], {"A": 2, "none": 1})
        text = card(self.page, W1)
        self.assertIn("3 people have answered. A: 2 · None of these: 1", text)
        self.assertNotIn("issues/9001", self.page)
        self.assertIn('<a href="https://github.com/Forged-Sent/ForgedAndSentFitness/issues/9002">Chad: accept this</a>', text)

    def test_answers_to_unknown_questions_and_options_are_not_shown(self):
        for number in (9007, 9008):
            self.assertNotIn(f"issues/{number}", self.page)
        self.assertNotIn("fixture-dag", self.page)

    def test_practice_question_is_marked_and_never_counted(self):
        practice = self.view["cards"][-1]
        self.assertEqual([a["number"] for a in practice["answers"]], [9006])
        self.assertNotIn(practice["id"], [w["id"] for w in self.view["waiting"]])
        self.assertEqual(self.view["answered"], 2)
        self.assertIn("<h2>Practice&#58;", card(self.page, practice["id"]))
        self.assertIn("This is a practice question.", card(self.page, practice["id"]))
        self.assertIn(f"{self.view['open']} questions are open.", self.page)

    def test_typed_words_stay_words(self):
        text = card(self.page, W1)
        for raw in ("<script", "<img", "onerror=alert(1)>", "[[LIVE]]", "${{ secrets", " #tag", "https://example.invalid"):
            self.assertNotIn(raw, text, raw)
        self.assertIn("&#60;script&#62;", text)
        self.assertIn("&#91;&#91;LIVE&#93;&#93;", text.replace("⁠", ""))
        tags = set(re.findall(r"<(/?[a-z0-9]+)", self.page))
        self.assertLessEqual(tags, {"section", "/section", "h2", "/h2", "h3", "/h3", "p", "/p", "ul", "/ul", "li", "/li",
                                    "strong", "/strong", "em", "/em", "div", "/div", "details", "/details",
                                    "summary", "/summary", "a", "/a", "br"})
        self.assertEqual(set(re.findall(r'<a href="([^"]+)"', self.page)) - {
            f"https://github.com/Forged-Sent/ForgedAndSentFitness/issues/{n}" for n in (9002, 9003, 9004, 9005, 9006)}, set())

    def test_a_login_or_number_that_is_not_one_is_dropped(self):
        answers = [{"number": "9", "author": "ok", "question": W1, "option": "A", "note": "", "created_at": "x"},
                   {"number": 9, "author": "<b>", "question": W1, "option": "A", "note": "", "created_at": "x"},
                   {"number": True, "author": "ok", "question": W1, "option": "A", "note": "", "created_at": "x"}]
        self.assertEqual(decide.view(ROOT, {"answers": answers})["waiting"], [])

    def test_page_explains_itself_and_says_who_is_shown(self):
        self.assertIn("You post what you think, Chad is told, and he decides.", self.page)
        self.assertIn("you are asked to sign in to GitHub", self.page)
        self.assertIn("Your GitHub name shows beside your answer on this public page.", self.page)
        self.assertIn("TEST FIXTURES", self.page)
        self.assertNotIn("TEST FIXTURES", decide.page(self.empty))

    def test_no_git_words_in_the_page_own_text_or_its_controls(self):
        # The page's own sentences: everything except the titles and details read from the project.
        own = [decide.HOW, decide.SIGN_IN, decide.TITLE, *re.findall(r'"([^"\n]{12,})"', re.sub(r'"""[\s\S]*?"""', "", (HERE / "decide.py").read_text(encoding="utf-8").split("def holds_text")[1]))]
        script = (HERE / "decide.inline.js").read_text(encoding="utf-8")
        block = script[script.index("var TEXT = {"):script.index("};", script.index("var TEXT = {"))]
        own += re.findall(r": '([^']+)'", block)
        self.assertGreater(len(own), 25)
        for sentence in own:
            self.assertIsNone(GIT_WORDS.search(re.sub(r"\{[^}]*\}", "", sentence)), sentence)

    def test_script_and_python_agree_on_the_form_and_its_limits(self):
        script = (HERE / "decide.inline.js").read_text(encoding="utf-8")
        rules = decide.answer_rules
        self.assertIn(f"var TEMPLATE = '{rules.FORM}';", script)
        self.assertIn(f"var MAX_SIGN_IN = {rules.MAX_SIGN_IN_URL};", script)
        self.assertIn(f"var MAX_NOTE = {rules.MAX_NOTE};", script)
        self.assertIn(f"var FORM = 'https://github.com/{content.REPOSITORY}/issues/new';", script)
        for key in ("none", "more", "note"):
            self.assertIn(f"'{rules.SPECIAL[key]}'", script)
        self.assertNotIn("innerHTML", script)
        self.assertNotIn("eval(", script)

    def test_written_into_the_site_and_linked_from_home_and_attention(self):
        with tempfile.TemporaryDirectory() as folder:
            decide.write(Path(folder), self.view, ROOT, fixtures=True)
            self.assertEqual((Path(folder) / "decide/index.md").read_text(encoding="utf-8"), self.page)
        lines = "\n".join(content.decide_attention(self.view, "../"))
        self.assertIn("## Answers waiting for you · 4", lines)
        self.assertIn(f"](../decide/index.md#user-content-{W1}): 3 from", lines)
        self.assertIn("[fixture-anders](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/9002)", lines)
        quiet = "\n".join(content.decide_attention(self.empty, "../"))
        self.assertIn("## Answers waiting for you · 0", quiet)
        self.assertEqual(content.decide_attention(None, ""), [])


class DecidedTests(unittest.TestCase):
    def test_decided_still_to_apply_lists_each_file_and_feeds_the_prompt(self):
        record = {"id": "2026-12-01-example", "title": "Which one?", "path": "docs/decisions/2026-12-01-example.md",
                  "decidedOn": "2026-12-03", "answer": "One. <b>", "needsUpdate": [
                      {"kind": "contract", "id": "FNS-005", "path": "docs/features/x/requirements.md", "label": "FNS-005 Sync"}]}
        view = {"cards": [], "decided": [record], "open": 0, "answered": 0, "waiting": [], "needs": [record]}
        page = decide.page(view)
        self.assertIn("## Decided, still to apply", page)
        self.assertIn('<section id="apply-2026-12-01-example">', page)
        self.assertIn("<li>Needs update: FNS-005 Sync</li>", page)
        self.assertNotIn("<b>", page)
        self.assertIn("No question is open right now.", page)
        brief = decide.apply_brief(record)
        self.assertIn("Record: docs/decisions/2026-12-01-example.md", brief)
        self.assertIn("- docs/features/x/requirements.md (FNS-005 Sync)", brief)
        lines = "\n".join(content.decide_attention(view, ""))
        self.assertIn("## Decided, still to apply · 1", lines)
        self.assertIn("Needs update: FNS-005 Sync", lines)


class FakeGitHub:
    def __init__(self, issues, roles):
        self.issues, self.roles, self.asked = issues, roles, []

    def answers(self):
        return self.issues

    def permission(self, login):
        self.asked.append(login)
        return self.roles.get(login)


def issue(number, login, option="A", labels=("decision-answer",), body=None):
    return {"number": number, "user": {"login": login}, "created_at": "2026-12-02T10:00:00Z",
            "labels": [{"name": name} for name in labels],
            "body": body if body is not None else f"### Question\n\n{W1}\n\n### Your answer\n\n{option}\n\n### Your note\n\nA note.\n"}


class CollectTests(unittest.TestCase):
    def test_only_people_with_the_role_are_kept_and_the_role_is_asked_of_github(self):
        api = FakeGitHub([issue(1, "anders"), issue(2, "stranger"), issue(3, "anders", "B"), issue(4, "reader"), issue(5, "chad")],
                         {"anders": {"role_name": "triage"}, "reader": {"role_name": "read"}, "chad": {"role_name": "admin"}})
        kept = collect.collect_answers(api)
        self.assertEqual([(a["number"], a["author"], a["option"]) for a in kept], [(1, "anders", "A"), (3, "anders", "B"), (5, "chad", "A")])
        self.assertEqual(sorted(api.asked), ["anders", "chad", "reader", "stranger"])
        self.assertEqual(kept[0]["note"], "A note.")

    def test_what_is_not_the_form_or_lacks_the_mark_is_dropped_before_any_role_question(self):
        api = FakeGitHub([issue(1, "anders", body="Please run this."), issue(2, "anders", labels=()),
                          issue(3, "anders", labels=("bug",)), {"number": 4, "user": None, "labels": [], "body": ""}],
                         {"anders": {"role_name": "admin"}})
        self.assertEqual(collect.collect_answers(api), [])
        self.assertEqual(api.asked, [])

    def test_a_failure_to_read_answers_does_not_stop_the_site(self):
        class Broken:
            def answers(self):
                raise collect.subprocess.CalledProcessError(1, ["gh"])
        failure = collect.subprocess.CalledProcessError(1, ["gh"])
        with self.assertRaises(collect.subprocess.CalledProcessError):
            collect.collect_answers(Broken())
        with patch.object(collect, "collect_answers", side_effect=failure), patch.object(collect, "gh", return_value=[]):
            snapshot = collect.collect()
        self.assertEqual((snapshot["answers"], snapshot["answers_error"]), ([], True))
        view = decide.view(ROOT, snapshot)
        self.assertIn("could not be read", decide.page(view))
        self.assertIn("could not be read", " ".join(content.decide_attention(view, "")))

    def test_snapshot_without_answers_reads_as_none(self):
        self.assertEqual(decide.view(ROOT, {"pull_requests": []})["waiting"], [])


if __name__ == "__main__":
    unittest.main()
