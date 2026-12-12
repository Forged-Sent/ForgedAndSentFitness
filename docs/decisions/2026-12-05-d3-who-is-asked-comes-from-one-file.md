---
kind: decision
decision_id: 2026-12-05-d3-who-is-asked-comes-from-one-file
title: Who is asked comes from one file the maintainer controls, a record may name its own people, and agents never mention anyone
status: decided
decided_on: 2026-12-05
decided_by: maintainer
recorded_from: the maintainer's instructions for the overnight run of 2026-12-05
affects: process
supersedes: none
updated: .github/decision-people.yml, docs/decisions/README.md, docs/decisions/TEMPLATE.md, AGENTS.md
---

## Question

Who is mentioned when a question opens, and who may add a name?

## Answer

> D3. Who is asked comes from one file I control, and a record may name its own people. Agents never mention anyone.

The maintainer's list for that file, given with the same instructions:

> Default, for every question: Forged-Sent/app-reviewers
> Always also: Chadillac12
> By contract or area: none yet

## Consequences

The file is `.github/decision-people.yml`. A record may carry the optional field `ask`, a list of GitHub names; when it is there it replaces the file's routing for that record, and the file's "always also" names are asked as well. Each card on the Decide page says who is asked and when the question was opened. A name that is not a collaborator on this repository, or a team of another organisation, is never mentioned and is listed on the site under "Needs your attention".

`AGENTS.md` says that agents never mention a person, in a comment, a pull request, a commit or a record, and never add a name to the file or to `ask`. This record does not decide whether a team mention made by the workflow notifies the team's members: GitHub's documentation says a team mention by a member of the organisation does, and says nothing about one made by a workflow. The file therefore takes an optional list of a team's members, to be mentioned in place of the team; it is empty until the maintainer fills it.

## Source

The maintainer's written instructions for the overnight run of 2026-12-05, under "My decisions of 2026-12-05", where this is D3, and under "Who is asked". Recorded by the pull request that writes the rule and the notice, branch `claude/decisions-rule-and-notify`. His merge of that pull request is the approval.
