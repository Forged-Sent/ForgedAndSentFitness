#!/usr/bin/env python3
"""Whether an event may start a build of the site. Run first by docs-site.yml.

Every event passes except one about an issue. That one passes only when the issue is
an answer from the Decide page whose author has the Triage role or higher, asked of
GitHub now. An answer from anyone else, and any other issue, stops here: no snapshot
is collected, nothing is built and nothing is deployed.

Nothing a person typed is read. The script takes the issue's number, which GitHub
made, asks GitHub for the issue, and looks at its label and its author's role.

Python 3.11+, stdlib only.
"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import answers  # noqa: E402

NUMBER = re.compile(r"[1-9][0-9]{0,9}")


def issue_number(text: object) -> int | None:
    return int(text) if isinstance(text, str) and NUMBER.fullmatch(text) else None


def decide(event: str, number: object, api) -> tuple[bool, str]:
    """(go, reason). The reason is this script's own words and is safe to print."""
    if event != "issues":
        return True, "not an answer event"
    ident = issue_number(number)
    if ident is None:
        return False, "the event names no issue"
    issue = api.issue(ident)
    if not isinstance(issue, dict) or "pull_request" in issue or answers.LABEL_ANSWER not in answers.labels(issue):
        return False, "not an answer from the Decide page"
    login = answers.author(issue)
    if not login or not answers.is_team(api.permission(login)):
        return False, "the author does not have the Triage role or higher"
    return True, "an answer from the team"


def main() -> int:
    # A failed question to GitHub raises: the job fails, nothing is built, and the
    # scheduled build refreshes the site within the quarter hour.
    go, reason = decide(os.environ.get("GITHUB_EVENT_NAME", ""), os.environ.get("ISSUE_NUMBER", ""), answers.GitHub())
    print(("Build: " if go else "No build: ") + reason)
    output = os.environ.get("GITHUB_OUTPUT")
    if output:
        with open(output, "a", encoding="utf-8") as handle:
            handle.write(f"go={'yes' if go else 'no'}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
