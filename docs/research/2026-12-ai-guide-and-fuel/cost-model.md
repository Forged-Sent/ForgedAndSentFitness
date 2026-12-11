# What the pilot would pay each month

At the proposed workload, the food, workout and help requests together would incur **$1.58 a month for 15 men or $15.83 for 150** with paid Gemini and local dictation. Buying specialized food recognition changes the budget much more than increasing the number of guide questions. Neither estimate pays for the people who prepare the catalogue, tag readings, test phones or respond to problems. These are incremental service charges in USD. The complete operating budget remains unknown. [S005] [S019] [S041] [S068] [S071] [S077] [S098]

| Proposed shape | Food at 15 | Rest of guide at 15 | Combined at 15 | Food at 150 | Rest of guide at 150 | Combined at 150 |
|---|---:|---:|---:|---:|---:|---:|
| A · Local search, speech where supported, local rules or eligible native model. No automatic photo estimate. [S005] [S031] [S037] [S061] [S084] | $0 | $0 | **$0** | $0 | $0 | **$0** |
| B · Local speech, paid Gemini for food text, photos, workouts and help, local nutrient lookup. [S005] [S068] [S071] | $0.85 | $0.73 | **$1.58** | $8.54 | $7.29 | **$15.83** |
| C · Passio Growth for food text and photos, Gemini for workouts and help, optional bounded cloud dictation. Low to high token usage. [S019] [S041] [S071] [S077] | $599.08–669.08 | $0.83 | **$599.91–669.91** | $929.76–1,739.76 | $8.30 | **$938.06–1,748.06** |

All three offer a local manual fallback, saved meals and recipes, an optional health-store connection and an editorial topic index. The model assigns no remote request to a saved meal reuse, barcode decode, health write or topic lookup. It models active new entries separately below. The scope of device permissions, written storage rights, hardware coverage and quality of suggestions still determine whether a given shape is viable. [S005] [S019] [S021] [S025] [S098] [S105] [S125] [S146] [S147]

## Workload and formulas

The [CSV](cost-model.csv) gives exact inputs and outputs for each cohort and alternative. Proposed demand is deliberately shared between the two reports. For a 30-day month assume three new food entries, two workout commands, one question about using the app and one local devotional lookup per active man per day. The help route returns an approved help item. A topic tap returns an editorial reading ID. Neither needs generated devotional content. Assume no paid retries, cache hits, batch discounts, subsidies or pre-existing allowance use. No one tried a provider or measured these volumes. The component studies supply the comparison budgets. [T2](trade-studies/T2-usage.csv) · [T3](trade-studies/T3-usage.csv) · [T4](trade-studies/T4-usage.csv) · [T6](trade-studies/T6-usage.csv)

1. **Count meals once.** Multiply men by days by food entries. In B and C take a quarter as photographed meals, rounded up once for the cohort. The remaining meals use the text route. In A every meal uses local entry. Switching a text meal to a photo replaces the text request. Corrections on the confirmation card are local. [S005] [S019] [S071]
2. **Speech.** Assume half the non-photo meals and half the workout/help actions are dictated, ten seconds each. A and B allow local speech only, with typing if unavailable. In C assume one fifth of dictated actions use an explicitly permitted upload. For food and other actions separately, multiply the eligible count by both shares and round up to whole uploaded clips. Multiply the resulting seconds by the per-minute price divided by sixty. This changes the stand-alone T3 stress case of six clips a day. A transcript travels to its destination even if the audio stayed local. [S031] [S037] [S041]
3. **General model.** Multiply each text call by 800 input and 120 billed output tokens. Each Gemini photo uses 1,200 combined image/prompt input and 220 output tokens. Multiply by the respective rates per million and divide by one million. B sends all non-photo food, photos, workout and help requests through Firebase AI Logic. C sends only workout and help requests to Gemini through the backend. These are hypothetical budgets including prompt and output overhead. No chargeable second tool call or live web search is assumed. [S068] [S071]
4. **Specialist.** In C multiply non-photo food entries by 2,000 or 5,000 tokens and photos by 5,000 or 20,000 tokens. Use the two paired endpoints as scenarios. Deduct Growth's five million included tokens from the combined usage. For budgeting, assume purchase of whole one-million-token refills above the allowance and add the plan fee **once**. Billing increment and settings require confirmation for the selected account. Do not spend the over-cap grace or demo credits. Use local barcode lookup/fallback, with no separate paid product-detail calls in this scenario. These bounds describe typical usage reported by the vendor. A single call or month's usage can exceed them. A contractual charge for persistent nutrient snapshots, if required, remains unknown. [S005] [S019] [S021] [S025] [S136]
5. **Backend and total.** Assume one C gateway invocation per provider request, including transcription and subsequent interpretation, no retries. Subtract the available monthly invocation allowance, then multiply positive excess by the excess rate per million. The C cases assume requests spread across the month and the daily share of Blaze's no-cost allowance is available. A burst or other project traffic can add charges. Add food service, food speech, non-food speech, non-food inference and gateway invocation charges. Add unrounded components. Round each displayed column independently to cents. Record elapsed compute, capacity reservations, network, builds, storage, attestation and authentication as unpriced wherever used. B's direct proxy has no additional proxy charge. Enforcing an aggregate spend cap with a separate gateway would add operating work and possible charges. [S041] [S068] [S071] [S077] [S221]

