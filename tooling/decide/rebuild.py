#!/usr/bin/env python3
"""Start the site build for an answer from the team, and for nothing else.

Run by decision-site.yml on an issue event. The site workflow, docs-site.yml, has no
issue trigger of its own. This script asks GitHub for the issue, and starts that workflow
on main only when the issue is an answer from the Decide page whose author has the
Triage role or higher, asked of GitHub now. For an answer from anyone else, and for any
other issue, it does nothing: no run of the site workflow starts at all.

Nothing a person typed is read. The script takes the issue's number, which GitHub made,
and looks at the issue's label and its author's role.

Python 3.11+, stdlib only.
"""
from __future__ import annotations

import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import answers  # noqa: E402

SITE_WORKFLOW = "docs-site.yml"


def decide(number: object, api) -> tuple[bool, str]:
    """(go, reason). The reason is this script's own words and is safe to print."""
    ident = answers.issue_number(number)
    if ident is None:
        return False, "the event names no issue"
    issue = api.issue(ident)
    if not isinstance(issue, dict) or "pull_request" in issue or answers.LABEL_ANSWER not in answers.labels(issue):
        return False, "not an answer from the Decide page"
    login = answers.author(issue)
    if not login or not answers.is_team(api.permission(login)):
        return False, "the author does not have the Triage role or higher"
    return True, "an answer from the team"


def act(number: object, api) -> str:
    # A failed question to GitHub raises: the job fails, nothing is started, and the
    # scheduled build refreshes the site within the quarter hour.
    go, reason = decide(number, api)
    if not go:
        return "No build: " + reason
    # The ordinary build, on main, in the one queue every site build waits in.
    api.dispatch(SITE_WORKFLOW, "main", {"quick": "true"})
    return "Build started: " + reason


def main() -> int:
    print(act(os.environ.get("ISSUE_NUMBER", ""), answers.GitHub()))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
