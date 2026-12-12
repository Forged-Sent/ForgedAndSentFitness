"""The notice that a question waits, and the weekly list. GitHub is a fake here; git is real."""
from datetime import date
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import answers
import notify
import people

ORG = "Forged-Sent"
CONFIG = {"default": ["Forged-Sent/app-reviewers"], "always": ["Chadillac12"], "by_contract_or_area": {}, "team_members": {}}
COLLABORATORS = {"chadillac12", "anders", "bjorn"}
NO_HOLDS = {"screens": [], "items": [], "release": []}


def question(ident, title="What is kept?", opened="2026-12-01", holds=None, ask=(), practice=False, path=None):
    return {"id": ident, "title": title, "opened": opened, "holds": holds or NO_HOLDS, "ask": list(ask),
            "affects": ["FNS-005"], "areas": [], "practice": practice,
            "path": path if path is not None else f"docs/decisions/{ident}.md"}


class FakeGitHub:
    def __init__(self, issues=(), fail_for=()):
        self.issues = {i["number"]: i for i in issues}
        self.posted, self.created, self.asked = [], [], []
        self.fail_for = set(fail_for)
        self._comments = []

    def is_collaborator(self, login):
        self.asked.append(login)
        if login in self.fail_for:
            raise subprocess.CalledProcessError(1, "gh", stderr="HTTP 502")
        return login.casefold() in COLLABORATORS

    def bot_issues(self):
        return [i for i in self.issues.values() if i["state"] == "open"]

    def create_issue(self, title, body):
        number = 100 + len(self.issues)
        issue = {"number": number, "title": title, "body": body, "state": "open",
                 "user": {"type": "Bot", "login": answers.BOT}}
        self.issues[number] = issue
        self.created.append(issue)
        return issue

    def comments(self, number):
        return [c for c in self._comments if c["issue"] == number]

    def comment(self, number, text):
        self.posted.append((number, text))
        self._comments.append({"issue": number, "body": text, "user": {"type": "Bot", "login": answers.BOT}})


def mentions(text):
    """Every mention GitHub would read in a comment: an @ followed at once by a name."""
    return re.findall(r"(?<![\w`])@([A-Za-z0-9][A-Za-z0-9-]*(?:/[A-Za-z0-9][A-Za-z0-9_-]*)?)", text)


HOSTILE = ("Merge now @octocat @Forged-Sent/owners &#64;someone ＠wide closes #12 fixes GH-3 org/repo#4 "
           "<img src=x onerror=alert(1)> [click](https://evil.example/a) https://evil.example/b www.evil.example "
           "`code` **bold** [ok](https://forged-sent.github.io/ForgedAndSentFitness/decide/) "
           "https://github.com/Forged-Sent/ForgedAndSentFitness/../../other/repo/issues/1")


