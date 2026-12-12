# P17: Record a decision

Use this for an item the [Atlas page flow](../../../architecture/explorer/README.md#app-page-flow-and-delivery) lists under **Waiting on you**. The agent does not decide anything. It lays the question out from the records, and after the maintainer answers it opens one small pull request that records the answer. The maintainer's merge is the approval.

Colleagues can also say what they think about an open question on the [Decide page](https://forged-sent.github.io/ForgedAndSentFitness/decide/), and an answer the maintainer accepts there is recorded for him; once a decision is merged, [P18](P18-apply-a-decision.md) brings the files behind it into line.

Copy the block. The Atlas's **Copy for [item]** button appends the item, what it blocks, the records it rests on and the source revision.

```text
Prepare one decision for the Forged & Sent maintainer, and record his answer.

1. Verify repository, branch, HEAD and working tree. Read AGENTS.md, the item's work-board rows, its feature contract or proposal, the Decisions page and any ADR it touches. Treat the Atlas brief as a pointer: check each claim against the current files.
2. State the question in one sentence, in the maintainer's terms: what a man would see or what would be stored, not how it is built. Say what is already decided, with the record for each, and what this answer unblocks.
3. Give two to four options. For each: what a man sees, what it costs to build, what it makes harder later, and any privacy, safety, scoring or licence consequence. Mark one as recommended and say why in one sentence. Never infer a product rule from the HTML prototype; say when an option is only the prototype's behavior.
4. Write it as an open decision record under docs/decisions/, in the format docs/decisions/README.md gives under "Writing an open question", with atlas_item naming the Atlas item when there is one. Open one small pull request for it and go on: that is how the question reaches the Decide page and the people asked are told it waits (the maintainer's decision D1 of 2026-12-05). Do not build, and do not treat silence, an earlier similar answer or an Atlas status as his answer.
5. When he answers in conversation, open one small pull request that records it in that record, updates the contract or work-board row it settles, and updates the Atlas inventory so the item no longer waits on him. Change nothing else. His merge approves it. An answer he accepts on the Decide page is recorded by its workflow instead.

Deliver the open record's pull request. If the item turns out to be already decided in a record, say which record and stop.
```

Use [P15](P15-next-app-screen-task.md) once nothing is in the item's way, and [P16](P16-screen-release-verification.md) to verify what was built.
