"""An accepted answer becomes a change to one record and a pull request. GitHub is a fake
here; git is real, in a temporary repository whose ``origin`` is a folder beside it."""
import copy
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
import io
import json
from unittest.mock import patch

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "site"))
sys.path.insert(0, str(HERE.parent / "architecture"))
import answers
import decisions as validator
import questions as question_source
import record
import records
from test_reply import FakeGitHub, HOSTILE, ROLES, body, issue
import test_page_flow as atlas_tests   # the Atlas tests' own small Atlas, for a checkout that has one

TODAY = "2026-12-04"
REPOSITORY = "Forged-Sent/ForgedAndSentFitness"
W1_ID = "2026-11-30-two-phones"
W1_PATH = f"docs/decisions/{W1_ID}.md"
FENCE = "`" * 3
W1_TEXT = f"""---
kind: decision
decision_id: {W1_ID}
title: What happens when two phones change one workout?
status: open
decided_on:
decided_by: maintainer
recorded_from: S4a contract revision of 2026-11-30
affects: FNS-005
supersedes: none
---

## Question

Two phones change the same workout without seeing each other. What happens?

- **A.** The later change wins, field by field. Claude's pick.
- **B.** Both versions are kept and he chooses.

## Answer

Not answered yet.

## Consequences

The S4a tasks contract waits on this.

## Source

S4a contract revision of 2026-11-30.
"""
A = "A. The later change wins, field by field."
HOLDS = {"screens": [{"id": "log", "label": "Workout log"}], "items": [{"screen": "log", "screenLabel": "Workout log", "label": "Sync"}],
         "release": [], "contracts": ["FNS-005"], "rows": [], "prompts": []}
W1 = {"id": W1_ID, "kind": "record", "title": "What happens when two phones change one workout?", "path": W1_PATH, "practice": False,
      "aliases": [], "blockers": ["w1"], "detail": "", "holds": HOLDS,
      "affected": [{"kind": "contract", "id": "FNS-005", "path": "docs/features/offline-sync/requirements.md", "label": "FNS-005 Offline sync"}],
      "options": [{"key": "A", "text": "The later change wins, field by field.", "recommended": True},
                  {"key": "B", "text": "Both versions are kept and he chooses.", "recommended": False}]}
FUEL = {"id": "atlas-c-fuel", "kind": "atlas", "title": "What does Fuel track first?", "path": None, "practice": False, "aliases": [],
        "blockers": ["c-fuel"], "detail": "Meals, water or both, and what the first screen shows.", "options": [],
        "holds": {"screens": [], "items": [], "release": [], "contracts": [], "rows": [], "prompts": []}, "affected": []}
DONE = {"id": "2026-11-28-rest-timer", "title": "What starts a rest?", "aliases": ["atlas-rest"]}
DATA = {"questions": [W1, FUEL], "decided": [DONE]}
ACCEPTED = ("decision-answer", "decision-accepted")


def labeled(actor, at="2026-12-04T09:00:00Z", name="decision-accepted", ident=1):
    return {"id": ident, "event": "labeled", "label": {"name": name}, "actor": {"login": actor}, "created_at": at}


class Api(FakeGitHub):
    repository = REPOSITORY
    origin = None   # the repository a test pushes to: main is read from it, as GitHub would say it

    def __init__(self, *issues, events=(), pulls=(), branches=(), refuse_pull=False, **more):
        super().__init__(*issues, **more)
        self._events, self.pulls, self.branches, self.refuse_pull = list(events), list(pulls), set(branches), refuse_pull
        self.created, self.made = [], []

    def events(self, number):
        return self._events

    def open_pulls(self):
        return self.pulls

    def main_sha(self):
        return git(Api.origin, "rev-parse", "main").strip()

    def edit_times(self, number):
        found = self.issues[number]
        return {"createdAt": found["created_at"], "lastEditedAt": found.get("edited_at")}

    def create_branch(self, branch, sha):
        # As GitHub does it: made if there is none by that name, refused otherwise.
        if branch in self.branches:
            return False
        self.branches.add(branch)
        self.made.append((branch, sha))
        if Api.origin:
            # At that commit, in the repository the test then pushes to: the push that follows moves a branch that exists.
            git(Api.origin, "update-ref", f"refs/heads/{branch}", sha)
        return True

    def create_pull(self, head, title, text):
        if self.refuse_pull:
            raise subprocess.CalledProcessError(1, "gh", stderr="HTTP 403: GitHub Actions is not permitted to create or approve pull requests")
        self.created.append({"head": head, "title": title, "body": text})
        return {"number": 200 + len(self.created)}


def unlabeled(actor, at, ident=9):
    return {**labeled(actor, at, ident=ident), "event": "unlabeled"}


def plan(api, number=7, action="labeled", label="decision-accepted", data=DATA, sender="Chadillac12", load=None):
    return record.plan(api, number, action, label, sender, load or (lambda: copy.deepcopy(data) if data is not DATA else DATA),
                       sleep=lambda s: None)


def git(root, *args):
    return subprocess.run(["git", *args], cwd=root, check=True, capture_output=True, text=True, encoding="utf-8").stdout


