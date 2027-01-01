---
kind: decision
decision_id: 2026-12-10-d11-s4a-slice-2-one-dedicated-fix-round-then-stop
title: S4a slice 2 gets one dedicated fix round on its four High findings, a fresh review, and then stops
status: decided
decided_on: 2026-12-10
decided_by: maintainer
recorded_from: the maintainer's comment of 2026-12-10 on pull request 172
affects: FNS-005, process
supersedes: none
option: note
---

## Question

After its third fix round (`9de24c8`), S4a slice 2 (pull request 172, sign-in and the session) still had four High findings standing in its fresh review: H1, an A to B to A switch that could leave the app on "Opening..."; H2, a record write that timed out and stayed queued; H3, the startup loop's last reopen not checked; H4, a restored session whose file failed, with no current phone agreement, stuck on the terms page. Slices 5 to 10 need slice 2's sign-in. Should slice 2 get more rounds?

## Answer

> Slice 2: one dedicated fix round tonight on the four High findings still standing, then a fresh review, then stop. No more rounds after that without my word. Recorded as D11.

## Consequences

- Pull request 172 gets one fix round on H1 to H4 only (and a Medium only where the same lines fix it), each with a test that failed first, then one fresh review, and then it stops whatever that review finds.
- Where a fix needs a product choice no decision names, the way that never opens or shows his file without his agreement is built and the choice is an open record (`2026-12-10-s4a-terms-page-when-his-file-cannot-be-opened` for H4).
- No further round of slice 2 without the maintainer's word. Nothing here approves FNS-005 or slice 2.
- The [earlier instruction](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/172#issuecomment-7575654200) allowed two fix rounds for a slice in general. D11 is the specific stop instruction for slice 2.

## Source

The [maintainer’s comment on pull request 172](https://github.com/Forged-Sent/ForgedAndSentFitness/pull/172#issuecomment-7609789754) is quoted above. The original record is on `claude/s4a-slice-02-session`.

**Preservation note, 2026-12-31.** On 2026-12-16 the maintainer [approved FNS-005 in D15](2026-12-16-d15-fns-005-approved-k85-to-k99-fixed-in-the-slices.md), with K85 through K99 to be fixed in the implementation slices.
