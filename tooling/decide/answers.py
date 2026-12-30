"""Answers posted from the Decide page: read them, check them, count them.

An answer is a GitHub issue made by the form ``decision-answer.yml``. Everything
in it was typed by a person and is data. Nothing here runs it, passes it to a
shell, or uses it to choose a file: the question id is looked up in the list of
questions built from the checked-out branch, and only that list names a file.

Python 3.11+, stdlib only.
"""
from __future__ import annotations

import json
import os
import re
import runpy
import subprocess
from pathlib import Path
from urllib.parse import quote, urlencode

_records = runpy.run_path(str(Path(__file__).with_name("records.py")))
SPECIAL, NONE, MORE, NOTE = _records["SPECIAL"], _records["NONE"], _records["MORE"], _records["NOTE"]

REPOSITORY = os.environ.get("GITHUB_REPOSITORY") or "Forged-Sent/ForgedAndSentFitness"
SITE = "https://forged-sent.github.io/ForgedAndSentFitness/"
FORM = "decision-answer.yml"
LABEL_ANSWER, LABEL_ACCEPTED = "decision-answer", "decision-accepted"
# Who decides, and who an answer is assigned to. The form names him too.
MAINTAINER = "Chadillac12"
# Who a comment written with a workflow's own token is by. No other account's comment is
# ever taken for one of this feature's replies, whatever it contains.
BOT = "github-actions[bot]"
HEADINGS = ("Question", "Your answer", "Your note")
EMPTY = "_No response_"
MAX_NOTE = 2000
# GitHub answers "414 URI Too Long" past its server limit and does not publish the number.
# Measured on 2026-12-03: someone who is not signed in is sent to a sign-in address that
# carries the form's address inside it, and GitHub drops the form once that sign-in address
# passes about 7,800 characters. The page refuses to post past this limit on that address.
MAX_SIGN_IN_URL = 7000
QUESTION_ID = re.compile(r"[a-z0-9][a-z0-9-]{0,119}\Z")
LOGIN = re.compile(r"[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})\Z")
TEAM_ROLES = {"triage", "write", "maintain", "admin"}
NUMBER = re.compile(r"[1-9][0-9]{0,9}")
# The site's text helper puts a word joiner after some punctuation; a browser hands it back.
# Nothing else is dropped: a joiner inside an emoji, say, is part of the choice's own words.
_INVISIBLE = re.compile("[\u2060]")
_CONTROL = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f-\x9f\u2028\u2029]")


def issue_number(text: object) -> int | None:
    """An issue's number as GitHub writes it, or None. Nothing else is taken from an event."""
    return int(text) if isinstance(text, str) and NUMBER.fullmatch(text) else None


def clean_note(text: str) -> str:
    """The note as plain text: one kind of newline, no control characters, a length limit."""
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    text = _CONTROL.sub("", text).strip()
    return "" if text == EMPTY else text[:MAX_NOTE]


def parse_body(body: object) -> dict | None:
    """The three fields of the form, or None when the text is not the form's."""
    if not isinstance(body, str):
        return None
    text = body.replace("\r\n", "\n").replace("\r", "\n")
    positions, start = [], 0
    for heading in HEADINGS:
        match = re.compile(r"(?m)^### " + re.escape(heading) + r"[ \t]*$").search(text, start)
        if not match:
            return None
        positions.append(match)
        start = match.end()
    if text[:positions[0].start()].strip():
        return None
    question = text[positions[0].end():positions[1].start()].strip()
    option = text[positions[1].end():positions[2].start()].strip()
    return {"question": question, "option": option, "note": clean_note(text[positions[2].end():])}


def _same(text: str) -> str:
    """Words as compared: what the page itself tidies (invisible characters, runs of space) and a
    closing full stop. Case is kept: the caller decides where it counts."""
    return " ".join(_INVISIBLE.sub("", text).split()).rstrip(".")


def option_label(key: str, question: dict) -> str:
    if key in SPECIAL:
        return SPECIAL[key]
    text = next((o["text"] for o in question["options"] if o["key"] == key), "")
    return f"{key}. {text}" if text else key