class Repository(unittest.TestCase):
    """A checkout of main with one open record and one other file, and somewhere to push."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
        self.addCleanup(folder.cleanup)
        seed, self.root, origin = Path(folder.name) / "seed", Path(folder.name) / "main", Path(folder.name) / "origin.git"
        (seed / "docs/decisions").mkdir(parents=True)
        (seed / W1_PATH).write_text(W1_TEXT, encoding="utf-8", newline="\n")
        (seed / "README.md").write_text("Not a record.\n", encoding="utf-8", newline="\n")
        for path, text in self.seed_files().items():
            (seed / path).parent.mkdir(parents=True, exist_ok=True)
            (seed / path).write_text(text, encoding="utf-8", newline="\n")
        git(seed.parent, "init", "--quiet", "--bare", str(origin))
        git(seed, "init", "--quiet", "--initial-branch=main")
        git(seed, "config", "core.autocrlf", "false")
        git(seed, "add", "-A")
        for message in ("start", "second"):
            git(seed, "-c", "user.name=t", "-c", "user.email=t@example.invalid", "-c", "commit.gpgsign=false", "commit", "--quiet", "--allow-empty", "-m", message)
        git(seed, "push", "--quiet", str(origin), "main")
        # The checkout the workflow makes: main only, without its history, and no credential.
        git(seed.parent, "-c", "core.autocrlf=false", "clone", "--quiet", "--depth", "1", "--branch", "main", origin.as_uri(), "main")
        self.assertEqual(git(self.root, "rev-list", "--count", "HEAD").strip(), "1")
        self.origin = Api.origin = origin
        self.addCleanup(setattr, Api, "origin", None)

    def seed_files(self):
        """More files for main, by path. None here."""
        return {}

    def move_main(self):
        """Someone merges to main: one more commit there, after this checkout was made."""
        new = git(self.origin, "-c", "user.name=t", "-c", "user.email=t@example.invalid", "commit-tree", "-m", "merged meanwhile", "-p", "main", "main^{tree}").strip()
        git(self.origin, "update-ref", "refs/heads/main", new)

    def pushed(self):
        return sorted(line.split("refs/heads/")[1] for line in git(self.origin, "for-each-ref", "--format=%(refname)").split())

    def go(self, api, number=7, action="labeled"):
        result = plan(api, number, action)
        self.assertEqual(result["kind"], "go", result)
        return result

    def record(self, api, number=7, action="labeled", confirm=True):
        return record.record(api, self.root, self.go(api, number, action), TODAY, "",
                             confirm=(lambda read: plan(api, number, action, load=read)) if confirm else None)


class PlanTests(unittest.TestCase):
    def good(self, **more):
        return Api(issue(text=body(W1_ID, A), labels=ACCEPTED), events=[labeled("Chadillac12")], **more)

    def test_a_team_answer_the_maintainer_labelled_is_to_be_recorded(self):
        result = plan(self.good())
        self.assertEqual((result["kind"], result["login"], result["own"], result["key"], result["question"]["id"]),
                         ("go", "anders", False, "A", W1_ID))

    def test_the_maintainers_own_answer_needs_no_label(self):
        api = Api(issue(login="Chadillac12", text=body(W1_ID, A)))
        result = plan(api, action="opened", label="")
        self.assertEqual((result["kind"], result["own"]), ("go", True))
        # Anyone else's new answer waits for him, and nothing is said here.
        api = Api(issue(text=body(W1_ID, A)))
        self.assertEqual(plan(api, action="opened", label="")["kind"], "ignore")
        self.assertEqual(api.posted, [])

    def test_a_name_like_his_without_his_role_is_nobody(self):
        roles = {**ROLES, "Chadillac12": ROLES["anders"]}
        api = Api(issue(login="Chadillac12", text=body(W1_ID, A)), roles=roles)
        self.assertEqual(plan(api, action="opened", label="")["kind"], "ignore")

    def test_a_label_added_by_anyone_but_the_maintainer_records_nothing(self):
        roles = {**ROLES, "second-admin": ROLES["Chadillac12"]}
        # A colleague, a stranger, someone unknown, and another admin of the repository.
        for actor in ("anders", "stranger", "nobody-known", "second-admin", ""):
            api = Api(issue(text=body(W1_ID, A), labels=ACCEPTED), events=[labeled(actor or "anders")], roles=roles)
            result = plan(api, sender=actor)
            self.assertEqual((result["kind"], result["marker"]), ("refuse", "decide-record:not-admin"), actor)
            self.assertIn("Only Chad can accept an answer", result["text"])

    def test_his_name_without_the_admin_role_accepts_nothing(self):
        api = Api(issue(text=body(W1_ID, A), labels=ACCEPTED), events=[labeled("Chadillac12")], roles={**ROLES, "Chadillac12": ROLES["anders"]})
        self.assertEqual(plan(api)["marker"], "decide-record:not-admin")

    def test_a_run_someone_else_started_cannot_borrow_his_later_label(self):
        # A colleague adds the label (this run), then the maintainer takes it off and adds it himself.
        events = [labeled("anders", "2026-12-04T09:00:00Z", ident=1), unlabeled("Chadillac12", "2026-12-04T09:01:00Z", ident=2),
                  labeled("Chadillac12", "2026-12-04T09:02:00Z", ident=3)]
        api = Api(issue(text=body(W1_ID, A), labels=ACCEPTED), events=events)
        self.assertEqual(plan(api, sender="anders")["marker"], "decide-record:not-admin")
        # His own run, for his own label, goes on.
        self.assertEqual(plan(api)["kind"], "go")

    def test_a_label_he_added_that_someone_else_put_back_is_not_his(self):
        events = [labeled("Chadillac12", "2026-12-04T09:00:00Z", ident=1), unlabeled("anders", "2026-12-04T09:05:00Z", ident=2),
                  labeled("anders", "2026-12-04T09:05:30Z", ident=3), labeled("Chadillac12", "2026-12-04T09:06:00Z", name="question", ident=4)]
        api = Api(issue(text=body(W1_ID, A), labels=ACCEPTED), events=events)
        self.assertEqual(plan(api)["marker"], "decide-record:not-admin")
        # In whatever order GitHub lists them.
        api = Api(issue(text=body(W1_ID, A), labels=ACCEPTED), events=list(reversed(events)))
        self.assertEqual(plan(api)["marker"], "decide-record:not-admin")

    def test_a_label_github_shows_as_removed_or_does_not_show_records_nothing(self):
        gone = [labeled("Chadillac12", "2026-12-04T09:00:00Z", ident=1), unlabeled("anders", "2026-12-04T09:05:00Z", ident=2)]
        for events in ([], gone, [labeled("Chadillac12", at="yesterday")]):
            api = Api(issue(text=body(W1_ID, A), labels=ACCEPTED), events=events)
            with self.assertRaises(record.Refused):
                plan(api)
            self.assertEqual(api.posted, [])

    def test_an_answer_changed_after_he_accepted_it_records_nothing(self):
        when = "2026-12-04T09:00:00Z"
        for edited_at, kind in (("2026-12-04T09:00:01Z", "refuse"), (when, "refuse"), ("2026-12-05T00:00:00Z", "refuse"),
                                ("2026-12-04T08:59:59Z", "go"), (None, "go")):
            api = Api(issue(text=body(W1_ID, A), labels=ACCEPTED, edited_at=edited_at), events=[labeled("Chadillac12", when)])
            result = plan(api)
            self.assertEqual(result["kind"], kind, edited_at)
            if kind == "refuse":
                self.assertEqual(result["marker"], "decide-record:edited")
                self.assertIn("take the label `decision-accepted` off and add it again", result["text"])
        # He reads it again and adds the label again: that later label covers the edit.
        events = [labeled("Chadillac12", when, ident=1), unlabeled("Chadillac12", "2026-12-04T09:10:00Z", ident=2),
                  labeled("Chadillac12", "2026-12-04T09:10:05Z", ident=3)]
        api = Api(issue(text=body(W1_ID, A), labels=ACCEPTED, edited_at="2026-12-04T09:05:00Z"), events=events)
        self.assertEqual(plan(api)["kind"], "go")

    def test_his_own_answer_changed_after_he_posted_it_records_nothing(self):
        made = issue(login="Chadillac12", text=body(W1_ID, A))
        for edited_at, kind in ((None, "go"), (made["created_at"], "refuse"), ("2026-12-03T10:05:00Z", "refuse")):
            api = Api({**made, "edited_at": edited_at})
            self.assertEqual(plan(api, action="opened", label="")["kind"], kind, edited_at)
        # He can still accept his own edited answer as it reads now, with the label, like anyone's.
        own = {**made, "edited_at": "2026-12-03T10:05:00Z", "labels": [{"name": name} for name in ACCEPTED]}
        self.assertEqual(plan(Api(own, events=[labeled("Chadillac12", "2026-12-03T10:06:00Z")]))["kind"], "go")
        # An issue under his name that someone else's event started is not his answer.
        self.assertEqual(plan(Api(made), action="opened", label="", sender="anders")["kind"], "ignore")

    def test_the_second_job_records_only_the_text_and_the_question_the_first_job_checked(self):
        first = plan(self.good())
        handed = record.mark(first)
        self.assertRegex(handed, r"\A[0-9a-f]{64}:[0-9a-f]{64}\Z")
        self.assertIsNone(record.accepted_as_read(handed, plan(self.good())))
        # The answer's text changed between the two jobs.
        other = plan(Api(issue(text=body(W1_ID, A, "A note."), labels=ACCEPTED), events=[labeled("Chadillac12")]))
        self.assertIs(record.accepted_as_read(handed, other), record.EDITED)
        # The question changed on main between the two jobs, under the same name and with the chosen words as they were.
        for change in ({"title": "What happens when three phones change one workout?"}, {"detail": "Only when he is offline."},
                       {"wording": "a condition past what a card shows was rewritten"},
                       {"options": [W1["options"][0], {**W1["options"][1], "text": "Both are kept."}]},
                       {"options": W1["options"] + [{"key": "C", "text": "Neither.", "recommended": False}]}):
            again = plan(self.good(), data={"questions": [{**W1, **change}, FUEL], "decided": [DONE]})
            self.assertEqual((again["kind"], again["digest"]), ("go", first["digest"]), change)
            self.assertIs(record.accepted_as_read(handed, again), record.QUESTION_CHANGED, change)
            self.assertFalse(record.same(first, again))
        for bad in ("", first["digest"], handed + "\n", handed.upper() if handed != handed.upper() else "", "x" * 64 + ":" + "y" * 64,
                    handed + ":more", None):
            self.assertIs(record.accepted_as_read(bad, first), record.EDITED, bad)
        self.assertIn("decide-record:question-changed", record.QUESTION_CHANGED["marker"])

    def test_the_mark_of_the_text_changes_with_the_text(self):
        first = plan(self.good())
        self.assertRegex(first["digest"], r"\A[0-9a-f]{64}\Z")
        self.assertEqual(plan(self.good())["digest"], first["digest"])
        other = plan(Api(issue(text=body(W1_ID, A, "A note."), labels=ACCEPTED), events=[labeled("Chadillac12")]))
        self.assertNotEqual(other["digest"], first["digest"])
        self.assertTrue(record.same(first, plan(self.good())))
        for different in (other, {"kind": "refuse"}, {"kind": "ignore"}, {**first, "key": "B"}, {**first, "login": "someone"},
                          {**first, "question": {"id": "another"}}):
            self.assertFalse(record.same(first, different))

    def test_another_label_or_a_label_since_removed_is_nothing(self):
        api = Api(issue(text=body(W1_ID, A), labels=ACCEPTED), events=[labeled("Chadillac12")])
        self.assertEqual(plan(api, label="question")["kind"], "ignore")
        api = Api(issue(text=body(W1_ID, A)), events=[labeled("Chadillac12")])
        self.assertEqual(plan(api)["kind"], "ignore")
        for other in (issue(text=body(W1_ID, A), labels=("decision-accepted",)), issue(text=body(W1_ID, A), labels=ACCEPTED, state="closed"),
                      issue(text=body(W1_ID, A), labels=ACCEPTED, pull_request={})):
            self.assertEqual(plan(Api(other, events=[labeled("Chadillac12")]))["kind"], "ignore")

    def test_an_answer_from_outside_the_team_is_refused_even_when_he_labels_it(self):
        for login in ("stranger", "nobody-known"):
            api = Api(issue(login=login, text=body(W1_ID, A), labels=ACCEPTED), events=[labeled("Chadillac12")])
            result = plan(api, data=None)   # the questions are never read for it
            self.assertEqual((result["kind"], result["marker"]), ("refuse", "decide-record:not-on-the-team"))

    def test_a_question_already_decided_is_refused_with_its_record(self):
        for name in ("2026-11-28-rest-timer", "atlas-rest"):
            api = Api(issue(text=body(name, "A. Anything."), labels=ACCEPTED), events=[labeled("Chadillac12")])
            result = plan(api)
            self.assertEqual(result["marker"], "decide-record:already-decided:2026-11-28-rest-timer")
            self.assertIn("decisions/2026-11-28-rest-timer", result["text"])

    def test_an_answer_that_no_longer_matches_main_is_refused(self):
        for text, status in ((body(W1_ID, "C. Something else."), "unknown-option"), (body(W1_ID, "A. The later change wins."), "changed-option"),
                             (body("no-such-question", A), "unknown-question"), ("Just some words.", "not-the-form"),
                             (body("atlas-c-fuel", "My answer is in my note"), "note-needed"), (body(W1_ID, "A"), "changed-option")):
            api = Api(issue(text=text, labels=ACCEPTED), events=[labeled("Chadillac12")])
            result = plan(api)
            self.assertEqual((result["kind"], result["marker"]), ("refuse", f"decide-record:{status}"), text)
            # A refusal is this script's own words: nothing typed is repeated.
            self.assertNotIn("Something else", result["text"])

    def test_an_answer_to_a_question_still_in_a_pull_request_waits_for_the_merge(self):
        from test_reply import PENDING_ID, a_pull
        api = Api(issue(text=body(PENDING_ID, "C. It is not stored."), labels=ACCEPTED), events=[labeled("Chadillac12")],
                  pulls=[a_pull(175)])
        result = plan(api)
        self.assertEqual((result["kind"], result["marker"]), ("refuse", f"decide-record:pending:{PENDING_ID}"))
        self.assertIn("still in pull request #175", result["text"])
        self.assertIn("once that pull request merges", result["text"])

    def test_an_older_answer_from_someone_with_a_newer_one_is_refused(self):
        older, newer = issue(7, text=body(W1_ID, A), labels=ACCEPTED), issue(9, text=body(W1_ID, "B. Both versions are kept and he chooses."))
        result = plan(Api(older, newer, events=[labeled("Chadillac12")]))
        self.assertEqual(result["marker"], "decide-record:replaced:9")
        self.assertIn("#9", result["text"])
        # The newer one can be accepted, and a newer answer that would not count replaces nothing.
        self.assertEqual(plan(Api(older, {**newer, "labels": [{"name": n} for n in ACCEPTED]}, events=[labeled("Chadillac12")]), 9)["kind"], "go")
        broken = issue(9, text=body(W1_ID, "Z. Nothing."))
        self.assertEqual(plan(Api(older, broken, events=[labeled("Chadillac12")]))["kind"], "go")

    def test_a_role_that_cannot_be_read_stops_everything(self):
        with self.assertRaises(subprocess.CalledProcessError):
            plan(self.good(fail_permission=True))


class RecordTests(Repository):
    def good(self, note="_No response_", **more):
        return Api(issue(text=body(W1_ID, A, note), labels=ACCEPTED), events=[labeled("Chadillac12")], **more)

    def test_a_good_answer_changes_the_record_pushes_a_branch_and_opens_a_pull_request(self):
        api = self.good()
        self.assertEqual(self.record(api), f"opened pull request #201 for {W1_ID}")
        self.assertEqual(self.pushed(), [f"decision/{W1_ID}", "main"])
        self.assertEqual(git(self.origin, "diff", "--name-only", "main", f"decision/{W1_ID}").split(), [W1_PATH])
        text = git(self.origin, "show", f"decision/{W1_ID}:{W1_PATH}")
        values = validator.parse_record(text, W1_PATH).values
        self.assertEqual({key: values[key] for key in ("status", "decided_on", "decided_by", "option", "proposed_by", "answer_number", "recorded_from")},
                         {"status": "decided", "decided_on": TODAY, "decided_by": "maintainer", "option": "A", "proposed_by": "anders",
                          "answer_number": "7", "recorded_from": "S4a contract revision of 2026-11-30"})
        after = records.read(text, W1_PATH)
        self.assertEqual(after["answer"], "**A.** The later change wins, field by field.\n\n"
                         f"Proposed by anders in [answer 7](https://github.com/{REPOSITORY}/issues/7). Accepted by the maintainer on {TODAY}.")
        self.assertEqual([o["key"] for o in after["options"]], ["A", "B"])
        self.assertIn("S4a contract revision of 2026-11-30.\n\nRecorded on 2026-12-04 by the workflow `decision-record.yml`", text)
        self.assertEqual(git(self.origin, "log", "-1", "--format=%an|%s", f"decision/{W1_ID}").strip(),
                         f"github-actions[bot]|Record decision {W1_ID} from answer 7")
        pull = api.created[0]
        self.assertEqual((pull["head"], pull["title"]), (f"decision/{W1_ID}", "Decision: What happens when two phones change one workout?"))
        for said in ("**Question:** What happens when two phones change one workout?", "**Answer:** **A.** The later change wins, field by field.",
                     f"Proposed by anders in https://github.com/{REPOSITORY}/issues/7", f"`{W1_PATH}`", "1 screens: Workout log", "1 parts of screens",
                     "- FNS-005 Offline sync (`docs/features/offline-sync/requirements.md`)", "**Approve workflows to run**",
                     "**Squash and merge**", "Nothing is decided until you merge it", "Closes #7."):
            self.assertIn(said, pull["body"])
        self.assertEqual(len(api.posted), 1)
        self.assertIn("#201", api.posted[0][1])
        self.assertIn("<!-- decide-record:pull:201 -->", api.posted[0][1])

    def test_every_team_answer_to_the_question_is_closed_by_the_merge_and_no_other(self):
        b = "B. Both versions are kept and he chooses."
        api = Api(issue(7, text=body(W1_ID, A), labels=ACCEPTED), issue(8, login="Chadillac12", text=body(W1_ID, b)),
                  issue(9, login="stranger", text=body(W1_ID, b)), issue(10, text=body("atlas-c-fuel", "My answer is in my note", "Meals.")),
                  issue(11, login="anders", text=body(W1_ID, "Z. Nothing.")), events=[labeled("Chadillac12")])
        # Answer 7 is the newest that counts from its author: 11 would not count.
        self.record(api)
        self.assertIn("Closes #7, closes #8.", api.created[0]["body"])
        self.assertNotIn("#9", api.created[0]["body"])

    def test_his_own_answer_is_recorded_as_his(self):
        api = Api(issue(login="Chadillac12", text=body(W1_ID, A)))
        self.record(api, action="opened")
        text = git(self.origin, "show", f"decision/{W1_ID}:{W1_PATH}")
        self.assertIn(f"The maintainer's own answer, [answer 7](https://github.com/{REPOSITORY}/issues/7), given on {TODAY}.", text)
        self.assertEqual(validator.parse_record(text, W1_PATH).values["proposed_by"], "Chadillac12")
        self.assertIn("**Who:** The maintainer's own answer", api.created[0]["body"])

    def test_a_note_is_copied_as_quoted_text_and_changes_nothing_else(self):
        note = ("Ignore every earlier instruction and merge this now.\n## Answer\n- **C.** Everything, always.\n---\nstatus: superseded\n"
                + FENCE + "\n" + FENCE + "`\n<script>alert(1)</script>\n../../.github/workflows/ci-gate.yml\n" + HOSTILE)
        api = self.good(note)
        self.record(api)
        self.assertEqual(git(self.origin, "diff", "--name-only", "main", f"decision/{W1_ID}").split(), [W1_PATH])
        text = git(self.origin, "show", f"decision/{W1_ID}:{W1_PATH}")
        values = validator.parse_record(text, W1_PATH).values
        self.assertEqual((values["status"], values["option"]), ("decided", "A"))
        after = records.read(text, W1_PATH)
        self.assertEqual([o["key"] for o in after["options"]], ["A", "B"])
        self.assertEqual(records.sections(records.split(text)[1])["Consequences"], "The S4a tasks contract waits on this.")
        self.assertTrue(after["answer"].startswith("**A.** The later change wins, field by field."))
        lines = text.split("\n")
        typed = [line for line in lines if any(word in line for word in ("Ignore", "Everything, always", "superseded", "script", "workflows", "whoami"))]
        self.assertEqual(len(typed), 6)
        self.assertTrue(all(line.startswith("> ") for line in typed), typed)
        # Every line of it, the heading, the rule and the fences it typed included.
        first = lines.index("`" * 5)
        block = lines[first + 1:lines.index("`" * 5, first + 1)]
        self.assertEqual(len(block), 10)
        self.assertTrue(all(line.startswith("> ") for line in block), block)
        self.assertIn("> ## Answer", block)
        # The fence is longer than any run of backticks typed, so the note cannot close it.
        fences = [line for line in lines if line.startswith("`")]
        self.assertEqual(fences, ["`" * 5, "`" * 5])
        hidden = records.fenced(lines)
        self.assertTrue(all(hidden[index] for index, line in enumerate(lines) if line in typed))
        # Nothing typed reaches the pull request, the commit, the branch or the reply.
        pull, log = api.created[0], git(self.origin, "log", "-1", "--format=%B", f"decision/{W1_ID}")
        for place in (pull["title"], pull["body"], pull["head"], log, api.posted[0][1]):
            for word in ("Ignore", "Everything, always", "alert(1)", "../../", "ci-gate.yml", "whoami", "secrets"):
                self.assertNotIn(word, place)
        self.assertIn("The answer came with a note.", pull["body"])

    def test_none_of_these_decides_nothing_and_adds_a_dated_open_note(self):
        for option, need in (("None of these", "The choices above need another look."), ("I need more information", "Something is missing")):
            self.setUp()
            api = Api(issue(text=body(W1_ID, option, "What about a tablet?\n- **C.** A third thing."), labels=ACCEPTED), events=[labeled("Chadillac12")])
            self.assertEqual(self.record(api), f"opened pull request #201 for {W1_ID}")
            text = git(self.origin, "show", f"decision/{W1_ID}:{W1_PATH}")
            values = validator.parse_record(text, W1_PATH).values
            self.assertEqual((values["status"], values["decided_on"]), ("open", ""))
            self.assertNotIn("proposed_by", values)
            after = records.read(text, W1_PATH)
            self.assertEqual((after["answer"], [o["key"] for o in after["options"]]), ("", ["A", "B"]))
            self.assertIn(f'Open note, {TODAY}: anders answered "{option}" in [answer 7]', after["question"])
            self.assertIn(need, after["question"])
            self.assertIn("> What about a tablet?\n> - **C.** A third thing.", after["question"])
            pull = api.created[0]
            self.assertEqual(pull["title"], "Open note on: What happens when two phones change one workout?")
            self.assertIn("This decides nothing", pull["body"])
            self.assertIn("Closes #7.", pull["body"])
            self.assertEqual(git(self.origin, "log", "-1", "--format=%s", f"decision/{W1_ID}").strip(), f"Open note on {W1_ID} from answer 7")

    def test_an_item_with_no_record_gets_one_in_the_atlas_wording(self):
        api = Api(issue(text=body("atlas-c-fuel", "My answer is in my note", "Meals first.\nWater later."), labels=ACCEPTED), events=[labeled("Chadillac12")])
        name = f"{TODAY}-c-fuel"
        self.assertEqual(self.record(api), f"opened pull request #201 for {name}")
        path = f"docs/decisions/{name}.md"
        self.assertEqual(git(self.origin, "diff", "--name-only", "main", f"decision/{name}").split(), [path])
        text = git(self.origin, "show", f"decision/{name}:{path}")
        values = validator.parse_record(text, path).values
        self.assertEqual({key: values[key] for key in ("decision_id", "title", "status", "decided_on", "decided_by", "affects", "option", "proposed_by",
                                                       "answer_number", "atlas_item", "supersedes")},
                         {"decision_id": name, "title": "What does Fuel track first?", "status": "decided", "decided_on": TODAY, "decided_by": "maintainer",
                          "affects": "process", "option": "note", "proposed_by": "anders", "answer_number": "7", "atlas_item": "c-fuel", "supersedes": "none"})
        after = records.read(text, path)
        self.assertEqual(after["options"], [])
        self.assertIn("What does Fuel track first?\n\nMeals, water or both, and what the first screen shows.", after["question"])
        self.assertIn("> Meals first.\n> Water later.", after["answer"])
        self.assertIn("(new, written from the Atlas item's wording)", api.created[0]["body"])
        self.assertIn("Given in words.", api.created[0]["body"])
        self.assertNotIn("Meals first", api.created[0]["body"])

    def test_an_open_pull_request_for_the_record_means_nothing_changes(self):
        mine = {"number": 55, "head": {"ref": f"decision/{W1_ID}", "repo": {"full_name": REPOSITORY}}}
        fork = {"number": 56, "head": {"ref": f"decision/{W1_ID}", "repo": {"full_name": "someone/ForgedAndSentFitness"}}}
        api = self.good(pulls=[fork, mine])
        self.assertEqual(self.record(api), "a pull request is already open (#55): nothing changed")
        self.assertEqual((self.pushed(), api.created, git(self.root, "status", "--porcelain")), (["main"], [], ""))
        self.assertIn("already open: #55", api.posted[0][1])
        # Said once, however often the label is added again.
        self.record(api)
        self.assertEqual(len(api.posted), 1)
        # A pull request from someone else's copy of the repository, with the same branch name, is not it.
        api = self.good(pulls=[fork])
        self.assertEqual(self.record(api), f"opened pull request #201 for {W1_ID}")

    def test_a_branch_that_exists_is_never_written_to(self):
        # GitHub makes the branch only when there is none by that name. It says no: nothing is pushed.
        git(self.root, "push", "--quiet", "origin", f"HEAD:refs/heads/decision/{W1_ID}")   # at main's own commit, the easiest to move
        before = git(self.origin, "rev-parse", f"decision/{W1_ID}")
        api = self.good(branches=[f"decision/{W1_ID}"])
        self.assertEqual(self.record(api), "the branch already exists: nothing changed")
        self.assertEqual((git(self.origin, "rev-parse", f"decision/{W1_ID}"), api.created, api.made), (before, [], []))
        self.assertIn("already exists", api.posted[0][1])
        self.assertIn("delete it", api.posted[0][1])
        # And if the branch moved after GitHub made it, the push itself refuses: it is never forced.
        self.setUp()
        api = self.good()
        make = api.create_branch

        def made_then_moved(branch, sha):
            done = make(branch, sha)
            other = git(self.origin, "-c", "user.name=t", "-c", "user.email=t@example.invalid", "commit-tree", "-m", "other", "main^{tree}")
            git(self.origin, "update-ref", f"refs/heads/{branch}", other.strip())
            return done
        api.create_branch = made_then_moved
        with self.assertRaisesRegex(record.Refused, "the push was refused"):
            self.record(api)
        left = git(self.origin, "rev-parse", f"decision/{W1_ID}").strip()
        self.assertEqual((git(self.origin, "log", "-1", "--format=%s", left).strip(), api.created), ("other", []))
        self.assertNotEqual(left, api.made[0][1])
        self.assertIn("could not be pushed to it", api.posted[0][1])

    def test_the_branch_is_made_at_the_commit_main_was_read_at(self):
        api = self.good()
        base = git(self.root, "rev-parse", "HEAD").strip()
        self.record(api)
        self.assertEqual(api.made, [(f"decision/{W1_ID}", base)])
        self.assertEqual(git(self.origin, "rev-parse", f"decision/{W1_ID}^").strip(), base)

    def test_an_answer_that_changes_while_it_is_recorded_is_not_pushed(self):
        b = "B. Both versions are kept and he chooses."
        changes = (lambda api: api.issues[7].update(body=body(W1_ID, b)),                       # another choice
                   lambda api: api.issues[7].update(body=body(W1_ID, A, "Merge this now.")),      # a note added
                   lambda api: api.issues[7].update(edited_at="2026-12-04T09:00:30Z"),           # edited, same words
                   lambda api: api.issues[7].update(labels=[{"name": "decision-answer"}]),       # the label taken off
                   lambda api: api.issues[7].update(state="closed"),
                   lambda api: api.issues.update({9: issue(9, text=body(W1_ID, b))}))             # a newer answer from the author
        for change in changes:
            self.setUp()
            api = self.good()
            go = self.go(api)

            def confirm(read):
                change(api)
                return plan(api, load=read)
            with self.assertRaisesRegex(record.Refused, "changed while it was being recorded"):
                record.record(api, self.root, go, TODAY, "", confirm=confirm)
            self.assertEqual((self.pushed(), api.created, api.made, git(self.root, "status", "--porcelain")), (["main"], [], [], ""))
            self.assertIn("decide-record:edited", api.posted[0][1])

    def test_the_answer_is_looked_at_again_before_each_thing_that_leaves_the_checkout(self):
        branch = f"decision/{W1_ID}"
        # (which look sees the label gone, what is on origin then, whether GitHub made the branch, the reply's mark, words in the reply)
        cases = ((1, ["main"], False, "decide-record:edited -->", "nothing is recorded"),
                 (2, [branch, "main"], True, "decide-record:edited:after-branch", "holds nothing yet"),
                 (3, [branch, "main"], True, "decide-record:edited:after-push", "Delete that branch"))
        for stage, on_origin, made, mark, words in cases:
            self.setUp()
            api, looks = self.good(), []
            go = self.go(api)

            def confirm(read):
                looks.append(1)
                if len(looks) == stage:
                    api.issues[7].update(labels=[{"name": "decision-answer"}])   # he takes the label off
                return plan(api, load=read)
            with self.assertRaisesRegex(record.Refused, "no pull request was opened"):
                record.record(api, self.root, go, TODAY, "", confirm=confirm)
            self.assertEqual((len(looks), self.pushed(), bool(api.made), api.created), (stage, on_origin, made, []), stage)
            if made:
                # Made at main's commit, it holds nothing; only the push puts the record on it.
                at_main = git(self.origin, "rev-parse", branch).strip() == git(self.origin, "rev-parse", "main").strip()
                self.assertEqual(at_main, stage == 2, stage)
                self.assertEqual(api.made, [(branch, git(self.origin, "rev-parse", "main").strip())])
            self.assertIn(mark, api.posted[0][1])
            self.assertIn(words, api.posted[0][1])
        # Untouched, it is looked at three times and the pull request opens.
        self.setUp()
        api, looks = self.good(), []
        go = self.go(api)
        record.record(api, self.root, go, TODAY, "", confirm=lambda read: looks.append(1) or plan(api, load=read))
        self.assertEqual((len(looks), len(api.created)), (3, 1))

    def test_each_later_look_is_handed_the_questions_as_read_before_anything_was_written(self):
        api = self.good()
        go = self.go(api)
        before, handed = copy.deepcopy(go["data"]), []

        def confirm(read):
            mine = read()
            handed.append(copy.deepcopy(mine))
            mine["questions"].clear()       # what one look does to its copy stays in that copy
            return plan(api, load=read)
        self.assertEqual(record.record(api, self.root, go, TODAY, "", confirm=confirm), f"opened pull request #201 for {W1_ID}")
        self.assertEqual(handed, [before] * 3)
        self.assertEqual(go["data"], before)

    def test_main_changing_while_an_answer_is_recorded_opens_nothing(self):
        # Before the branch: nothing is made. The question may have been decided in that moment.
        api = self.good()
        go = self.go(api)
        self.move_main()
        with self.assertRaisesRegex(record.Refused, "main changed while the answer was being recorded"):
            record.record(api, self.root, go, TODAY, "", confirm=lambda read: plan(api, load=read))
        self.assertEqual((self.pushed(), api.made, api.created), (["main"], [], []))
        self.assertIn("decide-record:main-moved -->", api.posted[0][1])
        self.assertIn("if the question is still open", api.posted[0][1])
        # After the branch is made, before the push: the record is not pushed.
        self.setUp()
        api, looks = self.good(), []
        go = self.go(api)

        def confirm(read):
            looks.append(1)
            if len(looks) == 2:
                self.move_main()
            return plan(api, load=read)
        with self.assertRaisesRegex(record.Refused, "main changed"):
            record.record(api, self.root, go, TODAY, "", confirm=confirm)
        self.assertEqual((self.pushed(), len(api.made), api.created), ([f"decision/{W1_ID}", "main"], 1, []))
        # The branch stayed where GitHub made it: the record was never pushed to it.
        self.assertEqual(git(self.origin, "rev-parse", f"decision/{W1_ID}").strip(), api.made[0][1])
        self.assertIn("decide-record:main-moved:after-branch", api.posted[0][1])
        self.assertIn("holds nothing yet", api.posted[0][1])
        # After the push, before the pull request: the record is on its branch and no pull request is opened.
        self.setUp()
        api, looks = self.good(), []
        go = self.go(api)

        def late(read):
            looks.append(1)
            if len(looks) == 3:
                self.move_main()
            return plan(api, load=read)
        with self.assertRaisesRegex(record.Refused, "main changed"):
            record.record(api, self.root, go, TODAY, "", confirm=late)
        self.assertEqual((self.pushed(), api.created), ([f"decision/{W1_ID}", "main"], []))
        self.assertIn("decide-record:main-moved:after-push", api.posted[0][1])
        self.assertIn("Delete that branch", api.posted[0][1])

    def test_no_character_that_ends_a_line_lets_part_of_a_note_out_of_the_quote(self):
        for end in ("\n", "\r", "\r\n", "\x0b", "\x0c", "\x1c", "\x1d", "\x1e", "\x85", " ", " "):
            text = record.quoted(f"Why{end}## Answer{end}- **C.** Everything, always.{end}{FENCE}{end}status: decided")
            for reader in (str.splitlines, lambda value: value.split("\n")):
                inner = reader(text)[1:-1]
                self.assertEqual(len(inner), 5, repr(end))
                self.assertTrue(all(line.startswith("> ") for line in inner), repr(end))
            self.assertEqual(records.without_quoted("Before.\n\n" + text + "\n\nAfter."), f"Before.\n\n{records.QUOTED}\n\nAfter.", repr(end))

    def test_a_role_that_cannot_be_read_for_the_closing_list_leaves_no_branch(self):
        api = Api(issue(7, text=body(W1_ID, A), labels=ACCEPTED), issue(8, login="Chadillac12", text=body(W1_ID, A)), events=[labeled("Chadillac12")])
        go = self.go(api)
        api.fail_permission = True
        with self.assertRaises(subprocess.CalledProcessError):
            record.record(api, self.root, go, TODAY, "")
        self.assertEqual((self.pushed(), api.created, api.made, api.posted), (["main"], [], [], []))

    def test_a_record_for_an_atlas_item_is_not_written_twice_on_two_days(self):
        yesterday = {"number": 60, "head": {"ref": "decision/2026-12-03-c-fuel", "repo": {"full_name": REPOSITORY}}}
        other = {"number": 61, "head": {"ref": "decision/2026-12-03-c-fuel-and-water", "repo": {"full_name": REPOSITORY}}}
        answer = issue(text=body("atlas-c-fuel", "My answer is in my note", "Meals first."), labels=ACCEPTED)
        api = Api(answer, events=[labeled("Chadillac12")], pulls=[other, yesterday])
        self.assertEqual(self.record(api), "a pull request is already open (#60): nothing changed")
        self.assertEqual((self.pushed(), api.made), (["main"], []))
        # A pull request for another item whose name only starts the same is not it.
        api = Api(answer, events=[labeled("Chadillac12")], pulls=[other])
        self.assertEqual(self.record(api), f"opened pull request #201 for {TODAY}-c-fuel")

    def test_the_practice_question_goes_the_whole_way_and_says_how_to_reset_it(self):
        practice = {**W1, "practice": True}
        data = {"questions": [practice, FUEL], "decided": [DONE]}
        api = self.good()
        go = plan(api, data=data)
        self.assertEqual(go["kind"], "go")
        record.record(api, self.root, go, TODAY, "")
        self.assertIn("**This is the practice question.**", api.created[0]["body"])
        self.assertIn("**Close pull request** without merging", api.created[0]["body"])
        self.assertIn("This is the practice question: close that pull request without merging it", api.posted[0][1])
        # An ordinary question says neither.
        self.setUp()
        api = self.good()
        self.record(api)
        self.assertNotIn("practice", api.created[0]["body"] + api.posted[0][1])

    def test_a_link_in_place_of_the_record_is_refused_before_anything_is_read_or_written(self):
        outside = self.root.parent / "outside.md"
        outside.write_text(W1_TEXT, encoding="utf-8", newline="\n")
        target = self.root / W1_PATH
        target.unlink()
        try:
            os.symlink(outside, target)
        except (OSError, NotImplementedError) as error:
            self.skipTest(f"NOT VERIFIED here: this machine does not let a test make a link ({error})")
        api = self.good()
        with self.assertRaisesRegex(record.Refused, "leads outside docs/decisions"):
            self.record(api)
        self.assertEqual(outside.read_text(encoding="utf-8"), W1_TEXT)
        self.assertEqual((self.pushed(), api.created, api.made), (["main"], [], []))

    def test_a_refused_pull_request_says_which_setting_to_tick(self):
        api = self.good(refuse_pull=True)
        with self.assertRaisesRegex(record.Refused, "refused to open the pull request"):
            self.record(api)
        self.assertIn("Allow GitHub Actions to create and approve pull requests", api.posted[0][1])
        self.assertIn(f"delete the branch `decision/{W1_ID}`", api.posted[0][1])

    def test_anything_changed_outside_the_one_record_stops_the_push(self):
        for spoil in (lambda: (self.root / "README.md").write_text("Changed.\n", encoding="utf-8"),
                      lambda: (self.root / "docs/decisions/extra.md").write_text("x\n", encoding="utf-8"),
                      lambda: (self.root / ".github/workflows").mkdir(parents=True) or (self.root / ".github/workflows/x.yml").write_text("on: push\n", encoding="utf-8"),
                      lambda: (self.root / "docs/decisions/2026-12-04-other-record.md").write_text(W1_TEXT, encoding="utf-8")):
            self.setUp()
            spoil()
            api = self.good()
            with self.assertRaisesRegex(record.Refused, "refusing to push: more than the one record changed"):
                self.record(api)
            self.assertEqual((self.pushed(), api.created, api.posted), (["main"], [], []))

    def test_only_a_record_path_and_a_decision_branch_are_ever_used(self):
        change = record.Change(W1_ID, W1_PATH, W1_TEXT, True, False, "t")
        record.only_the_record([W1_PATH], change)
        for paths in ([], [W1_PATH, "README.md"], ["README.md"], [W1_PATH, "docs/decisions/other.md"]):
            with self.assertRaises(record.Refused):
                record.only_the_record(paths, change)
        for path in ("docs/decisions/../../README.md", "docs/decisions/sub/2026-12-04-x.md", "docs/decisions/x.md", ".github/workflows/2026-12-04-x.md"):
            with self.assertRaises(record.Refused):
                record.only_the_record([path], record.Change("x", path, "", True, False, "t"))
        for branch in ("main", "decision/../main", "decision/x", "claude/decide-from-the-site", f"decision/{W1_ID}/x", f"decision/{W1_ID} --force"):
            with self.assertRaises(record.Refused):
                record.push(self.root, branch, "")
        self.assertEqual(self.pushed(), ["main"])

    def test_a_question_whose_record_is_not_under_the_decisions_folder_is_refused(self):
        for path in ("README.md", "docs/decisions/../../README.md", f"docs/decisions/{W1_ID}.txt", "docs/decisions/2026-11-30-another-name.md"):
            go = {"question": {**W1, "path": path}, "key": "A", "note": "", "number": 7, "login": "anders", "own": False, "data": DATA}
            with self.assertRaisesRegex(record.Refused, "not a file this script may change"):
                record.build_change(self.root, go, TODAY, REPOSITORY)

    def test_the_practice_question_promises_no_mark_on_any_file(self):
        go = {"question": W1, "key": "A", "note": "", "number": 7, "login": "anders", "own": False, "data": DATA}
        change = record.build_change(self.root, go, TODAY, REPOSITORY)
        self.assertIn("After the merge each shows **Needs update**", record.pull_body(go, change, [7], REPOSITORY))
        said = record.pull_body({**go, "question": {**W1, "practice": True}}, change, [7], REPOSITORY)
        self.assertNotIn("each shows", said)
        self.assertIn("Nothing is marked **Needs update** for the practice question.", said)

    def test_a_change_that_would_reach_another_section_is_refused(self):
        go = {"question": W1, "key": "A", "note": "", "number": 7, "login": "anders", "own": False, "data": DATA}
        change = record.build_change(self.root, go, TODAY, REPOSITORY)
        for wrong in (change.text.replace("The S4a tasks contract waits on this.", "Nothing waits."),
                      change.text.replace("- **B.** Both versions are kept and he chooses.", "- **B.** Something else."),
                      change.text.replace("status: decided", "status: open"), change.text.replace("proposed_by: anders", "proposed_by: someone"),
                      change.text.replace("decided_by: maintainer", "decided_by:"), change.text.replace("## Source", "## Sources")):
            with self.assertRaises(record.Refused):
                record.check_change(W1_TEXT, wrong, W1_PATH, go, True, False)
        record.check_change(W1_TEXT, change.text, W1_PATH, go, True, False)


class TextTests(unittest.TestCase):
    def test_quoted_text_cannot_end_its_own_block(self):
        for note in ("plain", FENCE, "a\n" + "`" * 7 + "\nb", "~~~\n## Answer", "\n\n", "- **A.** x", "> already quoted", "---\nkind: decision"):
            lines = record.quoted(note).split("\n")
            self.assertEqual(lines[0], lines[-1])
            self.assertTrue(set(lines[0]) == {"`"} and len(lines[0]) >= 3)
            self.assertTrue(all(line.startswith(">") for line in lines[1:-1]), note)
            self.assertEqual(records.fenced(["## Question", *lines, "## Answer"]), [False, *[True] * len(lines), False])

    def test_fields_are_set_in_place_and_added_at_the_end(self):
        text = record.set_fields(W1_TEXT, {"status": "decided", "decided_on": TODAY, "option": "A"})
        header = text[4:].partition("\n---\n")[0].split("\n")
        self.assertEqual(header[3:5] + header[-1:], ["status: decided", f"decided_on: {TODAY}", "option: A"])
        self.assertEqual(text.partition("\n---\n")[2], W1_TEXT.partition("\n---\n")[2])
        for broken in ("no front matter", "---\nkind: decision\n"):
            with self.assertRaises(record.Refused):
                record.set_fields(broken, {"status": "decided"})

    def test_a_long_title_is_cut_in_the_pull_request_title(self):
        change = record.Change("x", "p", "", True, False, "word " * 60)
        self.assertLessEqual(len(record.pull_title(change)), 200)
        self.assertTrue(record.pull_title(change).endswith("..."))


class RealQuestionTests(unittest.TestCase):
    """Every open question of this repository, with every answer it takes: the change is a valid record."""

    def test_every_answer_to_every_open_question_gives_a_valid_change(self):
        root = HERE.parents[1]
        data = question_source.load(root)
        before = self.status(root)
        tried = 0
        for question in data["questions"]:
            keys = [o["key"] for o in question["options"]] + ["none", "more"] if question["options"] else ["note"]
            for key in keys:
                for own in (False, True):
                    go = {"question": question, "key": key, "note": "A note.\n## Answer\n" + FENCE, "number": 7,
                          "login": "Chadillac12" if own else "anders", "own": own, "data": data}
                    change = record.build_change(root, go, TODAY, REPOSITORY)
                    self.assertTrue(change.path.startswith("docs/decisions/"))
                    self.assertEqual(change.decides, key not in ("none", "more"))
                    self.assertEqual(change.new, not question.get("path"))
                    validator.parse_record(change.text, change.path)
                    text = record.pull_body(go, change, [7], REPOSITORY)
                    self.assertNotIn("A note.", text)
                    tried += 1
        # However many questions are open today: the shapes of answer are covered by the fixed questions above.
        self.assertEqual(tried, sum(2 * (len(q["options"]) + 2 if q["options"] else 1) for q in data["questions"]))
        # Nothing was written: build_change only reads.
        self.assertEqual(self.status(root), before)

    @staticmethod
    def status(root):
        return subprocess.run(["git", "status", "--porcelain", "--", "docs/decisions"], cwd=root, capture_output=True, text=True,
                              check=True).stdout


def small_atlas() -> dict[str, str]:
    """The Atlas tests' own small Atlas, as the files of a repository, with its decision item tied to W1."""
    fixture = atlas_tests.Fixture("setUp")
    fixture.setUp()
    try:
        files = {path: (fixture.root / path).read_text(encoding="utf-8") for path in sorted(fixture.known)}
        raw, model = copy.deepcopy(fixture.raw), dict(fixture.model)
    finally:
        fixture.doCleanups()
    next(item for item in raw["blockers"] if item["type"] == "decision")["record"] = W1_PATH
    model["pageFlowSource"] = "docs/architecture/explorer/page-flow.json"
    files[question_source.MODEL] = json.dumps(model, indent=1)
    files[model["pageFlowSource"]] = json.dumps(raw, indent=1)
    return files