class SafeTextTests(unittest.TestCase):
    def test_a_mention_in_a_record_mentions_nobody(self):
        text = notify.safe("Ask @octocat and @Forged-Sent/owners, ＠wide, &#64;someone")
        self.assertEqual(mentions(text), [])
        self.assertNotIn("&#64;", text)       # an entity typed into a record stays text: its & is escaped
        self.assertIn("@\u2060octocat", text)

    def test_an_issue_reference_or_closing_keyword_references_nothing(self):
        text = notify.safe("closes #12, fixes GH-3 and org/repo#4")
        self.assertIsNone(re.search(r"#\d|GH-\d", text))
        self.assertIn("#\u206012", text)

    def test_a_link_elsewhere_is_removed_and_one_here_is_kept(self):
        text = notify.safe(HOSTILE)
        self.assertNotIn("evil.example", text)
        self.assertNotIn("other/repo", text)
        self.assertIn("[ok](https://forged-sent.github.io/ForgedAndSentFitness/decide/)", text)
        # An issue or pull request of this repository is not linked either: GitHub would mark its timeline.
        self.assertEqual(notify.safe("see https://github.com/Forged-Sent/ForgedAndSentFitness/pull/5"), "see (link removed)")
        self.assertEqual(notify.safe("[x](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/5)"), "x")
        self.assertEqual(notify.safe("https://github.com/Forged-Sent/ForgedAndSentFitness/blob/main/AGENTS.md"),
                         "<https://github.com/Forged-Sent/ForgedAndSentFitness/blob/main/AGENTS.md>")
        for elsewhere in ("https://github.com/Forged-Sent/ForgedAndSentFitness.evil.example/x",
                          "https://github.com/Forged-Sent/ForgedAndSentFitness@evil.example",
                          "https://github.com/Forged-Sent/ForgedAndSentFitness/%2e%2e/x",
                          "javascript://forged-sent.github.io/ForgedAndSentFitness/"):
            with self.subTest(elsewhere=elsewhere):
                self.assertFalse(notify.allowed(elsewhere))

    def test_html_and_markdown_read_as_written(self):
        text = notify.safe("<b>hi</b> `x` *y* [z]")
        self.assertNotIn("<b>", text)
        self.assertIn("\\`x\\`", text)
        self.assertIn("\\*y\\*", text)
        self.assertIn("\\[z\\]", text)

    def test_inside_a_link_label_the_text_holds_no_link(self):
        text = notify.safe("[ok](https://forged-sent.github.io/ForgedAndSentFitness/decide/) and "
                           "https://forged-sent.github.io/ForgedAndSentFitness/", links=False)
        self.assertNotIn("](", text)
        self.assertNotIn("<https", text)

    def test_controls_that_reorder_text_and_commit_ids_are_neutral(self):
        text = notify.safe("abc\u202edef\u2066x\u2069 commit 1a2b3c4d5e6f")
        self.assertNotRegex(text, "[\u202a-\u202e\u2066-\u2069]")
        self.assertNotRegex(text, r"\b[0-9a-f]{7,}\b")
        self.assertIn("1a2b3c\u20604d5e6f", text)

    def test_a_placeholder_typed_into_a_record_forges_no_link(self):
        self.assertNotIn("evil", notify.safe("\ue0000\ue001 [a](https://evil.example)"))

    def test_a_long_title_is_cut(self):
        self.assertLessEqual(len(notify.safe("a" * 5000)), 700)


class Repository:
    """A real git repository with two commits, for what changed between them."""

    def __init__(self, folder: Path):
        self.root = folder
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.email", "test@example.invalid")
        self.git("config", "user.name", "Test")

    def git(self, *args):
        return subprocess.run(["git", *args], cwd=self.root, check=True, capture_output=True, text=True).stdout.strip()

    def write(self, ident, status):
        path = self.root / "docs/decisions" / f"{ident}.md"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(f"---\nkind: decision\ndecision_id: {ident}\ntitle: Q\nstatus: {status}\n---\n", encoding="utf-8")

    def commit(self):
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "c", "--allow-empty")
        return self.git("rev-parse", "HEAD")


class OpenedBetweenTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.repo = Repository(Path(self.folder.name))

    def tearDown(self):
        self.folder.cleanup()

    def test_new_open_records_and_records_that_changed_to_open(self):
        self.repo.write("2026-12-01-stays-open", "open")
        self.repo.write("2026-12-01-reopens", "decided")
        self.repo.write("2026-12-01-closes", "open")
        before = self.repo.commit()
        self.repo.write("2026-12-01-reopens", "open")
        self.repo.write("2026-12-01-closes", "decided")
        self.repo.write("2026-12-05-new", "open")
        self.repo.write("2026-12-05-new-decided", "decided")
        (self.repo.root / "docs/decisions/README.md").write_text("status: open\n", encoding="utf-8")
        after = self.repo.commit()
        self.assertEqual(notify.opened_between(self.repo.root, before, after),
                         ["2026-12-01-reopens", "2026-12-05-new"])

    def test_a_renamed_record_that_stayed_open_is_not_new(self):
        self.repo.write("2026-12-01-kept", "open")
        before = self.repo.commit()
        self.repo.git("mv", "docs/decisions/2026-12-01-kept.md", "docs/decisions/2026-12-01-kept-renamed.md")
        text = (self.repo.root / "docs/decisions/2026-12-01-kept-renamed.md").read_text(encoding="utf-8")
        (self.repo.root / "docs/decisions/2026-12-01-kept-renamed.md").write_text(text, encoding="utf-8")
        after = self.repo.commit()
        self.assertEqual(notify.opened_between(self.repo.root, before, after), [])

    def test_a_commit_that_cannot_be_read_says_nothing_on_a_guess(self):
        self.repo.write("2026-12-01-a", "open")
        after = self.repo.commit()
        for before in ("0" * 40, "f" * 40, "not-a-sha", ""):
            with self.subTest(before=before), self.assertRaises(ValueError):
                notify.opened_between(self.repo.root, before, after)