def option_key(text: str, question: dict) -> str | None:
    """The option a typed answer names, for this question, or None.

    A lettered answer carries the option's words as the page showed them, and it counts
    only while the record still says the same. If option A is rewritten while the question
    is open, an answer to the old A does not move to the new one. A bare letter is refused.
    """
    value = _same(text)
    fixed = value.casefold()   # this project's own phrases, and the letter, are matched in any case
    if question["options"]:
        for key in (NONE, MORE):
            if fixed == _same(SPECIAL[key]).casefold():
                return key
        for option in question["options"]:
            label = _same(option_label(option["key"], question))
            # The choice's own words are compared as written: "mM" and "mm" are different choices.
            if value[:1].casefold() == label[:1].casefold() and value[1:] == label[1:]:
                return option["key"]
        return None
    return NOTE if fixed == _same(SPECIAL[NOTE]).casefold() else None


def names_a_letter(text: str, question: dict) -> bool:
    """Whether a refused answer starts with a letter this question has: its words changed."""
    match = re.match(r"([a-z])(?:\. |\Z)", _same(text).casefold())
    return bool(match) and match[1].upper() in {o["key"] for o in question["options"]}


def check(fields: dict | None, questions: dict[str, dict], decided: set[str]) -> tuple[str, dict | None, str | None]:
    """('ok', question, key) or (reason, None, None). Reasons: not-the-form, unknown-question,
    already-decided, unknown-option, changed-option, note-needed."""
    if not fields:
        return "not-the-form", None, None
    ident = fields["question"]
    if not QUESTION_ID.fullmatch(ident):
        return "unknown-question", None, None
    if ident in decided:
        return "already-decided", None, None
    question = questions.get(ident)
    if question is None:
        return "unknown-question", None, None
    key = option_key(fields["option"], question)
    if key is None:
        return ("changed-option" if names_a_letter(fields["option"], question) else "unknown-option"), None, None
    if key == NOTE and not fields["note"]:
        return "note-needed", None, None
    return "ok", question, key


def _role(permission: object) -> tuple[dict, str]:
    """The permission flags and role name of GitHub's answer; empty for anything else."""
    if not isinstance(permission, dict):
        return {}, ""
    user = permission.get("user")
    flags = user.get("permissions") if isinstance(user, dict) else None
    role = permission.get("role_name")
    return (flags if isinstance(flags, dict) else {}), (role if isinstance(role, str) else "")


def is_team(permission: object) -> bool:
    """Triage or higher, from GET /repos/{owner}/{repo}/collaborators/{username}/permission."""
    flags, role = _role(permission)
    return flags.get("triage") is True or role in TEAM_ROLES


def is_admin(permission: object) -> bool:
    flags, role = _role(permission)
    return flags.get("admin") is True or role == "admin"


def labels(issue: dict) -> set[str]:
    return {label["name"] if isinstance(label, dict) else label for label in issue.get("labels") or []}


def author(issue: dict) -> str | None:
    login = (issue.get("user") or issue.get("author") or {}).get("login")
    return login if isinstance(login, str) and LOGIN.fullmatch(login) else None


def newest_per_person(answers: list[dict]) -> list[dict]:
    """A person's newest answer to a question replaces his older ones."""
    kept: dict[tuple[str, str], dict] = {}
    for answer in sorted(answers, key=lambda a: (a["created_at"], a["number"])):
        kept[(answer["author"].casefold(), answer["question"])] = answer
    return sorted(kept.values(), key=lambda a: (a["created_at"], a["number"]))


def card_url(question_id: str) -> str:
    return f"{SITE}decide/#user-content-{quote(question_id, safe='-')}"


def too_long(url: str) -> bool:
    return len("https://github.com/login?return_to=" + quote(url, safe="")) > MAX_SIGN_IN_URL


def form_url(question_id: str, option: str, note: str) -> str:
    """The address the page opens: the form, with every field filled in by its id."""
    query = {"template": FORM, "title": "Answer: " + question_id, "question": question_id, "option": option}
    if note:
        query["note"] = note
    return f"https://github.com/{REPOSITORY}/issues/new?" + urlencode(query, quote_via=quote)


