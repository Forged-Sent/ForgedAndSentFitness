# T5 · Which diary owns a meal?

The [weights](../method.md) are a proposal for the maintainer to change. The first-release note requests platform sync and leaves its direction open. This trade informs FNS-011, the open Fuel release question and the [health-sync record](../../../decisions/2026-12-07-fuel-health-sync.md). It compares three opt-in shapes for confirmed nutrients and water. Manual logging remains available in every shape. [S001] [S003]

| Option | What a man sees |
|---|---|
| Publish Fuel entries | Save breakfast in Fuel. With permission, Fuel sends the selected nutrients to Apple Health or Health Connect. |
| Import one source | Choose a source in Settings. Its breakfast appears in Fuel with the source name. Meals entered in Fuel stay in Fuel. |
| Exchange both ways | Enter breakfast in either diary. Review a possible duplicate before including it in his Fuel total. |

## Evidence behind the ratings

| Criterion | Publish | Import | Exchange |
|---|---|---|---|
| Privacy | Confirmed nutrients and time cross into the system health store. Other permitted apps can receive them. | Copies outside nutrition into a private Fuel history. | Both boundaries apply. Samsung also describes its own cloud-sync setting. No shape needs a ministry server. [S097] [S102] [S105] [S106] |
| Accuracy | A stable ID and increasing version can replace an earlier native entry. A plugin must expose this for the specific record type. | A source ID identifies a record. Two writers can describe the same meal with different IDs. | Own-write filtering prevents one loop. Health Connect combines nutrition from multiple writers, so an aggregate can still count lunch twice. [S099] [S100] [S101] |
| Ease | Saves a second entry step for someone who starts in Fuel. | Saves that step for someone who starts in an existing food app. | Either start works. Ambiguous matches need a visible choice. Samsung documents separate app permissions. These are workflow estimates. [S099] [S105] [S106] |
| Offline | Proposed local queue retries an unavailable store. | Proposed import resumes on next foreground open. | Both operations can use local stores. Catch-up needs a readable history window. Offline behavior on a phone is NOT VERIFIED. [S097] [S099] [S108] |
| Cost | $0 incremental monthly plugin license at either size. | Same scope and amount. | Same scope and amount. No hosted transactions assumed. Excludes development, support and store membership. [S098] |
| Terms | MIT notices and restrictions on what the app writes. | MIT notices and restricted uses for data received. | Both sets apply. Sync cannot expand a food vendor's rights to redistribution. Check the chosen data contract. [S098] [S103] [S104] [S012] [S014] |
| Store policy | Explain each write and avoid inaccurate data. | Justify each read with a user-facing purpose. A denial can look like an empty diary on Apple. | Separate read and write justifications, and separate controls. [S102] [S103] [S104] |
| Maintenance | Retry writes, updates and deletes for records Fuel owns. | Follow upserts, deleted IDs, lost cursors and origin filtering. | All these plus ownership conflicts across stores. [S099] [S101] |
| Independence | Flutter adapter over two native stores. | Also depends on the external writer supplying useful fields. | Depends on both directions working for each receiving app. Direct Samsung SDK distribution adds a partner approval. [S097] [S105] [S107] |

## Proposed ratings

Each cell gives the score and its reason. The [CSV](T5-scores.csv) contains the individual weights and unrounded integer ratings for recomputation.

| Criterion (weight) | Publish | Import | Exchange |
|---|---|---|---|
| Privacy (20) | 4 · selected nutrients shared | 4 · selected outside history copied | 2 · exposes both sides |
| Accuracy (16) | 5 · one authority for Fuel totals | 3 · manual/import overlap | 2 · independent writers can duplicate meals |
| Ease (15) | 3 · enter elsewhere again if he starts elsewhere and wants it in Fuel | 4 · reuses his existing tracker | 5 · either starting point |
| Offline (12) | 5 · local queue | 5 · local reads when available | 5 · local reconciliation |
| Cost (10) | 5 · no per-user license | 5 · same | 5 · same |
| Terms (8) | 4 · explain outbound use | 4 · explain retained copy | 3 · both sets of obligations |
| Store policy (7) | 4 · justify write | 3 · sensitive history access | 2 · both permissions |
| Maintenance (7) | 4 · own records only | 3 · outside change tracking | 1 · two replicas and conflict resolution |
| Independence (5) | 4 · local diary survives adapter change | 3 · depends on outside source | 3 · depends on participating apps |
| Weighted mean, out of 5 | **4.23** | **3.87** | **3.17** |

Under the one-weight sensitivity rule in the method, increasing ease from 15% to 37.5% ties publish and import. Import leads above 37.5% until 50%, where it ties exchange. Exchange leads above 50%. All three ranges are feasible. Varying any other single weight does not produce a different sole leader. At 100% offline or cost, all three tie. At 100% privacy or terms, publish and import tie. A requirement to *see* meals already logged in Samsung Health eliminates publish regardless of weight. A requirement to send Fuel entries to other apps eliminates import. Requiring both leaves exchange and its reconciliation work.

## Implementation choices and risks

A Flutter option uses the MIT `health` adapter, with `NUTRITION` for meals and `WATER` for volume. Apple also exposes individual dietary samples. Native adapters are an alternative where a pinned plugin cannot carry a meal's update identity, distinguish an edit from a new sample, or report a targeted delete. Check the actual meal API and both native stores before relying on workout-specific support. A Samsung-only adapter would leave iOS uncovered and require a partnership for distribution. [S097] [S098] [S101] [S107]

- **Publish — High.** A retry following a crash can duplicate lunch if a new platform ID is minted. Proposed mitigation: persist the event ID and version before publishing, remember platform IDs and retry only the pending operation. Keep raw model estimates out of automatic health writes. Confirmed quantities can still be inaccurate. [S099] [S101] [S103]
- **Import — High.** Two legitimate meals can have identical times and nutrients, while one meal can have different values in two apps. Proposed mitigation: choose one source, keep its record ID, show possible overlaps separately and let him decide. An empty or partial read must never erase the diary. [S099] [S100] [S102] [S108]
- **Exchange — High.** An imported record written back as a new Fuel record creates a loop. Deleting a meal in the wrong store can affect other apps. Proposed mitigation: retain origin and authority, write only Fuel originals, process foreign edits/deletes against their mirror and give local hides their own flag. Require tests of edit, retry, revoke and delete before offering exchange. [S099] [S100] [S101]

**For the records.** The [health-sync choices](../../../decisions/2026-12-07-fuel-health-sync.md) distinguish A (no exchange), B (publish and correct Fuel-owned entries), C (retain one source’s entries privately and let the source control edits), and D (directions per type, with source ownership in both directions). The [diary recovery record](../../../decisions/2026-12-07-fuel-device-backup.md) governs whether the local copy may travel during restore. The pilot can defer a direction independently of the choice of food database. Keep fasting, prayers and scores outside every payload. A Samsung nutrition round trip and downstream erasure on actual devices are NOT VERIFIED. [S001] [S003] [S105] [S106]
