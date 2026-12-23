#!/usr/bin/env python3
"""Say one thing on an answer posted from the Decide page. Run by decision-answer.yml.

The answer is read through the API. Who posted it is asked of GitHub now. What it names
is looked up in the questions of this checkout, which is main. The reply is this script's
own words with the question's title and the choice's wording from the record: nothing the
person typed is repeated, run, or used to choose a file.

It keeps one comment on an answer: it writes it the first time, and rewrites that same
comment when the answer is edited and there is something else to say. For a counted answer
it makes sure the maintainer is assigned. It changes nothing else. An answer from someone
without the Triage role gets one reply and nothing more happens.

Python 3.11+, stdlib only.
"""
from __future__ import annotations

import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import answers  # noqa: E402
import pending as pending_source  # noqa: E402
import questions as question_source  # noqa: E402

PAGE = answers.SITE + "decide/"
POST_AGAIN = "You can close this one."

NOT_TEAM = ("Thank you for taking the time to write.\n\n"
            "Only answers from the project team are counted, so this one is not shown on the project site "
            "and nothing further happens with it.\n\n"
            "If you are on the team, ask Chad to add you to the project, then post your answer again from "
            f"the page: {PAGE}")
NOT_THE_FORM = ("I could not read this as an answer. The three headings the form writes (Question, Your answer, "
                "Your note) are missing or were changed.\n\n"
                f"Open {PAGE}, find the question, pick your answer on its card and press **Post my answer**. {POST_AGAIN}")
UNKNOWN_QUESTION = ("I could not find an open question with the name in the **Question** box, so this answer is not counted.\n\n"
                    f"Open {PAGE}, find the question, pick your answer on its card and press **Post my answer**. {POST_AGAIN}")


def record_url(record_id: str) -> str:
    return f"{answers.SITE}decisions/{record_id}"


def decided_record(data: dict, ident: str) -> dict | None:
    return next((r for r in data["decided"] if ident == r["id"] or ident in r.get("aliases", [])), None)


def others(api, issue: dict, login: str, question: dict, known: dict, decided: set[str]) -> tuple[list[int], list[int]]:
    """This person's other open answers to the same question that count: (older, newer) than this one."""
    older, newer = [], []
    for other in api.answers():
        if other.get("number") == issue.get("number") or (answers.author(other) or "").casefold() != login.casefold():
            continue
        # An answer the site would drop replaces nothing.
        status, asked, _ = answers.check(answers.parse_body(other.get("body")), known, decided)
        if status == "ok" and asked is question:
            (older if int(other["number"]) < int(issue["number"]) else newer).append(int(other["number"]))
    return sorted(older), sorted(newer)


def consider(api, number: int, load) -> dict | None:
    """What to say: {'marker', 'text', 'assign'}; None for an issue that is not an answer."""
    issue = api.issue(number)
    if (not isinstance(issue, dict) or "pull_request" in issue or issue.get("state") != "open"
            or answers.LABEL_ANSWER not in answers.labels(issue)):
        return None
    login = answers.author(issue)
    if not login or not answers.is_team(api.permission(login)):
        return {"marker": "decide-reply:not-on-the-team", "text": NOT_TEAM, "assign": False}
    data = load()
    known = question_source.by_id(data)
    fields = answers.parse_body(issue.get("body"))
    status, question, key = answers.check(fields, known, question_source.decided_ids(data))
    if status == "unknown-question":
        # Not on main: it may be an open record still in a pull request, which takes answers too.
        known = {**pending_source.from_github(api, data), **known}
        status, question, key = answers.check(fields, known, question_source.decided_ids(data))
    if status == "not-the-form":
        return {"marker": "decide-reply:not-the-form", "text": NOT_THE_FORM, "assign": False}
    if status == "unknown-question":
        return {"marker": "decide-reply:unknown-question", "text": UNKNOWN_QUESTION, "assign": False}
    if status == "already-decided":
        record = decided_record(data, fields["question"])
        text = (f"This question is already decided, so this answer is not counted: **{record['title']}**\n\n"
                f"The decision and the reasons are here: {record_url(record['id'])}\n\n"
                f"If you think it should change, tell Chad. {POST_AGAIN}")
        return {"marker": f"decide-reply:already-decided:{record['id']}", "text": text, "assign": False}
    if status != "ok":
        question = known[fields["question"]]
        card = answers.card_url(question["id"])
        why = {"unknown-option": "The **Your answer** box does not match any of this question's choices, so this answer is not counted.",
               "changed-option": ("The wording of that choice has changed since this answer was written, so it is not counted. "
                                  "An answer counts for the words its author read."),
               "note-needed": ("This question has no written choices yet, so the note is the answer, and the note is empty. "
                               "This answer is not counted.")}[status]
        text = (f"{why}\n\nThe question: **{question['title']}**\n\n"
                f"Open its card, {card}, pick your answer or write your note there, and press **Post my answer**. {POST_AGAIN}")
        return {"marker": f"decide-reply:{status}:{question['id']}", "text": text, "assign": False}
    card = answers.card_url(question["id"])
    label = answers.option_label(key, question)
    mine = login.casefold() == answers.MAINTAINER.casefold()
    lines = [f"Thanks. Your answer to **{question['title']}** is in:", f"> {label}"]
    if question.get("practice"):
        lines.append("This is the practice question. It decides nothing and is counted nowhere.")
    older, newer = others(api, issue, login, question, known, question_source.decided_ids(data))
    if newer:
        lines.append(f"You have a newer answer to this question, #{newer[-1]}. The newest is the one the site shows.")
    elif older:
        lines.append("It replaces your earlier answer on the site: " + ", ".join(f"#{n}" for n in older) + ".")
    if question.get("pending"):
        lines.append(f"This question's wording is still in {pending_source.where(question)}, which Chad has not merged yet. "
                     "Your answer counts now. Chad can record a decision once that merges.")
    if mine and question.get("pending"):
        lines.append("It is your own answer. Once that pull request merges, add the label "
                     f"`{answers.LABEL_ACCEPTED}` here to record it. The card: {card}")
    elif mine:
        lines.append(f"It is your own answer, so it needs no acceptance. The card: {card}")
    else:
        lines.append(f"Chad has been told. Your answer shows under the question on the site within a few minutes: {card}")
        lines.append("It is an opinion: nothing is decided until Chad accepts an answer. To change your mind, post again "
                     "from the same card. Your newest answer replaces this one.")
    return {"marker": f"decide-reply:ok:{question['id']}:{key}", "text": "\n\n".join(lines), "assign": not mine}


def act(api, number: int, load) -> str:
    """Say it in the one comment this script keeps. Returns what happened, in this script's own words."""
    result = consider(api, number, load)
    if result is None:
        return "not an open answer from the Decide page: nothing said"
    if result["assign"]:
        issue = api.issue(number)
        assigned = {(a.get("login") or "").casefold() for a in issue.get("assignees") or [] if isinstance(a, dict)}
        if answers.MAINTAINER.casefold() not in assigned:
            api.assign(number, answers.MAINTAINER)
    done = answers.say(api, number, "decide-reply", result["marker"], result["text"])
    return f"{result['marker'].split(':')[1]}: {done}"


def main() -> int:
    number = answers.issue_number(os.environ.get("ISSUE_NUMBER", ""))
    if number is None:
        print("The event names no issue.")
        return 1
    root = Path(__file__).resolve().parents[2]
    print(act(answers.GitHub(), number, lambda: question_source.load(root)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