## Why the specialist scenario uses Growth

Shape C prices Growth because Passio offers its opt-in no-training and no-retention routing on Growth and Pro. The account must enable it, and some providers and routes are ineligible. Confirm the actual meal-image and text routes and the independent request-log setting before using this price to choose a processor. Nothing in this model buys permission to retain a nutrient snapshot indefinitely. [S019] [S021] [S135] [S136]

If that routing condition changes, compare Starter at the same workload. Take the specialist tokens in each C row, subtract the Starter allowance of one million, then budget one $25 refill per started million above the allowance and add the $99 monthly fee. Replace only the supplier charge in the combined total. The [scenario CSV](cost-model.csv) includes the alternate inputs, refill counts and unrounded totals against P013 and P014. [S019] [S041] [S071] [S077] [S136]

| Men and token scenario | Specialist tokens | Starter refills | Specialist alone | Combined known monthly subtotal |
|---|---:|---:|---:|---:|
| 15 · low | 3,714,000 | 3 | $174 | $174.91 |
| 15 · high | 11,820,000 | 11 | $374 | $374.91 |
| 150 · low | 37,125,000 | 37 | $1,024 | $1,033.06 |
| 150 · high | 118,125,000 | 118 | $3,049 | $3,058.06 |

Starter costs less at the smaller workload. Growth's lower refill price can offset its higher monthly fee at larger volumes. The decision also depends on whether the chosen plan permits the required processing and storage. [S019] [S021] [S136]

## Rate reconciliation and limits

The price IDs below identify stable rows in [prices.csv](prices.csv). The product, plan and unit identify what the provider bills. The [calculation file](cost-model.csv) retains the row references and exact amounts.

| Ledger rows used | Unit and treatment |
|---|---|
| P001 USDA public release, P019 ML Kit barcode, P034 Flutter health | $0 for catalogue rights, on-device decoding and the software license respectively. No fee for a successful barcode match is inferred. Local index distribution, notices and health integration still require work. [S005] [S025] [S098] |
| P024 Apple Foundation Models, P025 ML Kit GenAI | No per-request local inference fee on eligible devices. Unsupported devices fall back to rules, search and typing. [S061] [S084] |
| P026 Firebase AI Logic, P027–028 Gemini 3.5 Flash-Lite Standard | Proxy $0 additional. Paid input $0.30 and output $2.50 per million billed tokens. A prepayment may be required, distinct from consumption in a month. [S068] [S071] |
| P015–016 Passio Growth and Growth refill | $599 monthly including five million tokens, then $10 per million-token refill. The selected photo and text routes share that allowance. Confirm which downstream route qualifies for the chosen retention terms and the right to keep/export historical entries. [S019] [S021] [S136] |
| P021 GPT-Transcribe, P033 Firebase Cloud Functions | $0.0045 per minute of uploaded audio. For the gateway invocation meter alone, $0.40 per million after two million monthly. [S041] [S077] |

**What would change the budget?** In B, count each extra hosted question at the T4 text unit and each additional image at the T2 image unit. If it replaces a text meal, subtract the text unit. In C, unused subscription capacity may cover another meal, but crossing a refill boundary changes the bill in a step. The widths of the C ranges reflect billed tokens, not a claim that the dearer route is more accurate. If a licensed catalogue requires a sales agreement, add its actual quote to the known subtotal. Edamam plan limits and Nutritionix history rights make their cheaper-looking search or display prices insufficient evidence for an exportable diary. [S012] [S013] [S014] [S019] [S021] [S071]

All-in monthly costs, device coverage, store approval, staff time, legal review and unquoted rights are **NOT VERIFIED**. Taxes, general app operations and store memberships are outside this incremental comparison. None of the prices assume a trial, a nonprofit seat discount, a grant or permission to deploy a live service. [S068] [S077] [S078] [S079] [S080] [S081]
