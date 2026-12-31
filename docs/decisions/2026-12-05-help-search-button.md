---
kind: decision
decision_id: 2026-12-05-help-search-button
title: What does the search button in every page's header do in the first release?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-010 (help and Ask)
affects: FNS-010
supersedes: none
atlas_item: c-help-search
code: Help-Q1
option: A
proposed_by: sfcsmithc-afk
answer_number: 221
updated: FNS-010
---

## Question

Every page's header has a round search button, from v254's layout (decision Q1); in the app it does nothing yet. In the prototype it opens "Ask": a search over a fixed list of answers and every page's help, run on the phone, where each answer has a "take me there" button that opens the page it is about. Its footer promises an answer "in his own words" from a coach, which does not exist. What does the search button do in the first release?

- **A.** A search over help that is built, run on the phone: he types a few words, sees up to six answers, and "take me there" opens the page each is about. What he types is not kept and not sent. Claude's pick.
- **B.** No search in the first release: only the help on each page. The search button is not drawn until search is built.
- **C.** The search of A now, with an answer in his own words from an outside AI service recorded as the direction for later; the service itself is decided and built on its own.

**Why A:** it keeps what he types on the phone, it is small and can be tested whole, and it fills a button v254's layout already draws.

**A in full.** He sees a search box with a few suggestions, answers as he types, and a way to each page. It costs one or two small slices: the search over bundled help, a deep link for each built page and the part of it an answer names, and tests that a page not built is never offered. Later, every new page has to add its help and its search words in the pull request that builds it, or the search falls behind. No privacy consequence: nothing leaves the phone. No safety, scoring or licence consequence, so long as help quotes no scripture beyond the decided limit (Q7).

**Pros of A:** What he types stays on the phone · Small and fully testable · Fills a button the layout already draws.

**Cons of A:** Every new page must add its help and search words, or search falls behind.

**B in full.** He sees one fewer round button in each header than the prototype shows, and help on each page. It costs nothing beyond help itself. Later, adding search means drawing the button again and every page's search words then. No privacy, safety, scoring or licence consequence.

**Pros of B:** Costs nothing beyond help itself.

**Cons of B:** One fewer header button than the prototype · Adding search later means redoing every page's search words.

**C in full.** He sees what A gives now. Choosing C builds A and records that an answer in his own words from an outside AI service is where search is meant to go; it authorizes no service, no sending of his words, no cost and no wording, and the later decision can still refuse all of them. The later part would cost much more: a server or an outside service, its terms and cost, a text that tells him his question leaves the phone, and limits on what an answer may say. Later, help and search words would be written with that service in mind, and a later "no" leaves A as it is. Privacy: what he types is his own words and could be personal, and sending it to an outside AI service would need its own consent text; the development rules keep the app off cloud services until decided (ADR-0002). Scoring: none. Safety and licence: an answer written by a model could give health advice or quote scripture beyond the decided limit (Q7); the later decision has to assess both before any service is approved.

**Pros of C:** Same as A now · Records a direction for smarter answers later.

**Cons of C:** The later service costs much more and sends his words off the phone · Needs consent text, and could give health advice or quote too much scripture.

## Answer

**A.** A search over help that is built, run on the phone: he types a few words, sees up to six answers, and "take me there" opens the page each is about. What he types is not kept and not sent.

Proposed by sfcsmithc-afk in [answer 221](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/221). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the search button in every page's header, "Ask" with "take me there" on the Help and Ask screen in the Atlas, and the proposed contract FNS-010 (`docs/features/help-and-ask/feature.md`), which marks this BLOCKED.

This record does not decide what help says on each page, and does not approve FNS-010.

## Source

The Atlas items blocked by `c-help`; the prototype v254 (`openAsk`, `askSearch`, `askGo` in `versions/app-v254.html` on branch `app/v241-bold`), whose behavior is described here and is not decided; the shell's header on `main` (`mobile/lib/src/app/shell_destinations.dart`). Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-help`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 221](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/221), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
