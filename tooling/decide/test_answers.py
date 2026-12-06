"""What counts as an answer, and from whom. Stdlib only; GitHub is a fake here."""
from pathlib import Path
import subprocess
import sys
import unittest
from unittest.mock import patch
from urllib.parse import parse_qs, urlsplit

sys.path.insert(0, str(Path(__file__).resolve().parent))
import answers

LETTERED = {"id": "2026-12-01-example", "options": [{"key": "A", "text": "One.", "recommended": True},
                                                      {"key": "B", "text": "Two.", "recommended": False}]}
OPEN_ENDED = {"id": "atlas-c-fuel", "options": []}
QUESTIONS = {q["id"]: q for q in (LETTERED, OPEN_ENDED)}
BODY = "### Question\n\n2026-12-01-example\n\n### Your answer\n\nA. One.\n\n### Your note\n\nBecause.\nSecond line.\n"
JOINER = chr(0x2060)


def fields(question="2026-12-01-example", option="A. One.", note=""):
    return {"question": question, "option": option, "note": note}


class FakeGitHub:
    def __init__(self, comments=()):
        self.posted, self._comments = [], list(comments)

    def comments(self, number):
        return self._comments

    def comment(self, number, body):
        self.posted.append((number, body))
        self._comments.append({"body": body, "user": {"type": "Bot", "login": "github-actions[bot]"}})


class Racing(FakeGitHub):
    """Another run writes its comment between this run's look and this run's own comment."""

    def __init__(self):
        super().__init__()
        self.deleted = []

    def comment(self, number, body):
        bot = {"type": "Bot", "login": "github-actions[bot]"}
        if not self._comments:
            self._comments.append({"id": 1, "body": body, "user": bot})
        self.posted.append((number, body))
        self._comments.append({"id": 1 + max(c["id"] for c in self._comments), "body": body, "user": bot})

    def delete_comment(self, comment_id):
        self.deleted.append(comment_id)
        self._comments = [c for c in self._comments if c["id"] != comment_id]


class OneReplyTests(unittest.TestCase):
    def test_two_runs_that_both_found_no_reply_leave_one(self):
        for write in (lambda api: answers.say(api, 7, "decide-reply", "decide-reply:ok", "Counted."),
                      lambda api: answers.reply_once(api, 7, "decide:thanks", "Thanks.")):
            api = Racing()
            write(api)
            self.assertEqual(([c["id"] for c in api.comments(7)], api.deleted), ([1], [2]))
            # The next run finds the one that stayed and writes nothing.
            write(api)
            self.assertEqual((len(api.posted), [c["id"] for c in api.comments(7)], api.deleted), (1, [1], [2]))

    def test_only_this_scripts_own_comments_of_that_kind_are_taken_away(self):
        api = Racing()
        api._comments = [{"id": 1, "body": "Counted.\n\n<!-- decide-reply:ok -->", "user": {"type": "User", "login": "someone"}},
                         {"id": 2, "body": "Recorded.\n\n<!-- decide-record:done -->", "user": {"type": "Bot", "login": "github-actions[bot]"}}]
        answers.say(api, 7, "decide-reply", "decide-reply:ok", "Counted.")
        self.assertEqual(([c["id"] for c in api.comments(7)], api.deleted), ([1, 2, 3], []))

    def test_a_comment_that_is_already_gone_is_no_failure(self):
        api = answers.GitHub("owner/repo")
        gone = subprocess.CalledProcessError(1, "gh", stderr="gh: Not Found (HTTP 404)")
        with patch.object(answers.GitHub, "_run", side_effect=gone) as run:
            api.delete_comment(12)
        self.assertEqual(run.call_args.args[0], ["api", "repos/owner/repo/issues/comments/12", "--method", "DELETE"])
        refused = subprocess.CalledProcessError(1, "gh", stderr="gh: Forbidden (HTTP 403)")
        with patch.object(answers.GitHub, "_run", side_effect=refused), self.assertRaises(subprocess.CalledProcessError):
            api.delete_comment(12)
        with self.assertRaises(ValueError):
            api.delete_comment("12/../../issues/1")


