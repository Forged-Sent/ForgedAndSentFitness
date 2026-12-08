# Fuel and the AI guide

**Reviewed 2026-12-07:** ready with specific caveats. 17 material issues are open and are not fixed here. See the [Cowork review](reviews/2026-12-07-cowork-review.md).

The maintainer answered “None of these” to the first-release choices. He wants D (a private food log, macro bars, copy day and a seven-day chart), saved meals and recipes, correctable photo estimates, typed or dictated entry, and Apple Health and Health Connect sync. A barcode scanner depends on the research. His answer also asked for water and the private fast switch as an interim slice. PR #155 merged that note from answer #154. The first-release record remains open, its Answer is unanswered and FNS-011 is proposed. [S001] [S002] [S003]

Fasting stays private and unscored, with an explicit request for prayer. Eating less earns no points and nutrition stays out of group queries. A pilot option would let him dictate or type, see the foods or sets the app understood, correct one field and tap Save. A bundled catalogue and local parser can keep entry text on his phone. The diary recovery choice determines whether stored history could travel in a phone backup. [S103] [S227] [S228] [S229] Native models add flexible wording on eligible phones. A hosted parser receives the transcript even when dictation happened locally. [S001] [S003] [S004] [S005] [S058] [S061] [S065] [S086] [S094]

With optional health export, confirmed nutrients and water enter the phone’s health store. The man’s platform settings can then sync or back them up off-device. Samsung documents food flowing out of its tracker. How a Fuel meal appears in the reverse direction on a Samsung phone is NOT VERIFIED. [S105] [S106] [S126] [S127]

**Monthly cost for food and the guide together.** At 15 / 150 active men, a local option that defers automatic photos has $0 / $0 in modeled service charges. Local dictation with hosted text and photo interpretation comes to $1.58 / $15.83. Using Passio Growth for both typed and photographed meals gives $599.91–669.91 / $938.06–1,748.06, including the rest of the guide. Growth is the modeled plan because it offers opt-in retention controls on eligible routes. At the pilot workload, Starter would cost $174.91–374.91 combined if its processing terms sufficed. [S019] [S136] These are known charges at a proposed workload. Staffing, backend operations and unquoted rights leave the all-in cost unknown. [Monthly model and assumptions](cost-model.md) · [Calculation rows](cost-model.csv). [S005] [S019] [S041] [S068] [S071] [S077]

**Three risks identified so far.** A catalogue can permit search yet restrict saving nutrient history. A phone can support the app yet lack the speech or generation capability the man needs. A well-formed proposal can still pick the wrong food, serving, movement or load. The trade studies distinguish legal terms, runtime checks and user corrections. [S012] [S034] [S036] [S062] [S066] [S087] [S095] [S096]

A devotional guide could offer reviewed readings by topic without sending a concern or journal entry anywhere. The pilot already has 366 dated readings. Matching a situation to one needs editorial work. Replacing the scheduled reading would require a change to FNS-002. [S146] [S147] [S148]

## Status

