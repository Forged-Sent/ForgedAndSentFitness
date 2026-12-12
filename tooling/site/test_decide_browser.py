"""The Decide page's controls in a real browser, on cards ``decide.py`` writes.

``decide.inline.js`` runs in headless Chrome or Edge. Each choice is clicked as a person
would click it, and the address the Post button would then open is read back and given to
the same rules that check a posted answer. Nothing is opened or sent. Where no such
browser can be started the browser tests are skipped and say so; when the browser runs, a
wrong address fails.

The page as Quartz really emits it is driven the same way by ``decide_browser.py`` run as
a script, after a build; the pull request workflow does that.
"""
import contextlib
import copy
import io
from pathlib import Path
import re
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import decide
import decide_browser
from test_decide import ANSWERS, AREA, FUEL, PRACTICE, QUESTIONS, W1

HERE = Path(__file__).resolve().parent


def as_served(page: str) -> str:
    """The cards as the site's sanitizer leaves them: the same markup, every id prefixed."""
    cards = re.findall(r"<section id=[\s\S]*?</section>", page)
    body = '<div id="decide-filter"></div>\n'
    for card in cards:
        if f'id="{PRACTICE}"' in card:
            body += "<h2>Try it: a practice question</h2>\n"
        body += card + "\n"
    body = re.sub(r'\bid="', 'id="user-content-', body)
    script = (HERE / "decide.inline.js").read_text(encoding="utf-8")
    return ('<!doctype html><html><head><meta charset="utf-8"><title>Decide</title></head>'
            f'<body data-slug="decide"><article>{body}</article>'
            f"<script>{script}</script><script>{decide_browser.DRIVER}</script></body></html>")


class BrowserTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        executable = decide_browser.browser()
        if not executable:
            raise unittest.SkipTest("NOT VERIFIED here: no Chrome or Edge was found to run the page's script")
        with patch.object(decide.question_source, "load", side_effect=lambda root: copy.deepcopy(QUESTIONS)):
            view = decide.view(HERE.parents[1], {"answers": ANSWERS})
        with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
            page = Path(folder) / "decide.html"
            page.write_text(as_served(decide.page(view)), encoding="utf-8")
            try:
                cls.result = decide_browser.run(executable, page.as_uri())
            except decide_browser.BrowserUnavailable as error:
                raise unittest.SkipTest(f"NOT VERIFIED here: {error}")
        # An area note takes no answer: it is checked to offer no Post button instead.
        cls.questions = [q for q in QUESTIONS["questions"] if q["id"] != AREA]

    def test_every_card_gets_its_controls_and_every_choice_makes_an_answer_to_that_choice(self):
        self.assertEqual(decide_browser.problems(self.result, self.questions, [AREA]), [])
        cards = {card["id"].removeprefix("user-content-"): card for card in self.result["cards"]}
        self.assertEqual(set(cards), {W1, FUEL, PRACTICE})
        self.assertEqual([len(cards[name]["urls"]) for name in (W1, FUEL, PRACTICE)], [5, 1, 4])

    def test_an_area_note_offers_no_post_button(self):
        self.assertIn("user-content-" + AREA, self.result["quiet"])
        self.assertNotIn("user-content-" + AREA, [card["id"] for card in self.result["cards"]])
        posting = dict(self.result, quiet=[])
        self.assertEqual(decide_browser.problems(posting, self.questions, [AREA]),
                         [f"{AREA}: an area note offers a Post button"])

    def test_a_card_without_choices_posts_the_note_as_the_answer(self):
        card = next(c for c in self.result["cards"] if c["id"] == "user-content-" + FUEL)
        fields = decide_browser.read_address(card["urls"][0])
        self.assertEqual(fields, {"question": FUEL, "option": "My answer is in my note", "note": decide_browser.NOTE})