class FormTests(unittest.TestCase):
    def test_reads_the_three_fields_of_the_form(self):
        self.assertEqual(answers.parse_body(BODY), fields(note="Because.\nSecond line."))
        self.assertEqual(answers.parse_body(BODY.replace("\n", "\r\n")), fields(note="Because.\nSecond line."))

    def test_an_empty_note_is_empty(self):
        self.assertEqual(answers.parse_body(BODY.split("### Your note")[0] + "### Your note\n\n_No response_\n")["note"], "")

    def test_text_that_is_not_the_form_is_refused(self):
        for body in (None, 7, "", "Just a question about the app.", "### Question\n\nx\n", "Hello\n\n" + BODY,
                     BODY.replace("### Your answer", "### Answer")):
            with self.subTest(body=body):
                self.assertIsNone(answers.parse_body(body))

    def test_a_note_cannot_add_a_field_of_its_own(self):
        body = BODY + "\n### Question\n\nother-question\n\n### Your answer\n\nB\n"
        parsed = answers.parse_body(body)
        self.assertEqual((parsed["question"], parsed["option"]), ("2026-12-01-example", "A. One."))
        self.assertIn("other-question", parsed["note"])

    def test_note_is_plain_text_with_a_limit(self):
        self.assertEqual(answers.clean_note("a\x00b\x1b[31m\r\nc\x7f"), "ab[31m\nc")
        self.assertEqual(len(answers.clean_note("x" * 9000)), answers.MAX_NOTE)


class CheckTests(unittest.TestCase):
    def test_an_option_is_named_by_its_letter_and_its_words(self):
        typed_and_key = (("A. One.", "A"), ("b. Two", "B"), ("  a.   One  ", "A"),
                         (f"A.{JOINER} One.{JOINER}", "A"),  # as a browser hands back the page's text
                         ("None of these", "none"), ("i need more information.", "more"))
        for typed, key in typed_and_key:
            with self.subTest(typed=typed):
                self.assertEqual(answers.check(fields(option=typed), QUESTIONS, set()), ("ok", LETTERED, key))

    def test_reasons(self):
        cases = [(None, "not-the-form"), (fields(question="../../etc/passwd"), "unknown-question"),
                 (fields(question="no-such-question"), "unknown-question"), (fields(question="A" * 300), "unknown-question"),
                 (fields(option="Z"), "unknown-option"), (fields(option="A or B"), "unknown-option"),
                 (fields(option="Z. One."), "unknown-option"),
                 # The words are not the record's: option A was rewritten, or only a letter was typed.
                 (fields(option="A. What option A said last week."), "changed-option"),
                 (fields(option="A. Two."), "changed-option"), (fields(option="A"), "changed-option"),
                 (fields(option="b."), "changed-option"),
                 (fields(option="My answer is in my note"), "unknown-option"),
                 (fields(question="atlas-c-fuel", option="A. One."), "unknown-option"),
                 (fields(question="atlas-c-fuel", option="My answer is in my note"), "note-needed")]
        for given, reason in cases:
            with self.subTest(given=given):
                self.assertEqual(answers.check(given, QUESTIONS, set()), (reason, None, None))
        self.assertEqual(answers.check(fields(), QUESTIONS, {"2026-12-01-example"}), ("already-decided", None, None))
        self.assertEqual(answers.check(fields(question="atlas-c-fuel", option="My answer is in my note", note="Water."),
                                       QUESTIONS, set()), ("ok", OPEN_ENDED, "note"))

    def test_a_joiner_that_is_part_of_a_choice_counts_and_the_one_the_page_adds_does_not(self):
        person, laptop, glue = chr(0x1F9D1), chr(0x1F4BB), chr(0x200D)
        question = {"options": [{"key": "A", "text": f"Pair {person}{glue}{laptop} up."}]}
        self.assertEqual(answers.option_key(f"A. Pair {person}{glue}{laptop} up.", question), "A")
        self.assertEqual(answers.option_key(f"A.{JOINER} Pair {person}{glue}{laptop} up.{JOINER}", question), "A")
        # The same choice rewritten without the joiner is another choice: an answer to it does not move across.
        self.assertIsNone(answers.option_key(f"A. Pair {person}{laptop} up.", question))
        for other in (chr(0x200B), chr(0x200C), chr(0xFEFF)):
            self.assertIsNone(answers.option_key(f"A. Pair{other} {person}{glue}{laptop} up.", question), hex(ord(other)))

    def test_rewriting_an_option_stops_an_answer_to_its_old_words_counting(self):
        answer = fields(option="A. One.")
        self.assertEqual(answers.check(answer, QUESTIONS, set())[0], "ok")
        rewritten = {**LETTERED, "options": [{"key": "A", "text": "Something else entirely.", "recommended": True},
                                             LETTERED["options"][1]]}
        self.assertEqual(answers.check(answer, {rewritten["id"]: rewritten}, set()), ("changed-option", None, None))
        # An answer to the option that was not touched still counts.
        self.assertEqual(answers.check(fields(option="B. Two."), {rewritten["id"]: rewritten}, set())[0], "ok")

    def test_labels(self):
        self.assertEqual(answers.option_label("A", LETTERED), "A. One.")
        self.assertEqual(answers.option_label("none", LETTERED), "None of these")