class GitHub:
    """The few GitHub calls the answer scripts make, through the gh CLI and its token.

    Arguments are passed as a list, never through a shell, and text goes in on stdin.
    """

    def __init__(self, repository: str = REPOSITORY):
        self.repository = repository

    def _run(self, args: list[str], payload: dict | None = None) -> str:
        result = subprocess.run(["gh", *args], check=True, capture_output=True, text=True, encoding="utf-8",
                                input=json.dumps(payload) if payload is not None else None)
        return result.stdout

    def _get(self, path: str, paginate: bool = False):
        args = ["api", path] + (["--paginate", "--slurp"] if paginate else [])
        data = json.loads(self._run(args))
        return [item for page in data for item in page] if paginate else data

    def issue(self, number: int) -> dict:
        return self._get(f"repos/{self.repository}/issues/{int(number)}")

    def comments(self, number: int) -> list[dict]:
        return self._get(f"repos/{self.repository}/issues/{int(number)}/comments?per_page=100", paginate=True)

    def events(self, number: int) -> list[dict]:
        return self._get(f"repos/{self.repository}/issues/{int(number)}/events?per_page=100", paginate=True)

    def permission(self, login: str) -> dict | None:
        """None for someone who is not a collaborator: GitHub answers 404.

        Any other failure is raised. A rate limit or a token that may not ask must never
        read as "not on the team": the caller then shows no answers and says so.
        """
        if not LOGIN.fullmatch(login or ""):
            return None
        try:
            return self._get(f"repos/{self.repository}/collaborators/{login}/permission")
        except subprocess.CalledProcessError as error:
            if "HTTP 404" in (error.stderr or ""):
                return None
            raise

    def is_collaborator(self, login: str) -> bool:
        """Whether GitHub lists the person as a collaborator on this repository (an answer of 204).

        Not the permission endpoint: on a public repository that answers "read" for anyone.
        GitHub answers 404 for someone who is not a collaborator. Any other failure is raised,
        and the caller then mentions nobody it could not check.
        """
        if not LOGIN.fullmatch(login or ""):
            return False
        try:
            self._run(["api", f"repos/{self.repository}/collaborators/{login}", "--silent"])
        except subprocess.CalledProcessError as error:
            if "HTTP 404" in (error.stderr or ""):
                return False
            raise
        return True

    def bot_issues(self) -> list[dict]:
        """Open issues that a workflow of this repository opened. Pull requests are left out."""
        issues = self._get(f"repos/{self.repository}/issues?state=open&creator={quote(BOT, safe='')}&per_page=100",
                           paginate=True)
        return [issue for issue in issues if "pull_request" not in issue]

    def create_issue(self, title: str, body: str) -> dict:
        """Open an issue. Title and body are this code's own words."""
        return json.loads(self._run(["api", f"repos/{self.repository}/issues", "--method", "POST", "--input", "-"],
                                    {"title": title, "body": body}))

    def answers(self) -> list[dict]:
        """Every open issue that carries the answer label. Pull requests are left out."""
        issues = self._get(f"repos/{self.repository}/issues?state=open&labels={LABEL_ANSWER}&per_page=100", paginate=True)
        return [issue for issue in issues if "pull_request" not in issue]

    def main_sha(self) -> str:
        """The commit main is at now."""
        return str(self._get(f"repos/{self.repository}/git/ref/heads/main")["object"]["sha"])

    def open_pulls(self) -> list[dict]:
        return self._get(f"repos/{self.repository}/pulls?state=open&per_page=100", paginate=True)

    def pull_files(self, number: int) -> list[dict]:
        return self._get(f"repos/{self.repository}/pulls/{int(number)}/files?per_page=100", paginate=True)

    def file_text(self, path: str, sha: str) -> str:
        """One file's text at one commit. The path is a decision record's, never typed text."""
        if ".." in path or not re.fullmatch(r"[0-9a-f]{40}", sha):
            raise ValueError("not a record path at a commit")
        return self._run(["api", f"repos/{self.repository}/contents/{quote(path, safe='/')}?ref={sha}",
                          "-H", "Accept: application/vnd.github.raw"]).lstrip("\ufeff")

    def edit_times(self, number: int) -> dict:
        """When the issue was made and when its text was last edited: {'createdAt', 'lastEditedAt'}.

        ``lastEditedAt`` is None for a text nobody has edited. Only GitHub's GraphQL API tells this.
        """
        owner, name = self.repository.split("/", 1)
        query = ("query($owner:String!,$name:String!,$number:Int!){repository(owner:$owner,name:$name)"
                 "{issue(number:$number){createdAt lastEditedAt}}}")
        found = json.loads(self._run(["api", "graphql", "-f", f"query={query}", "-f", f"owner={owner}", "-f", f"name={name}",
                                      "-F", f"number={int(number)}"]))["data"]["repository"]["issue"]
        if not isinstance(found, dict) or not found.get("createdAt"):
            raise ValueError("GitHub did not say when the issue was made and edited")
        return found

    def create_branch(self, branch: str, sha: str) -> bool:
        """Make the branch at a commit GitHub already has. False when a branch by that name exists.

        GitHub creates the reference or refuses: it never moves one that is there. The name is
        this code's own, never typed text.
        """
        try:
            self._run(["api", f"repos/{self.repository}/git/refs", "--method", "POST", "--input", "-"],
                      {"ref": f"refs/heads/{branch}", "sha": sha})
        except subprocess.CalledProcessError as error:
            if "Reference already exists" in f"{error.stderr or ''}{error.stdout or ''}":
                return False
            raise
        return True

    def comment(self, number: int, body: str) -> None:
        self._run(["api", f"repos/{self.repository}/issues/{int(number)}/comments", "--method", "POST", "--input", "-"],
                  {"body": body})

    def assign(self, number: int, login: str) -> None:
        self._run(["api", f"repos/{self.repository}/issues/{int(number)}/assignees", "--method", "POST", "--input", "-"],
                  {"assignees": [login]})

    def delete_comment(self, comment_id: int) -> None:
        """Take one comment away. One that is already gone is not a failure."""
        try:
            self._run(["api", f"repos/{self.repository}/issues/comments/{int(comment_id)}", "--method", "DELETE"])
        except subprocess.CalledProcessError as error:
            if "HTTP 404" not in (error.stderr or ""):
                raise

    def edit_comment(self, comment_id: int, body: str) -> None:
        self._run(["api", f"repos/{self.repository}/issues/comments/{int(comment_id)}", "--method", "PATCH", "--input", "-"],
                  {"body": body})

    def dispatch(self, workflow: str, ref: str, inputs: dict[str, str]) -> None:
        """Start a workflow that can be started by hand. The names are this code's own."""
        self._run(["api", f"repos/{self.repository}/actions/workflows/{workflow}/dispatches", "--method", "POST", "--input", "-"],
                  {"ref": ref, "inputs": inputs})

    def create_pull(self, head: str, title: str, body: str) -> dict:
        return json.loads(self._run(["api", f"repos/{self.repository}/pulls", "--method", "POST", "--input", "-"],
                                    {"title": title, "head": head, "base": "main", "body": body}))


