---
kind: decision
decision_id: 2026-12-16-d15-fns-005-approved-k85-to-k99-fixed-in-the-slices
title: FNS-005 is approved; its known problems K85 to K99 are fixed as their picks say, in the slices that touch them
status: decided
decided_on: 2026-12-16
decided_by: maintainer
recorded_from: the maintainer's answer of 2026-12-16 in the Claude project thread "Check decide pages after overnight 14"
affects: FNS-005
supersedes: none
option: note
updated: FNS-005, docs/knowledge/WORK.md, docs/architecture/explorer/page-flow.json
---

## Question

After the maintainer's decision D14 (record `2026-12-11-d14-fns-005-k68-to-k84-fixed-k73-an-open-record`), the fresh review of that change listed K85 to K99 on [FNS-005](../features/sign-in-own-data-sync/requirements.md): 3 High, 8 Medium and 4 Low, almost all wording and test lists. K72 and K73 were answered on 2026-12-12 (records `2026-12-11-fns-005-k72-a-second-terms-record-refused` and `2026-12-11-fns-005-k73-sync-after-a-terms-record-refused-for-good`, both choice A). Each fix round so far has been followed by a fresh review that lists about fifteen new problems. Should FNS-005 be approved now, with K85 to K99 fixed as their picks say in the slices that touch them (K85: the phone sends the same id again before it signs out), or should they be fixed first?

## Answer

> Keep the recommended and push approved

and, on the question "Approve FNS-005 now, with K85 to K99 fixed as their picks say?", the choice "Approve now, fix picks in slices": "I push a PR that records this as D15 and marks FNS-005 approved. K85-K99 get fixed in the slices (K85: send before signing out). Your merge is the approval."

## Consequences

- FNS-005 reads `status: approved`, with `approved_by` naming the maintainer and the pull request that adds this record. His merge of that pull request is the approval, of this record and of the contract.
- K85 to K99 are set aside from the approval, not fixed in it. Each is fixed as its pick says by the slice of P19 that touches it, in that slice's pull request, which names the K it fixes. Where a pick offers more than one way, K85 takes "send before signing out": the phone sends the same request id again while it still holds a session, and only then signs out with the file closed. A pick that turns out to need a product choice it does not name is an open record, as D14 says.
- K72 and K73 are decided (choice A each). Their known-problem rows are removed by the pull request that applies those two records to the contract.
- K12, K24 and K46 stay accepted limits.
- P19's first step now passes once this is merged: the contract reads approved, and the problems still listed are set aside by this record.

## Source

The maintainer's message of 2026-12-16 in the Claude project thread "Check decide pages after overnight 14", and his choice on the decision card that followed it, both quoted above. Recorded by the pull request that adds this file, branch `claude/fns-005-approved`.
