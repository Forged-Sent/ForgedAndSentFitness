---
kind: decision
decision_id: 2026-12-07-guide-task-context
title: Besides the words he gives it, what can the guide see for this task?
status: open
decided_on:
decided_by: maintainer
recorded_from: first-release Fuel and guide research of 2026-12-07
affects: FNS-004, FNS-005, FNS-006, FNS-010, FNS-011
supersedes: none
---

## Question

When he says to change a set or asks how to find a feature, which details may accompany his request? Seeing a screen or sharing a workout with an authorized group gives no general-purpose model permission to read it. Reflections, prayers and devotional selection have a separate boundary. [S086] [S148] [S149] [S210] [S212]

- **A.** Give the interpreter only the words he just submitted.
- **B.** Also supply public catalogue choices or help cards relevant to this task.
- **C.** Keep matching against his current entry on his phone. Give any hosted interpreter only his submitted words and public choices. Claude's pick.
- **D.** Let him also select specific fields from his own current draft to include in one hosted request.

**Why C:** It can resolve a correction against the open set without sending the rest of his workout or meal to a processor.

**A in full.** He says the full movement or food name again if the guide cannot identify what he means. Build a single input and a clarification path. Multi-step corrections are harder. If he chooses a hosted path, even an ordinary sentence can disclose sensitive facts. Show the recipient before sending, and retain a local alternative. [S065] [S086] [S103]

**B in full.** He can pick from approved movement names or released help answers. Build a bounded list of public choices for the named task. This can improve disambiguation without attaching his draft. Build lists from the public catalogue or shipped help, independently of private history. Tailoring a list to his actual session could itself disclose which movements he trains. Check supplier terms before sending third-party catalogue content. [S012] [S066] [S087] [S206]

**C in full.** He points to a set or selects a meal row on his phone, then reviews the suggested change in context. Build local targeting, unit checks and expiry when the underlying draft changes. Resolving unclear references locally costs more engineering and may take another tap. For a hosted task, send at most the approved question and public choices, never a shortlist derived from his private session. Exclude raw input and draft values from diagnostics. [S066] [S086] [S087] [S103] [S222]

**D in full.** When local matching fails, he can select a field such as a movement and load, see the proposed payload and recipient, and send it once. Build field-level selection, a clear cancel action, recipient-specific permission and a fresh preview if anything changes. More context may reduce repetition but exposes private details and expands retention and incident obligations for counsel to assess. The selectable fields exclude journal, prayer, health-store imports, group content and another man’s records. [S103] [S116] [S148] [S217] [S219]

## Answer

Not answered yet.

## Consequences

Any contextual guide in the first release waits on this answer and the processing-location record. Keep account ownership, group authorization, current session state and the ability to write in ordinary application code. No choice permits a model to browse saved history, assign a score or inspect the screen. Separate permissions would govern photos, audio and devotional concerns. Private reflections stay outside scoring. [S003] [S067] [S086] [S148] [S212]

## Source

[AI guide report](../research/2026-12-ai-guide-and-fuel/ai-guide.md#what-it-can-see) · [T4 · model inputs and authority](../research/2026-12-ai-guide-and-fuel/trade-studies/T4-model-location.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
