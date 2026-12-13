# T2 · Can a photo give him a useful first draft of a meal?

**The weights are a proposal for the maintainer to change.** The first-release note requests an estimate he can correct. Under that requirement the relevant comparison is among the three photo options. Search is also scored to show what the ministry gives up to offer the feature. The first-release Answer remains open. This trade informs that record, food source, and a new question on photo entry. [S001] [S002] [S003]

| Option | What he does |
|---|---|
| A · Local search | Selects foods and portions himself. A fallback or phased release without automatic photo entry. [S005] |
| B · General vision | Takes a still. A hosted Claude, Gemini or GPT model proposes food names and amounts. Fuel matches them to its catalog and shows each item before Save. The priced example is Gemini. [S005] [S071] [S133] |
| C · Passio | Takes a still. A specialist service supplies recognition and food lookup. He corrects the returned foods or servings. [S019] [S020] [S135] |
| D · LogMeal with optional depth | On a supported device he moves the camera around the plate. The server estimates quantity. On other devices he takes a still and confirms quantities himself. [S137] [S138] |

## Evidence behind the ratings

| Criterion from [method](../method.md) | A · Search | B · General vision | C · Passio | D · LogMeal |
|---|---|---|---|---|
| Privacy | Bundled lookup has no image recipient. [S005] | Cropped pixels go to the provider. Paid Gemini logs for safety, OpenAI and Anthropic have retention exceptions. [S042] [S072] [S082] | US infrastructure, downstream model providers and separate request-log settings. Growth or Pro needed for opt-in no-retention routing. [S135] [S136] | Depth sequence or still and an external intake ID. EU or US hosting and retention depend on deployment. [S137] [S140] |
| Accuracy | User chooses portions. Human error varies even with standardized pictures. [S134] [S143] | Older models showed wide errors on weighed foods. Database matching addresses food composition, leaves portion error. [S005] [S133] | No comparable independent estimate for this route identified. The SDK FAQ establishes remote recognition only. [S135] | Depth provides scale information. Research measured a benefit with a fixed capture rig. Error on LogMeal and pilot phones remains NOT VERIFIED. [S137] [S143] |
| Ease | Search each item and specify amount. [S005] | Capture, review names and sizes, save. Proposal, usability unmeasured. [S133] | Single capture plus review. Remote lookup and capture quality affect the wait. [S135] | Device check, camera arc, wait, correct. The single-still alternative has serving controls. [S137] [S138] |
| Offline | Locally indexed subset works offline by design. [S005] | Hosted inference needs a connection. [S065] | Current recommended mode is remote. [S135] | Remote inference and asynchronous polling. [S137] |
| Monthly cost at 15 / 150 | $0 / $0 image charge. [S005] | About $0.31 / $3.07 model-only in the Gemini scenario. [S071] | Starter $124–249 / $499–1,774. Growth $599–619 / $719–1,229. Each includes the plan once. [S019] | USD subtotal unknown. One recognition credit in the vendor example. Trial excluded. [S139] |
| Terms | Public-domain US catalog. [S005] | Choose a catalog licensed for historical snapshots. Paid processing terms still apply. [S005] [S072] | Public tools license and pricing do not establish perpetual export rights for every result. Confirm in writing. [S019] [S021] | Specify processor retention and confirm historical nutrient storage and export in the contract. [S140] |
| Store-policy exposure | No photo permission or image disclosure. [S005] | Apple requires disclosure and explicit permission before personal data reaches third-party AI. Include the image recipient and purpose. [S103] [S116] [S142] | As B, including subprocessors and logs. [S136] | As B, including the longer capture and external intake record. [S137] [S140] |
| Build and maintain | Local catalog and editor. [S005] | Match candidates locally, ask about ambiguities and evaluate model revisions. [S005] [S133] | Proxy plus integration and corrections, fewer app-owned matching steps. [S019] [S020] | Two capture integrations, compatibility fallback and polling. Flutter coverage for depth NOT VERIFIED. [S137] |
| Vendor dependence | Local catalog snapshots. [S005] | A portable proposal with local IDs makes a model replaceable. [S005] [S066] | Provider-specific lookup and routing. [S019] [S020] | Vendor SDK, API and intake ID. [S137] [S138] |

