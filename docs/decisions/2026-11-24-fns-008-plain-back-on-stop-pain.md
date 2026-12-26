---
kind: decision
decision_id: 2026-11-24-fns-008-plain-back-on-stop-pain
title: Is there a plain Back on Stop Pain that records nothing?
status: open
decided_on:
decided_by: maintainer
recorded_from: FNS-008 draft of 2026-11-24, pull request 100
affects: FNS-008
supersedes: none
code: Check-in-Q4
---

## Question

From the failure section of [FNS-008](../features/session-check-in-and-pain/requirements.md): if he taps Stop Pain by mistake, "skip this lift and carry on" is not the only way back. Is there a plain Back that records nothing? Decided around it: the Stop screen offers two choices, skip this lift and carry on or end the workout here, and no other lift (FNS-008's requirements, from the mockup the maintainer was good with on 2026-11-24); it carries one fixed emergency line and stores nothing about it (record `2026-11-28-fns-008-item-7-one-emergency-line`); and no pain location or description is asked or stored (the maintainer's decision of 2026-11-24). FNS-008's design keeps, on the phone only, a stop with its lift, its time and his choice.

- **A.** A Back on the Stop screen, and the Android back gesture, close it and record nothing: the lift is as it was. The prototype (v256) does the same with its close button. Claude's pick.
- **B.** A Back that closes it and keeps, on the phone only, that he opened Stop Pain on that lift, with the time and no choice.
- **C.** No Back: the only ways out are the two choices, so after a mistaken tap he skips the lift and then brings it back.

**Why A:** a mistaken tap should leave no pain record and no skipped lift, and Android back needs an answer on this screen anyway, as it has on the workout prayer.

**A in full.** He sees a Back at the top of the Stop screen. It, and Android back, close the screen and return him to the lift as it was, with nothing recorded and nothing skipped; the emergency line and the two choices are unchanged. This matches FNS-004's decision of 2026-11-13 that Android back on the workout prayer does what "Not now" does. It costs little: one button, the back gesture, a screen-reader label, and a test that nothing is stored. Later, a stop is recorded only when he chooses skip or end, so the phone never holds a pain tap he did not mean. Safety: a man who opened it in pain and backs out has still read "Stop this lift" and the emergency line; nothing stops him carrying on with that lift, as nothing would had he never tapped. Privacy: the least is kept. No scoring or licence consequence.

**Pros of A:** A mistaken tap leaves no pain record and no skipped lift · Matches how Android back works on the workout prayer · Costs little.

**Cons of A:** Nothing is kept when he backs out of real pain.

**B in full.** He sees the same Back; on the phone a stop is kept with its lift and its time and no choice. It costs what A costs, and a third kind of stop record with its tests. Later, the record has no reader: nothing is built to report pain (record `2026-11-28-fns-008-item-8-he-asks-the-men`), and a tap by mistake cannot be told from a pain he backed out of. Privacy: more health-related data on the phone, and in its backup if record `2026-12-06-fns-008-phone-backups` lets it go there. No safety, scoring or licence consequence.

**Pros of B:** Keeps that he opened Stop Pain.

**Cons of B:** Keeps more about his body · Nothing reads it, and a mistaken tap looks like real pain.

**C in full.** He sees only the two choices and the emergency line; Android back does nothing on this screen. After a mistaken tap he chooses "skip this lift and carry on", then "Bring it back" on the skipped lift, which the prototype (v256) has and FNS-008 does not describe yet. It costs more: Android back held on the screen, a way to bring a skipped lift back, and their tests. Later, the stop is recorded as a skip although there was no pain, so the stop records say less that is true. Safety: a button he cannot step back from may make a man slower to tap it when he does feel pain. Privacy: a pain record he did not mean stays on his phone. No scoring or licence consequence.

**Pros of C:** Every opening of the screen ends in a choice.

**Cons of C:** A mistaken tap means skipping and bringing back the lift · Costs more.

## Answer

Not answered yet.

## Consequences

The Stop Pain screen's ways out are not settled until this is answered.

## Source

Raised as a BLOCKED item of FNS-008 in its first draft, pull request #100, on 2026-11-24. Carried over to branch `claude/health-contracts-flutter` on 2026-11-30, where the maintainer's instructions said that every item he did not answer stays BLOCKED with an open record. Choices added by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05).
