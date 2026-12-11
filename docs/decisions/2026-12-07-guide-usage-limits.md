---
kind: decision
decision_id: 2026-12-07-guide-usage-limits
title: When can he turn assistance off, and what happens when his allowance runs out?
status: open
decided_on:
decided_by: maintainer
recorded_from: first-release Fuel and guide research of 2026-12-07
affects: FNS-002, FNS-004, FNS-010, FNS-011
supersedes: none
---

## Question

He should be able to finish a meal or set when assistance is off or unavailable. If the ministry pays for hosted requests, should they share one allowance, have limits by task, or share only a ministry budget? The [monthly model](../research/2026-12-ai-guide-and-fuel/cost-model.md) estimates usage. It sets no entitlement or spending cap. [S067] [S068] [S071] [S077] [S221]

- **A.** Offer local assistance only, with a personal off switch.
- **B.** Offer hosted requests with a shared allowance per man and a ministry spending ceiling. Claude's pick.
- **C.** Give each man separate allowances for photos, dictation and text, plus a ministry ceiling.
- **D.** Pool the ministry budget without promising each man a personal allowance.

**Why B:** One allowance is easier to explain across meals and workouts, and a ministry ceiling can stop new charges even when individual allowances remain.

**A in full.** He can turn local assistance off and use manual entry. Build the preference, make unsupported devices usable, and exercise both modes offline. There is no hosted inference allowance to administer. This narrows photo and language options on phones without the required capabilities. Local licensing and editorial costs still need checking. [S061] [S062] [S065]

**B in full.** He can turn assistance off or see when his shared allowance resets. Agree on the per-account allowance, reset period, ministry ceiling and how different requests consume it before launch. On the server reserve the maximum permitted charge before sending, reconcile actual use, and recognize a retried request. Bound the size of each call. At a cap or ministry shutdown he can keep editing his draft manually. Counters need an account key and usage amounts, never his words or food names. [S067] [S069] [S071] [S077] [S221] [S222]

**C in full.** He sees separate remaining allowances and reset times. A man who exhausts photos can still use text while that allowance and the ministry budget last. Build and test several counters, costs and fallback messages. This can protect an expensive service or reserve voice for accessibility, but a man may have unused capacity he cannot move to a more useful task. Keep the personal off switch and the server-side shutdown. [S068] [S071] [S077] [S220] [S221]

**D in full.** He can turn assistance off personally, or continue using hosted tasks until the common budget is exhausted. This needs a server-side stop, retry handling and short-term abuse limits. One heavy user could consume the budget before others have used the guide. Explain a shutdown without revealing another account's use. A cached phone setting alone cannot enforce a ministry ceiling. [S067] [S069] [S220] [S221]

## Answer

Not answered yet.

## Consequences

Hosted pilot features wait for the allowance policy, enforceable cutoff, and actual limits and reset period supplied with the answer. Each option preserves manual entry, keeps usage out of scoring and excludes raw content from diagnostics. Service-specific package minimums may still be owed after a stop. [S019] [S067] [S077] [S221] [S222]

## Source

[AI guide report](../research/2026-12-ai-guide-and-fuel/ai-guide.md#e-rules-safety-and-operating-cost) · [Trade study](../research/2026-12-ai-guide-and-fuel/trade-studies/T4-model-location.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