APOSTROPHE, OTHERS = "2026-12-06-a-choice-with-an-apostrophe", "2026-12-06-a-choice-with-other-characters"
# A straight apostrophe is the one character encodeURIComponent leaves as typed that Chrome then writes
# as %27 in a link's href property. The others are encoded by the page itself and checked beside it.
GLOSSED = "2026-12-06-a-choice-with-a-glossary-term"
# The card spells out PR above the choices; the answer must still carry the choice's own words.
WRITTEN = {APOSTROPHE: ["He doesn't keep either one.", "Both are kept."],
           OTHERS: ["Water & salt first, then the coach’s café plan.", "Coffee, black."],
           GLOSSED: ["A PR counts once.", "No PR counts."]}


def with_written_choices() -> dict:
    data = copy.deepcopy(QUESTIONS)
    for ident, texts in WRITTEN.items():
        data["questions"].append({
            "id": ident, "kind": "record", "practice": False, "aliases": [], "path": f"docs/decisions/{ident}.md",
            "title": "Which words come back?", "detail": "A choice as he wrote it.", "blockers": [], "weight": 0,
            "options": [{"key": key, "text": text, "recommended": key == "A"} for key, text in zip("AB", texts)],
            "holds": {"screens": [], "items": [], "release": [], "contracts": [], "rows": [], "prompts": []},
            "affected": []})
    return data


class WrittenChoiceTests(unittest.TestCase):
    """Choices holding an apostrophe, a curly quote, an ampersand and a non-ASCII letter, in a browser."""

    @classmethod
    def setUpClass(cls):
        executable = decide_browser.browser()
        if not executable:
            raise unittest.SkipTest("NOT VERIFIED here: no Chrome or Edge was found to run the page's script")
        data = with_written_choices()
        with patch.object(decide.question_source, "load", side_effect=lambda root: copy.deepcopy(data)):
            view = decide.view(HERE.parents[1], {"answers": []})
        with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
            page = Path(folder) / "decide.html"
            page.write_text(as_served(decide.page(view)), encoding="utf-8")
            try:
                cls.result = decide_browser.run(executable, page.as_uri())
            except decide_browser.BrowserUnavailable as error:
                raise unittest.SkipTest(f"NOT VERIFIED here: {error}")
        cls.questions = [q for q in data["questions"] if q["id"] != AREA]

    def test_the_page_passes_the_check_with_such_choices(self):
        self.assertEqual(decide_browser.problems(self.result, self.questions, [AREA]), [])

    def test_each_choice_fills_the_form_with_its_own_words_and_is_read_back_as_that_choice(self):
        known = decide.question_source.by_id({"questions": self.questions})
        for ident, texts in WRITTEN.items():
            card = next(c for c in self.result["cards"] if c["id"] == "user-content-" + ident)
            for key, text, url in zip("AB", texts, card["urls"]):
                # The page wrote the address; the form's "Your answer" box gets exactly the choice as written.
                fields = decide_browser.read_address(url)
                self.assertEqual(fields["option"], f"{key}. {text}", url)
                self.assertEqual(fields["question"], ident)
                # And tooling/decide reads the answer GitHub would post as that same choice.
                self.assertEqual(decide.answer_rules.check(fields, known, set()), ("ok", known[ident], key))
            noted = decide_browser.read_address(card["noted"])
            self.assertEqual((noted["option"], noted["note"]), (f"A. {texts[0]}", decide_browser.NOTE))
            # Post opens that address: the attribute differs from the property only in how it is written.
            self.assertTrue(decide_browser.same_address(card["pressed"]["href"], card["noted"]))
        apostrophe = next(c for c in self.result["cards"] if c["id"] == "user-content-" + APOSTROPHE)
        if "%27" in apostrophe["noted"]:
            # What the two sessions of 2026-12-05 met: the browser writes the property differently.
            self.assertNotEqual(apostrophe["pressed"]["href"], apostrophe["noted"])