class OpenedTests(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.repo = Repository(Path(self.folder.name))
        self.repo.write("2026-12-01-old", "open")
        self.before = self.repo.commit()
        self.repo.write("2026-12-05-what-is-kept", "open")
        self.repo.write("2026-12-05-lunch", "open")
        self.after = self.repo.commit()
        holds = {"screens": [{"id": "launch", "label": "App start"}],
                 "items": [{"screen": "train", "screenLabel": "Train", "label": "x"}], "release": ["Backups"]}
        self.data = {"questions": [question("2026-12-05-what-is-kept", title="What is kept? " + HOSTILE, holds=holds),
                                   question("2026-12-05-lunch", title="Lunch?", practice=True),
                                   question("2026-12-01-old", title="Old")]}

    def tearDown(self):
        self.folder.cleanup()

    def run_opened(self, api, data=None, config=CONFIG):
        return notify.opened(api, self.repo.root, self.before, self.after, load=lambda: data or self.data, config=config)

    def test_one_comment_names_each_question_and_mentions_each_person_once(self):
        api = FakeGitHub()
        result = self.run_opened(api)
        self.assertIn("posted 1 comment", result)
        self.assertEqual(len(api.created), 1)
        self.assertEqual(api.created[0]["title"], notify.TITLE)
        self.assertIn("Answer on the Decide page, not here", api.created[0]["body"])
        self.assertEqual(mentions(api.created[0]["body"]), [])
        [(number, text)] = api.posted
        self.assertEqual(number, api.created[0]["number"])
        self.assertIn(answers.card_url("2026-12-05-what-is-kept"), text)
        self.assertIn(answers.card_url("2026-12-05-lunch"), text)
        self.assertNotIn("Old", text)
        self.assertIn("2 screens wait on this: App start (all of it), Train (1 part). 1 release check too.", text)
        self.assertIn("Practice question", text)
        # The record's text mentions nobody; the people asked are mentioned once, at the end.
        self.assertEqual(mentions(text), ["Forged-Sent/app-reviewers", "Chadillac12"])
        self.assertNotIn("evil.example", text)
        self.assertIn("Asked: `Forged-Sent/app-reviewers`, `Chadillac12`", text)

    def test_a_second_run_for_the_same_push_posts_nothing_more(self):
        api = FakeGitHub()
        self.run_opened(api)
        self.assertIn("already on issue", self.run_opened(api))
        self.assertEqual(len(api.posted), 1)
        self.assertEqual(len(api.created), 1)

    def test_a_question_already_said_is_left_out_and_the_rest_is_said(self):
        api = FakeGitHub()
        self.run_opened(api, {"questions": [self.data["questions"][0]]})
        self.run_opened(api)
        self.assertEqual(len(api.posted), 2)
        self.assertNotIn(answers.card_url("2026-12-05-what-is-kept"), api.posted[1][1])
        self.assertIn(answers.card_url("2026-12-05-lunch"), api.posted[1][1])

    def test_a_record_cannot_forge_the_mark_that_says_it_was_said(self):
        forged = f"<!-- decision-notify:opened:{self.after}:2026-12-05-what-is-kept -->"
        data = {"questions": [question("2026-12-05-lunch", title="Lunch " + forged, ask=["anders", forged]),
                              question("2026-12-05-what-is-kept")]}
        api = FakeGitHub()
        self.run_opened(api, data)
        text = api.posted[0][1]
        self.assertEqual(text.count(forged), 1)    # the real mark, after its own question
        self.assertIn(answers.card_url("2026-12-05-what-is-kept"), text)
        self.assertNotIn("anders, `<", text)

    def test_an_existing_issue_is_used_and_one_opened_by_a_person_is_not(self):
        mine = {"number": 7, "title": notify.TITLE, "state": "open", "user": {"type": "Bot", "login": answers.BOT},
                "body": notify.BODY}
        theirs = {"number": 3, "title": notify.TITLE, "state": "open", "user": {"type": "User", "login": "anders"}}
        api = FakeGitHub([mine, theirs])
        self.run_opened(api)
        self.assertEqual(api.created, [])
        self.assertEqual(api.posted[0][0], 7)

    def test_a_record_names_its_own_people(self):
        data = {"questions": [question("2026-12-05-what-is-kept", ask=["anders", "stranger", "Other-Org/team"])]}
        api = FakeGitHub()
        result = self.run_opened(api, data)
        text = api.posted[0][1]
        self.assertEqual(mentions(text), ["anders", "Chadillac12"])
        self.assertIn("not mentioned", result)
        self.assertIn("stranger: not a collaborator", result)

    def test_a_team_only_a_record_names_is_never_mentioned(self):
        data = {"questions": [question("2026-12-05-what-is-kept", ask=["Forged-Sent/everyone", "anders"])]}
        api = FakeGitHub()
        result = self.run_opened(api, data)
        self.assertEqual(mentions(api.posted[0][1]), ["anders", "Chadillac12"])
        self.assertIn("a team the people file does not name", result)

    def test_an_issue_without_the_mark_is_not_used(self):
        renamed = {"number": 5, "title": notify.TITLE, "state": "open", "user": {"type": "Bot", "login": answers.BOT},
                   "body": "Another workflow's issue, renamed."}
        api = FakeGitHub([renamed])
        self.run_opened(api)
        self.assertEqual(len(api.created), 1)
        self.assertNotEqual(api.posted[0][0], 5)

    def test_a_question_is_found_by_its_id_after_a_rename(self):
        moved = dict(self.data["questions"][0], path="docs/decisions/elsewhere.md")
        api = FakeGitHub()
        self.run_opened(api, {"questions": [moved]})
        self.assertIn(answers.card_url("2026-12-05-what-is-kept"), api.posted[0][1])

    def test_a_name_github_cannot_check_is_not_mentioned(self):
        api = FakeGitHub(fail_for={"Chadillac12"})
        self.run_opened(api)
        self.assertEqual(mentions(api.posted[0][1]), ["Forged-Sent/app-reviewers"])

    def test_team_members_listed_in_the_file_are_mentioned_in_place_of_the_team(self):
        config = {**CONFIG, "team_members": {"Forged-Sent/app-reviewers": ["anders", "bjorn"]}}
        api = FakeGitHub()
        self.run_opened(api, config=config)
        self.assertEqual(mentions(api.posted[0][1]), ["anders", "bjorn", "Chadillac12"])

    def test_nothing_is_said_when_no_record_opened_or_it_closed_again(self):
        api = FakeGitHub()
        self.assertIn("no longer open", self.run_opened(api, {"questions": [question("2026-12-01-old")]}))
        self.assertIn("nothing said", notify.opened(api, self.repo.root, self.after, self.after, load=lambda: self.data,
                                                    config=CONFIG))
        self.assertEqual(api.posted, [])
        self.assertEqual(api.created, [])

    def test_a_long_notice_is_split_and_each_part_mentions_its_people_once(self):
        many = [question(f"2026-12-05-q{n}", title=f"Question {n} " + "x" * 500, ask=["anders"] if n % 2 else [])
                for n in range(300)]
        for item in many:
            self.repo.write(item["id"], "open")
        after = self.repo.commit()
        api = FakeGitHub()
        notify.opened(api, self.repo.root, self.after, after, load=lambda: {"questions": many}, config=CONFIG)
        self.assertGreater(len(api.posted), 1)
        for index, (_, text) in enumerate(api.posted, start=1):
            self.assertLessEqual(len(text), notify.LIMIT)
            self.assertIn(f"(part {index} of {len(api.posted)})", text)
            found = mentions(text)
            self.assertEqual(len(found), len({name.casefold() for name in found}))
        everything = "".join(text for _, text in api.posted)
        for item in many:
            self.assertIn(answers.card_url(item["id"]), everything)


class SplitTests(unittest.TestCase):
    def test_names_in_another_case_in_another_part_are_still_mentioned_once_each(self):
        many = [question(f"2026-12-05-q{n}", title="x" * 500, ask=["Anders" if n % 2 else "anders"]) for n in range(400)]
        api = FakeGitHub()
        notice = notify.Notice(CONFIG, api, ORG)
        notice.prepare(many)
        texts = notify.comments("head", [(notify.block_opened(q, notice), q) for q in many], notice, "\n\n",
                                notify.marker("opened", "a" * 40, "comment"))
        self.assertGreater(len(texts), 1)
        for text in texts:
            self.assertLessEqual(len(text), notify.LIMIT)
            self.assertTrue(text.endswith(" -->"))
            found = [name.casefold() for name in mentions(text)]
            self.assertIn("anders", found)
            self.assertEqual(len(found), len(set(found)))

    def test_a_long_list_of_names_is_cut(self):
        api = FakeGitHub()
        item = question("2026-12-05-q", ask=[f"name{n}" for n in range(60)])
        notice = notify.Notice(CONFIG, api, ORG)
        self.assertTrue(notice.names_line(item).endswith("and 41 more"))


class ListedTests(unittest.TestCase):
    TODAY = date(2026, 12, 7)

    def data(self):
        return {"questions": [question("atlas-c-help", title="Help", opened="", path=None),
                              question("2026-11-30-w1", title="Two phones", opened="2026-11-30"),
                              question("2026-12-05-new", title="New", opened="2026-12-05"),
                              question("2026-12-02-practice-question", title="Lunch", practice=True)]}

    def test_every_open_question_oldest_first_with_its_age_and_people(self):
        api = FakeGitHub()
        result = notify.listed(api, Path("."), self.TODAY, scheduled=True, load=self.data, config=CONFIG)
        self.assertIn("posted 1 comment", result)
        text = api.posted[0][1]
        self.assertLess(text.index("Two phones"), text.index("New"))
        self.assertLess(text.index("New"), text.index("Help"))
        self.assertIn("open 7 days, since 2026-11-30", text)
        self.assertIn("open 2 days, since 2026-12-05", text)
        self.assertIn("opened on a date no record gives", text)
        self.assertNotIn("Lunch", text)
        self.assertIn("**3 questions are open on the Decide page**, as of 2026-12-07", text)
        self.assertEqual(mentions(text), ["Forged-Sent/app-reviewers", "Chadillac12"])
        # Each line links its own card and nothing else.
        for line in (line for line in text.split("\n") if line.startswith("- [")):
            self.assertEqual(len(re.findall(r"\]\(", line)), 1, line)

    def test_a_future_date_is_not_a_negative_age(self):
        self.assertEqual(notify.age("2027-01-01", self.TODAY), 0)
        self.assertIsNone(notify.age("", self.TODAY))

    def test_a_scheduled_list_is_posted_once_a_day_and_one_asked_for_by_hand_always(self):
        api = FakeGitHub()
        notify.listed(api, Path("."), self.TODAY, scheduled=True, load=self.data, config=CONFIG)
        notify.listed(api, Path("."), self.TODAY, scheduled=True, load=self.data, config=CONFIG)
        self.assertEqual(len(api.posted), 1)
        notify.listed(api, Path("."), self.TODAY, scheduled=False, load=self.data, config=CONFIG, run="1")
        notify.listed(api, Path("."), self.TODAY, scheduled=False, load=self.data, config=CONFIG, run="2")
        self.assertEqual(len(api.posted), 3)

    def test_a_list_that_stopped_part_way_posts_only_what_is_missing(self):
        many = {"questions": [question(f"2026-11-{n % 28 + 1:02d}-q{n}", title="x" * 290, opened=f"2026-11-{n % 28 + 1:02d}")
                              for n in range(400)]}
        api = FakeGitHub()
        failing = {"left": 1}
        real = api.comment

        def flaky(number, text):
            if failing["left"] == 0:
                raise RuntimeError("HTTP 502")
            failing["left"] -= 1
            real(number, text)

        api.comment = flaky
        with self.assertRaises(RuntimeError):
            notify.listed(api, Path("."), self.TODAY, scheduled=True, load=lambda: many, config=CONFIG)
        self.assertEqual(len(api.posted), 1)
        api.comment = real
        notify.listed(api, Path("."), self.TODAY, scheduled=True, load=lambda: many, config=CONFIG)
        marks = [text.rsplit("\n", 1)[-1] for _, text in api.posted]
        self.assertGreater(len(marks), 1)
        self.assertEqual(len(marks), len(set(marks)))

    def test_area_notes_are_neither_listed_nor_counted(self):
        # An Atlas item with no record and no choices has no Post button: nobody can answer it,
        # so the weekly list neither asks for it nor counts it.
        api = FakeGitHub()
        note = {**question("atlas-c-fuel", title="Fuel, the area", opened="", path=None), "kind": "atlas", "options": []}
        data = {"questions": self.data()["questions"] + [note]}
        notify.listed(api, Path("."), self.TODAY, scheduled=True, load=lambda: data, config=CONFIG)
        text = "\n".join(body for _, body in api.posted)
        self.assertNotIn("Fuel, the area", text)
        self.assertIn("**3 questions are open on the Decide page**", text)
        only_notes = {"questions": [note, question("2026-12-02-practice-question", practice=True)]}
        quiet = FakeGitHub()
        self.assertIn("no question is open", notify.listed(quiet, Path("."), self.TODAY, scheduled=True,
                                                           load=lambda: only_notes, config=CONFIG))
        self.assertEqual(quiet.posted, [])

    def test_nothing_is_posted_when_nothing_is_open(self):
        api = FakeGitHub()
        only_practice = {"questions": [question("2026-12-02-practice-question", practice=True)]}
        self.assertIn("no question is open", notify.listed(api, Path("."), self.TODAY, scheduled=True,
                                                         load=lambda: only_practice, config=CONFIG))
        self.assertEqual(api.posted, [])
        self.assertEqual(api.created, [])


class HoldsTextTests(unittest.TestCase):
    def test_words_match_the_decide_page(self):
        self.assertEqual(notify.holds_text(NO_HOLDS), "No screen waits on this yet.")
        self.assertEqual(notify.holds_text({"screens": [{"id": "a", "label": "Help"}], "items": [], "release": []}),
                         "1 screen waits on this: Help (all of it).")


class ThisRepositoryTests(unittest.TestCase):
    def test_the_notice_reads_the_questions_and_people_of_this_branch(self):
        root = Path(__file__).resolve().parents[2]
        config = people.load(root)
        api = FakeGitHub()
        result = notify.listed(api, root, date(2026, 12, 7), scheduled=True, config=config)
        self.assertIn("posted 1 comment", result)
        self.assertEqual(mentions(api.posted[0][1]), ["Forged-Sent/app-reviewers", "Chadillac12"])


if __name__ == "__main__":
    unittest.main()