## Proposed scores and sensitivity

| Criterion (weight) | A | B | C | D |
|---|---|---|---|---|
| Privacy (20) | 5 · local | 2 · remote image | 2 · subprocessors | 2 · remote sequence |
| Accuracy (16) | 2 · portion uncertain | 2 · portion uncertain | 2 · no matched validation | 3 · additional scale signal |
| Ease (15) | 2 · enter each item | 4 · still and review | 4 · still and review | 2 · move and wait |
| Offline (12) | 5 · local index | 1 · network | 1 · network | 1 · network |
| Cost (10) | 5 · no image fee | 5 · low modeled charge | 2 · base plus refills | 1 · unknown |
| Terms (8) | 5 · CC0 | 4 · catalog and model terms | 2 · written rights needed | 2 · agreement needed |
| Store policy (7) | 5 · no photo access | 2 · personal image transfer | 2 · personal image transfer | 2 · personal image transfer |
| Maintenance (7) | 4 · catalog updates | 3 · matching and model tests | 4 · combined service | 1 · native depth and polling |
| Independence (5) | 5 · own index | 4 · replaceable model | 2 · commercial IDs | 2 · external intakes |
| **Weighted mean out of 5** | **4.00** | **2.81** | **2.32** | **1.87** |

The [score inputs](T2-scores.csv) reproduce these judgments. With all options eligible, raising ease from 15% past 46.71% moves the lead from A to B. Raising accuracy from 16% past 73.16% moves it to D. No other single-weight change gives a different sole leader. If automatic photo suggestions are mandatory, A is ineligible. Among B, C and D, C takes the lead above 37.58% maintenance weight and D above 56.70% accuracy weight. These are feasible weight assignments, but D's advantage depends on depth-capable phones and a demonstrated benefit. If those conditions fail, D loses the basis for its higher accuracy score. A ban on transmitting pixels disqualifies all three hosted routes. No pilot device coverage or clinical accuracy has been established. [S135] [S137] [S143]

## Photo-only cost assumptions

The [usage CSV](T2-usage.csv) models three food entries per man per day for 30 days, with a quarter photographed, rounded up once at cohort level. Assume one successful call per capture, no paid retries, no retained media and no text-inference call for that same meal. For Gemini multiply photo count by the sum of 1,200 billed input tokens times the input rate and 220 output tokens times the output rate, with each rate divided by one million. These are hypothetical combined image/prompt and output budgets. For Passio use the vendor's typical 5,000–20,000 tokens per photo as two scenarios, deduct the plan allowance, then buy whole one-million-token refills for the positive remainder. No over-cap grace, optional credit or nonprofit discount is counted. The [ledger](../prices.csv) supplies the rates. Proxy compute, egress, tax and separate catalog charges are outside these subtotals. A subscription used for multiple routes must be counted once across the app. [S019] [S068] [S071] [S077] [S139]

## Risks and implications for the records

- **A · High scope risk.** A man who wants to photograph a meal must enter it himself. The first-release record would need an explicit deferral. [S001]
- **B · High estimation risk.** A plausible dish and serving can hide the wrong amount of oil or a larger portion. Offer a visible estimate, editable food and quantity, and manual fallback. An inference-only price says little about correction effort. [S133] [S134]
- **C · High privacy and commercial risk.** The SDK FAQ says scanned photos are not stored. The platform trust page limits its opt-in retention guarantee to particular plans and routes. Document the selected downstream route, run-log setting and durable history rights before considering the price binding. [S019] [S021] [S135] [S136]
- **D · High integration risk.** The feature overview lists Analyse among eligible plans while the depth workflow specifies Recommend or higher. Obtain the entitlement, price, deletion terms and device coverage together. Delayed responses must never save a second meal. [S137] [S139] [S140] [S141]

The photo record should ask whether to accept user-corrected estimates and which processor, if any, may receive pictures. The food-source record determines where the confirmed nutrients come from. An inability to meet a privacy, licensing or accuracy condition can rule out a route regardless of its score. The first-release scope and FNS-011 remain open and proposed respectively. [S001] [S003] [S005] [S021]
