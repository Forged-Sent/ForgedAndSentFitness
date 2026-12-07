# ADR-0013 · Outside services for food entry and the AI guide

Status: **Proposed**
Date: 2026-12-07

## Why the boundary matters

A man can dictate locally and still send his meal to a provider when the app interprets the transcript. A remote barcode lookup reveals the product he scanned. Sending a photo can reveal people or places in the background. Saving nutrients in the diary raises a separate question about the catalogue licence, even when a service forgets the query. The first-release scope record remains open. [S001] [S003] [S008] [S012] [S036] [S065] [S142]

## Proposal for the maintainer

For each approved remote task, describe exactly which fields cross from the phone, who receives them, why, how long each party keeps them and what survives withdrawal. Show that information before the first transfer. Give the man a manual path from the same screen. Keep the operation local when consent is absent, the device is offline or the service is disabled. Never send a queued photograph or recording later just because connectivity returns. These are proposed contract conditions. Apple explicitly addresses permission for sharing personal data with third-party AI. [S103] [S214]

| If the maintainer selects… | Proposed data flow and consequence |
|---|---|
| A bundled food catalogue | Import a licensed release during preparation. Search and match on the device. Keep a confirmed serving and nutrient snapshot with its source ID and vintage. USDA permits reuse; commercial caching and continuing access can depend on the plan. Check export and survival after termination before selecting another catalogue. [S005] [S007] [S012] |
| A remote food lookup or model | Give each task an explicit input allowlist. Send the code or food query only when the man chooses lookup. For photo entry offer crop and review, re-encode the chosen pixels locally and discard auxiliary metadata before upload. For cloud speech disclose the audio recipient separately. Record provider and subprocessor retention exceptions. A stripped image can still identify its setting. [S036] [S042] [S072] [S135] [S136] [S142] |
| A managed proxy or an app-owned gateway | A managed Firebase AI Logic proxy can hold the Gemini service key. An app-owned callable could authenticate the caller, check app attestation, allowlist the task, reserve capacity and use a bound secret for one provider. Keep identities out of model input. Grant neither path a means to read the diary or group records. A shared spending ceiling needs enforceable accounting across requests. [S065] [S067] [S069] [S070] [S221] |
| Exchange with the platform health store | Ask separately about meals, water and direction. Track which entries Fuel wrote, edits, deletions and retries. Explain that platform settings can create another copy. A photo-processing permission or account sign-in would convey no authority to read Health data. [S099] [S101] [S126] [S127] |

## Alternatives and release evidence

A local catalogue and manual entry avoid runtime vendor disclosure but leave unsupported food matches and automatic photo entry to resolve. A specialist can combine recognition and food lookup, at the price of different retention, licensing and minimum spend. A general hosted model can propose candidates while the local catalogue supplies the nutrient values. Compare the complete options before choosing any combination. [S005] [S019] [S021] [S066] [S135] [Fuel](../research/2026-12-ai-guide-and-fuel/fuel.md#first-release-options) · [Monthly model](../research/2026-12-ai-guide-and-fuel/cost-model.md)

Before enabling a proposed transfer, verify the signed terms, actual recipients, retention and export rights for the selected plan. Test denial, cancellation, timeout and manual recovery with synthetic fixtures. Contributor and CI builds would use recorded responses and the existing demo environment. A live deployment, device run, permission grant, receipt of a payload or approved contract is NOT VERIFIED. [S003] [S083]

The open [food-source](../decisions/2026-12-05-fuel-food-source.md), [barcode lookup](../decisions/2026-12-07-fuel-barcode.md), [saved meals and recipes](../decisions/2026-12-07-fuel-saved-meals-and-recipes.md), [photo](../decisions/2026-12-07-fuel-photo-entry.md), [dictation](../decisions/2026-12-07-guide-dictation.md), [processing](../decisions/2026-12-07-guide-entry-processing.md), [task-context](../decisions/2026-12-07-guide-task-context.md), [usage limits](../decisions/2026-12-07-guide-usage-limits.md) and [health exchange](../decisions/2026-12-07-fuel-health-sync.md) records govern the respective choices.

[Food data trade](../research/2026-12-ai-guide-and-fuel/trade-studies/T1-food-data.md) · [Photo trade](../research/2026-12-ai-guide-and-fuel/trade-studies/T2-photo.md) · [Hosting trade](../research/2026-12-ai-guide-and-fuel/trade-studies/T4-model-location.md) · [Health trade](../research/2026-12-ai-guide-and-fuel/trade-studies/T5-health-sync.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
