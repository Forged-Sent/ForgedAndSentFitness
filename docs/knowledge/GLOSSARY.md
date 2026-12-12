# Plain words

The terms the Decide page's questions use, spelled out. The Decide page spells out each term below the first time it appears on a card, as "personal record (PR)", and the site lists under **Needs your attention** any open decision record whose title or choices use a term without spelling it out. That list is a report; it never fails a check.

`tooling/decide/glossary.py` reads the table. A **Term** written with zeros, such as `FNS-000`, stands for an id with that many digits: "FNS-005" is shown as "feature contract FNS-005". Every other term is matched as a whole word, with the case shown, and is shown as "spelled out (term)".

| Term | Spelled out | What it means |
|---|---|---|
| PR | personal record | The heaviest weight, or the most reps, he has done for a movement. On this page PR never means a pull request. |
| PRs | personal records | More than one personal record. |
| RIR | reps in reserve | How many more good reps he could have done when he stopped a set. "RIR 2" means two more were left. |
| RPE | rate of perceived exertion | How hard a set felt, from 1 to 10. "RPE 7" means hard, with about three reps left. |
| S4a | the sign-in build | The build now under way: sign-in, his own data kept on his account, a second phone, sign-out and account deletion (feature contract FNS-005). |
| S4b | the groups and board build | The build after S4a: groups, teams, server-worked-out scoring and the first board (feature contract FNS-006). |
| FNS-000 | feature contract | A numbered description of one feature: what it does, how it is built and how it is tested, under `docs/features/`. |
| ADR-0000 | architecture decision record | A numbered record of a lasting technical decision, under `docs/architecture/`. |
| P00 | agent prompt | A numbered task an AI agent is given, under `docs/reviews/2026-11-10-prototype-to-flutter/prompts/`. |
| the Board | the group's scoreboard | The Board tab: the men of his group ranked, and, as the prototype shows it, the campaign view beside it. Worked out on the server. |
| The Board | The group's scoreboard | The same, at the start of a sentence. |
| the campaign | the six-week team competition | As the prototype shows it (not decided): teams of six to eight men sign up for six weeks, and the team's points are added up. |
| ESV | English Standard Version | The Bible translation most of the app's verses come from, used with Crossway's permission. |
| BSB | Berean Standard Bible | A Bible translation the app may use freely. |
| CARs | controlled articular rotations | Slow circles of one joint at a time, used to warm up. |
| CPR | cardiopulmonary resuscitation | First aid for a heart that has stopped. |

Not spelled out on cards, because the same letters mean other things: a capital letter and a number, such as Q8 or B2, names one of the maintainer's earlier decisions on the [Decisions page](../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md), while A1 and A2 also label the two movements of a superset.