class EmptyPageTests(unittest.TestCase):
    def test_a_page_with_no_questions_is_a_page_and_not_a_fault(self):
        executable = decide_browser.browser()
        if not executable:
            self.skipTest("NOT VERIFIED here: no Chrome or Edge was found to run the page's script")
        empty = {**copy.deepcopy(QUESTIONS), "questions": []}
        with patch.object(decide.question_source, "load", return_value=empty):
            view = decide.view(HERE.parents[1], {"answers": []})
        with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
            page = Path(folder) / "decide.html"
            page.write_text(as_served(decide.page(view)), encoding="utf-8")
            try:
                result = decide_browser.run(executable, page.as_uri())
            except decide_browser.BrowserUnavailable as error:
                self.skipTest(f"NOT VERIFIED here: {error}")
        self.assertEqual(result["cards"], [])
        self.assertEqual(decide_browser.problems(result, []), [])
        # The same empty report is a fault when there are questions to show.
        self.assertNotEqual(decide_browser.problems(result, QUESTIONS["questions"]), [])


class CheckTests(unittest.TestCase):
    """The check itself, on reports made up here: it has to fail when the page is wrong."""

    def test_the_sandbox_is_given_up_only_when_the_browser_cannot_start_with_it(self):
        # Needs no browser: the two ways of starting it are stood in for here.
        tried = []

        def starts_either_way(executable, address, sandbox):
            tried.append(sandbox)
            return {"cards": []}

        def needs_no_sandbox(executable, address, sandbox):
            tried.append(sandbox)
            if sandbox:
                raise decide_browser.BrowserUnavailable("the browser returned no page (exit 1)")
            return {"cards": []}

        def never_starts(executable, address, sandbox):
            tried.append(sandbox)
            raise decide_browser.BrowserUnavailable("with" if sandbox else "without")

        with patch.object(decide_browser, "load", starts_either_way):
            self.assertEqual(decide_browser.run("chrome", "http://127.0.0.1/"), {"cards": []})
        self.assertEqual(tried, [True])
        tried.clear()
        said = io.StringIO()
        with patch.object(decide_browser, "load", needs_no_sandbox), contextlib.redirect_stderr(said):
            self.assertEqual(decide_browser.run("chrome", "http://127.0.0.1/"), {"cards": []})
        self.assertEqual(tried, [True, False])
        self.assertIn("it was run without it", said.getvalue())
        tried.clear()
        with patch.object(decide_browser, "load", never_starts), self.assertRaisesRegex(decide_browser.BrowserUnavailable, "^with$"):
            decide_browser.run("chrome", "http://127.0.0.1/")
        self.assertEqual(tried, [True, False])
        source = Path(decide_browser.__file__).read_text(encoding="utf-8")
        self.assertEqual(source.count('"--no-sandbox"'), 1)

    def test_an_empty_report_is_right_only_when_there_is_no_question(self):
        # Needs no browser: the report is made up here.
        empty = {"slug": "decide/index", "from": "", "cards": []}
        self.assertEqual(decide_browser.problems(empty, []), [])
        self.assertNotEqual(decide_browser.problems(empty, copy.deepcopy(QUESTIONS["questions"])), [])

    def setUp(self):
        self.questions = copy.deepcopy(QUESTIONS["questions"])
        def reported(q):
            rules = decide.answer_rules
            card = {"id": "user-content-" + q["id"], "before": None, "disabled": "true", "preselected": False,
                    "urls": [rules.form_url(q["id"], rules.option_label(key, q), "" if q["options"] else decide_browser.NOTE)
                             for key in ([o["key"] for o in q["options"]] + ["none", "more"] if q["options"] else ["note"])]}
            if q["options"]:
                card["noted"] = rules.form_url(q["id"], rules.option_label(q["options"][0]["key"], q), decide_browser.NOTE)
            card["pressed"] = {"cancelled": False, "href": card.get("noted") or card["urls"][-1]}
            return card
        self.result = {"slug": "decide/index", "from": "", "cards": [reported(q) for q in self.questions]}

    def card(self, name):
        return next(c for c in self.result["cards"] if c["id"] == "user-content-" + name)

    def test_a_right_report_has_no_problems(self):
        self.assertEqual(decide_browser.problems(self.result, self.questions), [])

    def test_what_is_wrong_is_found(self):
        def letter_only(result):
            card = self.card(W1)
            card["urls"][0] = decide.answer_rules.form_url(W1, "A", "")

        def missing_choice(result):
            self.card(W1)["urls"].pop()

        def other_question(result):
            card = self.card(W1)
            card["urls"][0] = card["urls"][0].replace(W1, PRACTICE)

        def elsewhere(result):
            card = self.card(FUEL)
            card["urls"][0] = card["urls"][0].replace("https://github.com/", "https://example.invalid/")

        def extra_field(result):
            self.card(FUEL)["urls"][0] += "&labels=decision-accepted"

        def preselected(result):
            self.card(W1)["preselected"] = True

        def postable_at_once(result):
            self.card(W1)["before"] = "https://github.com/x"

        def card_dropped(result):
            result["cards"].pop()

        def wrong_page(result):
            result["slug"] = "index"

        def note_only_with_a_choice_that_is_not_lettered(result):
            card = self.card(W1)
            question = next(q for q in self.questions if q["id"] == W1)
            card["noted"] = decide.answer_rules.form_url(W1, decide.answer_rules.option_label("more", question), decide_browser.NOTE)
            card["pressed"]["href"] = card["noted"]

        def note_dropped_beside_a_choice(result):
            card = self.card(W1)
            card["noted"] = card["urls"][0]
            card["pressed"]["href"] = card["noted"]

        def press_cancelled(result):
            self.card(W1)["pressed"]["cancelled"] = True

        def press_goes_elsewhere(result):
            self.card(FUEL)["pressed"]["href"] = self.card(W1)["urls"][0]

        def press_never_heard(result):
            self.card(FUEL)["pressed"] = None

        def card_twice(result):
            result["cards"].append(copy.deepcopy(self.card(W1)))

        def never_ready(result):
            result.clear()
            result["error"] = "the controls never appeared"

        for change in (letter_only, missing_choice, other_question, elsewhere, extra_field, preselected,
                       postable_at_once, card_dropped, wrong_page, never_ready, note_only_with_a_choice_that_is_not_lettered,
                       note_dropped_beside_a_choice, press_cancelled, press_goes_elsewhere, press_never_heard, card_twice):
            self.setUp()
            change(self.result)
            self.assertNotEqual(decide_browser.problems(self.result, self.questions), [], change.__name__)

    def test_two_addresses_are_the_same_only_when_they_differ_in_how_they_are_written(self):
        written = decide.answer_rules.form_url(W1, "A. He doesn't keep either one.", "Café & salt? 100%+1 a/b")
        self.assertIn("%27", written)
        for differently in (written.replace("%27", "'"),               # as the page types it, in the attribute
                            written.replace("%C3%A9", "%c3%a9"),       # the same bytes in lower case
                            written.replace("%20", "+"),               # a space, either way
                            written.replace("Answer", "%41nswer")):    # a letter written as its code
            self.assertTrue(decide_browser.same_address(differently, written), differently)
            self.assertTrue(decide_browser.same_address(written, differently), differently)
        query = written.split("?", 1)[1].split("&")
        for changed in (written.replace("doesn%27t", "doesn%E2%80%99t"),   # another character
                        written.replace("doesn%27t", "does%20not"),        # other words
                        written.replace("%26", "&"),                       # one field becomes two
                        written.replace("%2B", "+"),                       # a plus becomes a space
                        written.replace("salt%3F", "salt#"),               # the rest becomes a fragment
                        written.replace("issues/new", "issues%2Fnew"),     # one step of the path, not two
                        written.replace("issues/new", "issues/%6Eew"),     # the path is compared as written
                        written.replace("github.com", "GitHub.com"),       # and so is the host
                        written.replace("https:", "http:"),
                        written.replace("github.com/", "github.com.example.invalid/"),
                        written + "#top", written + "&labels=decision-accepted", written + "&",
                        written.split("?", 1)[0] + "?" + "&".join(query[1:] + query[:1]),   # the same fields, reordered
                        written.replace("&note=", "&note"),
                        # A browser drops a raw tab or line break, so these never say what %09 or %0A say.
                        written.replace("%20a%2Fb", "%09a%2Fb"), written.replace("%20a%2Fb", "%0Aa%2Fb")):
            self.assertFalse(decide_browser.same_address(changed, written), changed)
            self.assertFalse(decide_browser.same_address(written, changed), changed)
        for encoded, raw in (("%09", "\t"), ("%0A", "\n"), ("%0D", "\r"), ("%20", " "), ("%00", "\x00")):
            coded = written.replace("%20a%2Fb", encoded + "a%2Fb")
            self.assertFalse(decide_browser.same_address(coded.replace(encoded, raw), coded), repr(raw))
            self.assertFalse(decide_browser.same_address(coded, coded.replace(encoded, raw)), repr(raw))
        self.assertTrue(decide_browser.same_address(written, written))

    def test_post_may_write_its_address_differently_but_must_open_the_same_one(self):
        card = self.card(W1)
        self.assertIn("%20", card["noted"])
        card["pressed"]["href"] = card["noted"].replace("%20", "+")
        self.assertEqual(decide_browser.problems(self.result, self.questions), [])
        card["pressed"]["href"] = card["noted"].replace("workout", "work%20out")
        self.assertNotEqual(decide_browser.problems(self.result, self.questions), [])
        # The note's line break, raw in the address Post opens: a browser would drop it.
        self.assertIn("%0A", card["noted"])
        card["pressed"]["href"] = card["noted"].replace("%0A", "\n")
        self.assertNotEqual(decide_browser.problems(self.result, self.questions), [])

    def test_an_address_is_the_form_and_nothing_else(self):
        good = decide.answer_rules.form_url(W1, "None of these", "A note.")
        self.assertEqual(decide_browser.read_address(good), {"question": W1, "option": "None of these", "note": "A note."})
        # One note, far too long, in an address that is otherwise the form's own.
        too_long = decide.answer_rules.form_url(W1, "None of these", "x" * 9000)
        self.assertEqual(too_long.count("note="), 1)
        self.assertTrue(decide.answer_rules.too_long(too_long))
        without_option = "&".join(part for part in good.split("&") if not part.startswith("option="))
        self.assertNotIn("option=", without_option)
        for bad in (good + "#x", good.replace("issues/new", "pulls/new"), good + "&assignees=someone",
                    good.replace("template=decision-answer.yml", "template=other.yml"), good + "&note=again", too_long, without_option):
            with self.assertRaises(ValueError, msg=bad[:160]):
                decide_browser.read_address(bad)

    def test_a_note_typed_beside_a_choice_has_to_come_back_with_it(self):
        with_choices = next(q for q in self.questions if q["options"])
        card = self.card(with_choices["id"])
        self.assertEqual(decide_browser.problems(self.result, self.questions), [])
        for noted in (None, card["urls"][-1],                                                    # the note was dropped
                      decide.answer_rules.form_url(with_choices["id"], decide.answer_rules.option_label("none", with_choices), decide_browser.NOTE),
                      decide.answer_rules.form_url(with_choices["id"], decide.answer_rules.option_label("more", with_choices), "Water first")):
            card["noted"] = noted
            self.assertNotEqual(decide_browser.problems(self.result, self.questions), [], noted)


if __name__ == "__main__":
    unittest.main()