class PeopleTests(unittest.TestCase):
    def test_triage_or_higher_is_the_team(self):
        for role in ("triage", "write", "maintain", "admin"):
            self.assertTrue(answers.is_team({"role_name": role, "permission": "read"}), role)
        self.assertTrue(answers.is_team({"role_name": "custom", "user": {"permissions": {"triage": True}}}))
        for nobody in (None, {}, {"role_name": "read", "permission": "read"}, {"role_name": "none"},
                       {"user": {"permissions": {"pull": True, "triage": False}}}, "admin", {"role_name": ["admin"]}):
            with self.subTest(nobody=nobody):
                self.assertFalse(answers.is_team(nobody))

    def test_only_admin_is_admin(self):
        self.assertTrue(answers.is_admin({"role_name": "admin"}))
        self.assertTrue(answers.is_admin({"role_name": "x", "user": {"permissions": {"admin": True}}}))
        for other in (None, {"role_name": "maintain"}, {"role_name": "write", "user": {"permissions": {"admin": False}}}):
            self.assertFalse(answers.is_admin(other))

    def test_only_a_404_means_not_a_collaborator(self):
        api = answers.GitHub("owner/repo")
        failures = {"stranger": "gh: Not Found (HTTP 404)", "limited": "gh: API rate limit exceeded (HTTP 403)",
                    "broken": "gh: Resource not accessible by integration (HTTP 403)"}

        def run(args, **_):
            login = args[2].split("/")[-2]
            if login in failures:
                raise subprocess.CalledProcessError(1, args, output="{}", stderr=failures[login])
            return subprocess.CompletedProcess(args, 0, stdout='{"role_name": "triage"}', stderr="")

        with patch.object(answers.subprocess, "run", side_effect=run):
            self.assertEqual(api.permission("anders"), {"role_name": "triage"})
            self.assertIsNone(api.permission("stranger"))
            for login in ("limited", "broken"):
                with self.assertRaises(subprocess.CalledProcessError):
                    api.permission(login)
            self.assertIsNone(api.permission("../not a name"))

    def test_author_must_look_like_a_github_name(self):
        self.assertEqual(answers.author({"user": {"login": "some-one"}}), "some-one")
        for bad in ({}, {"user": None}, {"user": {"login": "a b"}}, {"user": {"login": "../x"}}, {"user": {"login": 5}}):
            self.assertIsNone(answers.author(bad))

    def test_newest_answer_per_person_per_question_wins(self):
        rows = [{"number": 1, "author": "Anders", "question": "q1", "created_at": "2026-12-01T10:00:00Z"},
                {"number": 2, "author": "anders", "question": "q1", "created_at": "2026-12-02T10:00:00Z"},
                {"number": 3, "author": "anders", "question": "q2", "created_at": "2026-12-01T09:00:00Z"},
                {"number": 4, "author": "bjorn", "question": "q1", "created_at": "2026-12-01T11:00:00Z"}]
        self.assertEqual([a["number"] for a in answers.newest_per_person(rows)], [3, 4, 2])


