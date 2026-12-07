---
kind: decision
decision_id: 2026-12-07-guide-entry-processing
title: Where may the guide interpret a food entry, workout command or help question?
status: open
decided_on:
decided_by: maintainer
recorded_from: first-release Fuel and guide research of 2026-12-07
affects: FNS-004, FNS-005, FNS-010, FNS-011, ADR-0002
supersedes: none
---

## Question

If a man types or has already dictated a request, can the guide send his words to an online service to work out what he means? Even after local dictation, sending a transcript discloses the words. A model can return exactly the expected fields and still put the wrong load or quantity in them. [S034] [S065] [S066] [S086]

- **A.** Recognize familiar commands with rules on every phone. Offer the ordinary form when the words do not match. Claude's pick.
- **B.** Use the phone’s own model where available, with local rules elsewhere.
- **C.** Offer online interpretation through Firebase AI Logic and keep manual entry available offline.
- **D.** Offer online interpretation through a ministry-operated gateway with an approved processor for each task.

**Why A:** It gives every pilot phone a common private starting point and lets the ministry measure which ordinary phrases actually need a more capable interpreter.

**A in full.** He sees a draft for familiar expressions and a choice or empty field when the meaning is unclear. Build a small grammar, movement aliases and food matching. With [manual-only food values](2026-12-05-fuel-food-source.md), rules can fill names and portions while he supplies the nutrients. Catalogue matches depend on permission to use a catalogue. Natural corrections need deliberate design and testing. The words stay on the phone, with no hosted inference fee. Catalogue licence limits still apply to saved nutrients. [S005] [S012] [S086] [S087]

**B in full.** On a compatible phone he can try a wider range of wording without sending his question. Build and test the two native model paths, check device, language and asset availability at runtime, and fall back to A. He may get a different experience after switching phones. The native model terms matter even when there is no hosted call. Recognition of actual pilot phrases is NOT VERIFIED. [S058] [S059] [S061] [S062] [S064] [S085]

**C in full.** With permission he can send the current task to Gemini through the managed proxy. Build bounded inputs, local validation, App Check and an offline form. The managed route avoids putting a model-service secret in the app but couples the feature to that service and its available models. Paid processing, provider retention, user limits and optional monitoring need separate review. The managed rate limit alone cannot promise a monthly spending cap. [S065] [S066] [S067] [S068] [S072] [S221] [S222]

**D in full.** With permission he sends a request through the ministry’s backend to the processor identified for that task. The card can look the same as C. Build authentication, server-held secrets, budgets, expiry and a reliable local fallback. Changing providers later still requires re-evaluation, terms review and a renewed disclosure where the recipient changes. This option has the greatest operational burden and adds backend costs beyond inference. [S042] [S069] [S070] [S074] [S076] [S077] [S103]

## Answer

Not answered yet.

## Consequences

Assisted interpretation in the requested first release waits on this record. Food composition, what context may accompany a request, devotional selection and final confirmation remain separate questions. All four proposals leave ordinary entry available, prohibit autonomous saving and award no points for a prompt. For any hosted path, contributor tests would use recorded synthetic replies under ADR-0002. No provider, transfer or account is approved by this record. [S003] [S066] [S083] [S086] [S148]

## Source

[AI guide report](../research/2026-12-ai-guide-and-fuel/ai-guide.md#b-turning-words-into-an-entry-he-can-check) · [T4 · where the interpretation runs](../research/2026-12-ai-guide-and-fuel/trade-studies/T4-model-location.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
