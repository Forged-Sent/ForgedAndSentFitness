---
kind: decision
decision_id: 2026-11-24-fns-008-item-6-after-stop-pain
title: After Stop Pain and carry on, does the rest of the session continue as written?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-008 draft of 2026-11-24, pull request 100
affects: FNS-008
supersedes: none
code: Check-in-Q3
---

## Question

Item 6 of [FNS-008](../features/session-check-in-and-pain/requirements.md): Stop Pain offers two choices, "skip this lift and carry on" or "end the workout here", and no other lift in its place (FNS-008's requirements, from the mockup the maintainer was good with on 2026-11-24). The first mockup dropped later lifts that load the same area and asked about it at the next check-in. With no pain location stored (the maintainer's decision of 2026-11-24), neither is possible. His next check-in still asks about pain right now, and "a little" pain means rest (record `2026-11-28-fns-008-items-1-to-4-pilot-defaults`). When he chooses "skip this lift and carry on", does the rest of the session simply continue as written?

- **A.** Yes: the lift he stopped is marked skipped, and every later lift is shown as the plan wrote it, each with its own Stop Pain. The prototype (v256) does the same. Claude's pick.
- **B.** The rest of the session goes lighter: every lift after the one he stopped is cut as in the lighter session, fewer sets and three or more reps left, for this session only.
- **C.** As written, with one short fixed line above each later lift that reminds him not to push through pain.

**Why A:** with no pain location stored the app cannot tell which later lifts load the sore place, so he decides lift by lift, with Stop Pain one tap away on each.

**A in full.** He sees the lift he stopped marked skipped, with nothing counted for it, and the rest of the workout as written. The Stop screen has already told him to put the weight down, not to push through pain, and to talk with his doctor if it does not ease. It costs the least: a skipped mark on one lift, kept in FNS-008's own table so the finished workout carries no mark of pain, and its tests. Later, nothing more to keep in step. Safety: nothing after the stop is made lighter, so a later lift that loads the same place is shown in full; he relies on the screen's words and on Stop Pain. No privacy, scoring or licence consequence beyond FNS-008's own: the skip stays on the phone.

**Pros of A:** Costs the least · He decides lift by lift, with Stop Pain one tap away.

**Cons of A:** Later lifts are not lightened automatically.

**B in full.** He sees the lift he stopped marked skipped, and every later lift with fewer sets, by the table decided for the lighter session (3 to 2, 4 to 3, 5 to 3, 6 to 4), asking for three or more reps left. It applies to this session only and does not start the three-session lighter run. It costs more: the lighter rule applied partway through a started session to rows already stored, a rule for sets he has already logged past the cut, and tests for each prescription shape. Later, a lift written outside the table follows whatever record `2026-12-06-fns-008-lighter-outside-table` decides, here too, and any change to the lighter rule reaches this path. Safety: everything after the stop is lighter, but lighter is not the same as safe for the sore place: a lift that loads it is still shown, with fewer sets. Privacy as A. No scoring or licence consequence.

**Pros of B:** The rest of the session goes lighter.

**Cons of B:** Costs more: changing rows already stored · Cuts lifts that may not load the sore place.

**C in full.** He sees the rest of the workout as written, and above each later lift one short fixed line in the Stop screen's own terms: do not push through pain, and Stop Pain is there. It costs little: one fixed line, its screen-reader label, and a test that it shows only after a stop in that session. Later, one more piece of safety text to keep in step with the Stop screen, where the maintainer kept the words few and cut the stop-rule list as too detailed; a line on every lift may read to him as a nag. Safety: a reminder at each lift after he felt pain, which still says nothing about which lift is safe. No privacy, scoring or licence consequence.

**Pros of C:** Costs little; a reminder above each lift.

**Cons of C:** One more safety text to keep in step.

## Answer

Not answered yet.

## Consequences

What follows a skipped lift is not settled until this is answered.

## Source

Raised as a BLOCKED item of FNS-008 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record. Choices added by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05).
