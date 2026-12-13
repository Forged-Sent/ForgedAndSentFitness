---
kind: decision
decision_id: 2026-12-07-guide-private-writing
title: Can he use a private reflection or prayer to find a reading?
status: open
decided_on:
decided_by: maintainer
recorded_from: first-release Fuel and guide research of 2026-12-07
affects: FNS-002, FNS-003, FNS-010, ADR-0009
supersedes: none
---

## Question

Should the guide use only a topic he taps, words he gives it now, or writing he deliberately selects from his journal? The current private-journal contract and Q8 keep that writing on his device. ADR-0009 protects spiritual participation from group exposure and scoring. [S148] [S149]

- **A.** Use tapped topics only.
- **B.** Let him state a concern directly to the guide and keep the journal closed. Claude's pick.
- **C.** Also let him choose part of one journal entry for a search entirely on his phone.
- **D.** Consider a separate, per-use permission to send an excerpt to a named processor.

**Why B:** He can ask for a reading in his own words while knowing the guide cannot browse his private writing.

**A in full.** He chooses a named topic. The selector has no free-text input or journal access. This needs only a local topic table, but he might not find words that describe his situation there. Keep topic choices out of group queries, analytics and scoring. [S146] [S148] [S149]

**B in full.** He can type or dictate a fresh request. Build a standalone input with its own destination notice, an accessible topic picker and a clear action to dismiss it. The guide has no journal permission or past-concern history. Re-entering a concern takes effort. A hosted request or cloud dictation needs separate permission before his words leave the phone. [S042] [S103] [S148] [S149] [S153]

**C in full.** He can select and preview an excerpt, then tap to use it for one local lookup. Build a tightly scoped handoff, local matching and tests for logs, clipboard exposure and reopening the app. Discard the temporary excerpt and derived vector after the lookup. An unsupported phone returns him to topics. Local storage alone does not authorize AI access. This would require a journal contract change. [S148] [S149] [S152]

**D in full.** He can select an excerpt, inspect the exact text, recipient, purpose and retention, and cancel or explicitly send it once. This would require the maintainer to revisit Q8 and approve changed privacy and journal contracts first. Build consent, withdrawal and deletion handling around actual processor terms. A later local deletion may leave a provider-held copy during its retention period. There is no permission for bulk access or background analysis. [S042] [S103] [S148] [S149] [S214]

## Answer

Not answered yet.

## Consequences

The devotional guide's first release needs an explicit input boundary. Journal-assisted search would wait for the journal and privacy decisions as well. No proposed path shares a prayer, triggers a group request or awards points. Choosing local matching or approving a microphone prompt would confer no permission to read stored writing. [S148] [S149]

## Source

[AI guide report](../research/2026-12-ai-guide-and-fuel/ai-guide.md#d-choosing-a-devotional) · [Trade study](../research/2026-12-ai-guide-and-fuel/trade-studies/T6-devotional-selection.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