def own(comment: dict) -> bool:
    """Whether a workflow of this repository wrote the comment."""
    user = comment.get("user") or {}
    return user.get("type") == "Bot" and user.get("login") == BOT


def replied(api, number: int, marker: str) -> bool:
    """Whether this script already said this on the answer, so a rerun says it once."""
    return any(marker in (comment.get("body") or "") and own(comment) for comment in api.comments(number))


def keep_one(api, number: int, belongs) -> None:
    """After writing a comment: two runs can both have found none and both have written one.

    GitHub lists comments oldest first. The oldest stays and this script's later ones go, so
    every run that looks afterwards settles on the same one.
    """
    mine = [comment for comment in api.comments(number) if own(comment) and belongs(comment.get("body") or "")]
    for extra in mine[1:]:
        api.delete_comment(extra["id"])


def say(api, number: int, family: str, marker: str, text: str) -> str:
    """Keep one comment of this family on the answer, saying what is true now.

    The first time it is written. When what there is to say has changed, because the
    answer was edited, that same comment is rewritten. Returns what was done.
    """
    body = f"{text}\n\n<!-- {marker} -->"
    mine = [comment for comment in api.comments(number) if own(comment) and f"<!-- {family}:" in (comment.get("body") or "")]
    if not mine:
        api.comment(number, body)
        keep_one(api, number, lambda written: f"<!-- {family}:" in written)
        return "replied"
    if f"<!-- {marker} -->" in (mine[-1].get("body") or ""):
        return "already said"
    api.edit_comment(mine[-1]["id"], body)
    return "updated"


def reply_once(api, number: int, marker: str, text: str) -> bool:
    if replied(api, number, marker):
        return False
    api.comment(number, f"{text}\n\n<!-- {marker} -->")
    keep_one(api, number, lambda written: marker in written)
    return True