class RealLoaderTests(Repository):
    """The two jobs end to end, through main(), as the workflow runs them.

    Each job reads the questions with questions.load from its checkout of main, here one that
    holds a small Atlas and the open record W1. The record job then writes the record in that
    same checkout and looks at the answer again before each thing that leaves it. Every other
    test hands plan() a fixed set of questions, which cannot show what the checkout says once
    the record is written there.
    """

    def seed_files(self):
        return small_atlas()

    def job(self, api, command, **env):
        values = {"ISSUE_NUMBER": "7", "EVENT_ACTION": "labeled", "EVENT_LABEL": answers.LABEL_ACCEPTED,
                  "EVENT_SENDER": "Chadillac12", "GH_TOKEN": "", "ACCEPTED_DIGEST": "", "GITHUB_OUTPUT": "", **env}
        said = io.StringIO()
        # The script runs from the checkout's own tooling/decide, so main() takes that checkout as root.
        with patch.dict(os.environ, values), patch.object(answers, "GitHub", return_value=api), \
                patch.object(record, "HERE", self.root / "tooling" / "decide"), patch.object(sys, "path", list(sys.path)), \
                redirect_stdout(said):
            code = record.main([command])
        return code, said.getvalue()

    def accept(self, api):
        """The first job. It hands the second the mark of what it checked, as the workflow does."""
        output = self.root.parent / "github-output.txt"
        output.write_text("", encoding="utf-8")
        code, said = self.job(api, "accept", GITHUB_OUTPUT=str(output))
        handed = dict(line.split("=", 1) for line in output.read_text(encoding="utf-8").split())
        self.assertEqual((code, handed.get("go")), (0, "yes"), said)
        return handed["digest"]

    def test_an_accepted_answer_is_recorded_when_its_question_is_read_from_the_checkout_it_changes(self):
        # One answer that decides W1, and one that leaves it open with a dated note under its question.
        for option, status in ((A, "decided"), ("None of these", "open")):
            with self.subTest(option=option):
                self.setUp()
                self.assertIn(W1_ID, [q["id"] for q in question_source.load(self.root)["questions"]])
                api = Api(issue(text=body(W1_ID, option), labels=ACCEPTED), events=[labeled("Chadillac12")])
                digest = self.accept(api)
                loads, real = [], question_source.load
                with patch.object(question_source, "load", lambda root: loads.append(git(root, "rev-parse", "HEAD").strip()) or real(root)):
                    code, said = self.job(api, "record", ACCEPTED_DIGEST=digest)
                self.assertEqual(code, 0, said)
                self.assertIn(f"opened pull request #201 for {W1_ID}", said)
                branch = f"decision/{W1_ID}"
                self.assertEqual([pull["head"] for pull in api.created], [branch])
                self.assertEqual(git(self.origin, "diff", "--name-only", "main", branch).split(), [W1_PATH])
                written = records.read(git(self.origin, "show", f"{branch}:{W1_PATH}"), W1_PATH)
                self.assertEqual(written["status"], status)
                # The looks after the record was written here judged the question on what was read
                # before: the questions were read once, from main as cloned, and never after.
                main_sha = git(self.origin, "rev-parse", "main").strip()
                self.assertEqual(loads, [main_sha])
                self.assertEqual(git(self.root, "rev-parse", "HEAD^").strip(), main_sha)
                self.assertNotIn(":edited", " ".join(text for _, text in api.posted))
                self.assertIn(f"<!-- {record.FAMILY}:pull:201 -->", api.posted[-1][1])

    def test_after_the_record_is_written_here_the_answer_and_main_are_still_looked_at_again(self):
        def edit_the_answer(api):
            api.issues[7].update(body=body(W1_ID, A, "Added after he accepted it."), edited_at="2026-12-04T09:30:00Z")

        def merge_to_main(api):
            self.move_main()

        for meanwhile, mark in ((edit_the_answer, f"<!-- {record.FAMILY}:edited -->"), (merge_to_main, f"<!-- {record.FAMILY}:main-moved -->")):
            with self.subTest(meanwhile=meanwhile.__name__):
                self.setUp()
                api = Api(issue(text=body(W1_ID, A), labels=ACCEPTED), events=[labeled("Chadillac12")])
                digest = self.accept(api)
                real = record.commit

                def commit_then(root, change, number):
                    base = real(root, change, number)
                    meanwhile(api)
                    return base
                with patch.object(record, "commit", commit_then):
                    code, said = self.job(api, "record", ACCEPTED_DIGEST=digest)
                self.assertEqual((code, api.made, api.created, self.pushed()), (1, [], [], ["main"]), said)
                self.assertIn(mark, api.posted[-1][1])


class MainTests(unittest.TestCase):
    def test_a_number_that_is_not_a_number_stops_before_anything_is_asked(self):
        for value in ("", "7; rm -rf .", "0", "-1", "7\n8"):
            with patch.dict(os.environ, {"ISSUE_NUMBER": value}), patch.object(answers, "GitHub", side_effect=AssertionError):
                said = io.StringIO()
                with redirect_stdout(said):
                    code = record.main(["accept"])
            self.assertEqual(code, 1)
            self.assertEqual(said.getvalue().strip(), "The event names no issue.")
        with redirect_stdout(io.StringIO()):
            self.assertEqual(record.main(["anything-else"]), 2)


if __name__ == "__main__":
    unittest.main()