| Piece | Status |
|---|---|
| [Method](method.md), [source register](sources.csv), [price register](prices.csv) | done (registers opened) |
| First-release request and contract baseline | done |
| [T1 food data](trade-studies/T1-food-data.md) and [ratings](trade-studies/T1-scores.csv) | done |
| [T3 dictation](trade-studies/T3-dictation.md), [ratings](trade-studies/T3-scores.csv) and [speech costs](trade-studies/T3-usage.csv) | done |
| [T4 model location](trade-studies/T4-model-location.md), [ratings](trade-studies/T4-scores.csv) and [text inference costs](trade-studies/T4-usage.csv) | done |
| [T5 health sync](trade-studies/T5-health-sync.md) and [ratings](trade-studies/T5-scores.csv) | done |
| [T2 photo estimates](trade-studies/T2-photo.md), [ratings](trade-studies/T2-scores.csv) and [image costs](trade-studies/T2-usage.csv) | done |
| [T6 devotional selection](trade-studies/T6-devotional-selection.md), [ratings](trade-studies/T6-scores.csv) and [lookup costs](trade-studies/T6-usage.csv) | done |
| [Fuel 1 · health platforms](fuel.md#1-health-platforms) | done |
| [Fuel 2 · food data and barcode capture](fuel.md) | done |
| [Fuel 3 · photo entry](fuel.md#3-photo-entry) | done |
| [Fuel 4 · comparison of other trackers](fuel.md#4-how-other-trackers-handle-the-same-meal) | done (undocumented features marked NOT VERIFIED) |
| [Fuel 5 · stored entries, recipes, export and erase](fuel.md#5-what-survives-when-a-food-changes) | done |
| [Fuel · first-release options and implications for records](fuel.md#first-release-options) | done |
| [Guide A · dictation and shortcuts](ai-guide.md) | done |
| [Guide B · turning words into actions](ai-guide.md#b-turning-words-into-an-entry-he-can-check) | done |
| [Guide C · navigating the app](ai-guide.md#c-finding-his-way-through-the-app) | done |
| [Guide D · choosing a devotional](ai-guide.md#d-choosing-a-devotional) | done |
| [Guide E · store rules, legal scope, safety, operating controls and Atlas placement](ai-guide.md#e-rules-safety-and-operating-cost) | done (combined costs tracked separately below) |
| [Guide · first-release options and implications for records](ai-guide.md#first-release-options) | done |
| [Monthly cost model](cost-model.md) and [inputs and outputs](cost-model.csv) | done |
| [Existing Fuel record · first release](../../decisions/2026-12-05-fuel-first-release.md) | done |
| [Existing Fuel record · food source](../../decisions/2026-12-05-fuel-food-source.md) | done |
| [Existing Fuel record · food mode](../../decisions/2026-12-05-fuel-food-mode.md) | done |
| [Existing Fuel record · calorie targets](../../decisions/2026-12-05-fuel-calorie-targets.md) | done |
| [Existing Fuel record · water goal](../../decisions/2026-12-05-fuel-water-goal.md) | done |
| [Existing Fuel record · Today boxes](../../decisions/2026-12-05-fuel-today-boxes.md) | done |
| [New record · diary backup and recovery](../../decisions/2026-12-07-fuel-device-backup.md) | done |
| [New record · health sync](../../decisions/2026-12-07-fuel-health-sync.md) | done |
| [New record · photo entry](../../decisions/2026-12-07-fuel-photo-entry.md) | done |
| [New record · barcode](../../decisions/2026-12-07-fuel-barcode.md) | done |
| [New record · saved meals and recipes](../../decisions/2026-12-07-fuel-saved-meals-and-recipes.md) | done |
| [New record · dictation](../../decisions/2026-12-07-guide-dictation.md) | done |
| [New record · system shortcuts](../../decisions/2026-12-07-guide-system-shortcuts.md) | done |
| [New record · AI hosting](../../decisions/2026-12-07-guide-entry-processing.md) | done |
| [New record · AI access to task context](../../decisions/2026-12-07-guide-task-context.md) | done |
| [New record · confirming an entry](../../decisions/2026-12-07-guide-confirm-entry.md) | done |
| [New record · first-release guide scope](../../decisions/2026-12-07-guide-first-release.md) | done |
| [New record · devotional selection](../../decisions/2026-12-07-guide-devotional-selection.md) | done |
| [New record · devotional placement](../../decisions/2026-12-07-guide-devotional-placement.md) | done |
| [New record · devotional tagging](../../decisions/2026-12-07-guide-devotional-tagging.md) | done |
| [New record · reflections and prayers](../../decisions/2026-12-07-guide-private-writing.md) | done |
| [New record · guide response to distress](../../decisions/2026-12-07-guide-human-help.md) | done |
| [New record · off switch and spending limits](../../decisions/2026-12-07-guide-usage-limits.md) | done |
| [Fuel contract blockers](../../features/fuel/requirements.md#what-each-requested-addition-waits-on) | done |
| [Fuel Atlas evidence](../../architecture/explorer/page-flow.json) | done |
| Work-board row | NOT DONE · The maintainer reserved both generated views for other sessions and explicitly directed this branch to omit the row if either view would change. Adding the Next card changes both. The exact row is in the private handoff. |
| [Proposed ADR · outside services](../../architecture/ADR-0013-outside-services-for-food-entry-and-the-ai-guide.md) | done (proposal) |
| [Proposed ADR · shared AI layer](../../architecture/ADR-0014-the-ai-layer.md) | done (proposal) |
| Public source URL check | done (access exceptions below) |
| Source ID reconciliation | done (all source, price and scenario references reconciled) |
| First independent patch review and source audit | done · Findings addressed through `ceaae5d`. |
| Fresh independent patch review and source audit | NOT DONE · The reviewer was unavailable under the run’s subscription-only billing condition. The corrected research remains independently unverified. |

## Verification

Anonymous HTTPS GETs on 2026-12-07 at 10:13–10:14 UTC checked all 230 registered URLs. After retrying six requests, the final statuses were 227 HTTP 200, two HTTP 202 and one HTTP 403. Four transient access denials and one DNS failure cleared on retry. The [source register](sources.csv) records the final response and any redirect or access limitation.

- Three HTTP 200 responses led to a different page. Nutritionix redirected to its homepage, Apple to human verification, and the photo-study PDF to a download preparation screen. The Apple forum answer and the study’s methods and results were readable separately through the public web index. Syndigo’s product page corroborates the monthly CSV offer. [S018] [S033] [S133] [S230]
- Both HTTP 202 responses had limited HTML. Separate indexed reads displayed the journal articles. The speech-in-noise paper returned HTTP 403 to the workstation. Its publisher text was read through the public index. [S057] [S096] [S145]
- The retry recovered the nutrition-plugin guide, two Cronometer pages and two Foodvisor pages. Reopening the publisher articles also confirmed what several trackers document about portion corrections and health data direction. Device behavior remains untested. [S124] [S128] [S168] [S170] [S177] [S183] [S185] [S187]

The ID check scanned all 50 changed files outside the source register. All 230 registered sources have a bracketed citation in substantive Markdown outside this README. The register now indexes each citation by file and section, including source columns in the price and scenario tables. There were zero unknown IDs, duplicate source IDs or unused sources. All 37 prices and eight monthly scenarios resolve to the cited source and price rows. This check measures traceability. Direct review of the source passage is needed to establish what it supports.

Device behavior is NOT VERIFIED, including iOS meal retry after interruption, partial nutrient grants, Samsung nutrition import and Samsung hydration in either direction. [S101] [S102] [S105] [S123] [S125]

The first independent review of `807d8b1` opened all 15 sampled sources and returned a disposition for every price row. One price source returned an unreadable PDF to the reviewer. The author separately rendered the CoFID guide and inspected the licence panel on page 37. The reviewer supplied 113 arithmetic expressions, including every T1 and T4 option and the 15-person cost totals. All 113 matched in the local decimal checker. The first patch review returned findings. [S029] [S030]

Across the first review and its pricing follow-ups, the reviewer opened 41 distinct source IDs. The Starter comparison was added after that review. Its arithmetic, the revised price qualifications and the diary-recovery record still need independent review.

On the corrected research at `ceaae5d`, 586 repository tests passed. The pinned site build produced 627 HTML pages and found zero broken internal links. Using the same offline snapshot, Decide showed 57 open questions before the research and 73 afterward. The branch added 17 questions and incorporated an upstream change that settled one. The browser check passed both direct navigation and navigation from Home.
