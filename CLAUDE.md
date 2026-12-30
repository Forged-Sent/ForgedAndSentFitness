@AGENTS.md

# Claude Code

The line above imports `AGENTS.md`, the shared rule set. Everything there applies to you. This file adds only what is specific to Claude Code.

- Skills are in `.claude/skills/` (a CI-checked mirror of `.agents/skills/`). Subagents are in `.claude/agents/`.
- `mobile/CLAUDE.md` and `dev/CLAUDE.md` import the rules for those folders; they load when you read files there.
- `.claude/settings.json` denies force-push, pushing to `main`, `gh pr merge` and `firebase deploy`, and asks before every commit and push. For an unattended local run use the opt-in profile in [Overnight development](docs/development/OVERNIGHT.md). Leave denied actions in the handoff and continue other tasks. Never edit permission files during a run.
- A question only the maintainer can answer: write it as an open decision record with its choices, in the same pull request, as `AGENTS.md` says under "Architectural decisions". Do not ask it only in the chat, in the pull request description or with AskUserQuestion, and never mention a person.
- When you write a functional Flutter or backend change, say so in the pull request description. You may not be the independent reviewer of your own change.