class AddressTests(unittest.TestCase):
    def test_form_address_fills_every_field_and_nothing_else(self):
        url = answers.form_url("2026-12-01-example", "A", "Two words & a #tag?\nNext line")
        parts = urlsplit(url)
        self.assertEqual((parts.scheme, parts.netloc, parts.fragment), ("https", "github.com", ""))
        self.assertTrue(parts.path.endswith("/issues/new"))
        self.assertEqual(parse_qs(parts.query), {"template": ["decision-answer.yml"], "title": ["Answer: 2026-12-01-example"],
                                                 "question": ["2026-12-01-example"], "option": ["A"],
                                                 "note": ["Two words & a #tag?\nNext line"]})
        self.assertNotIn("note=", answers.form_url("q", "A", ""))

    def test_length_limit(self):
        self.assertFalse(answers.too_long(answers.form_url("2026-12-01-example", "A", "x" * 2000)))
        self.assertTrue(answers.too_long(answers.form_url("2026-12-01-example", "A", "é" * 2000)))

    def test_card_address(self):
        self.assertEqual(answers.card_url("atlas-c-fuel"),
                         "https://forged-sent.github.io/ForgedAndSentFitness/decide/#user-content-atlas-c-fuel")


class ReplyTests(unittest.TestCase):
    def test_says_a_thing_once(self):
        api = FakeGitHub()
        self.assertTrue(answers.reply_once(api, 5, "decide:thanks", "Thank you."))
        self.assertFalse(answers.reply_once(api, 5, "decide:thanks", "Thank you."))
        self.assertEqual(len(api.posted), 1)
        self.assertIn("<!-- decide:thanks -->", api.posted[0][1])

    def test_a_person_typing_the_marker_does_not_silence_the_reply(self):
        api = FakeGitHub([{"body": "<!-- decide:thanks -->", "user": {"type": "User", "login": "someone"}}])
        self.assertTrue(answers.reply_once(api, 5, "decide:thanks", "Thank you."))


class CaseCountsTests(unittest.TestCase):
    """A choice's wording is compared as written: "mM" and "mm" are different choices."""

    def test_an_answer_does_not_move_to_a_choice_reworded_only_in_its_capitals(self):
        question = {"id": "2026-12-01-units", "options": [{"key": "A", "text": "Use mM."}, {"key": "B", "text": "Use mm."}]}
        self.assertEqual(answers.option_key("A. Use mM.", question), "A")
        self.assertEqual(answers.option_key("A. Use mM", question), "A")           # the closing full stop is not part of the choice
        self.assertEqual(answers.option_key(f"A.  Use{JOINER} mM.", question), "A")   # what the page itself tidies
        self.assertIsNone(answers.option_key("A. Use mm.", question))
        self.assertEqual(answers.option_key("a. Use mM.", question), "A")          # the letter alone may be typed small
        self.assertIsNone(answers.option_key("a. use mm.", question))
        self.assertTrue(answers.names_a_letter("a. Use mm.", question))            # so the reply says the wording changed
        rewritten = {"id": "2026-12-01-units", "options": [{"key": "A", "text": "Use mm."}]}
        fields = {"question": rewritten["id"], "option": "A. Use mM.", "note": ""}
        self.assertEqual(answers.check(fields, {rewritten["id"]: rewritten}, set()), ("changed-option", None, None))
        # The two fixed choices are this project's own words and are matched as written too.
        self.assertEqual(answers.option_key(answers.SPECIAL[answers.NONE], question), answers.NONE)


if __name__ == "__main__":
    unittest.main()
