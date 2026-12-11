# ADR-0014 · The AI layer

Status: **Proposed**
Date: 2026-12-07

## What one interface would buy

Fuel and workout entry both need to turn speech or text into fields a man can correct. Help and devotional selection need a narrower result, the ID of something he can open. A common interface could enforce those differences across local rules, native models and hosted providers. The maintainer would still choose which capabilities ship and what context each receives. [S003] [S058] [S062] [S066] [S086] [S147] [S206]

## Proposed interaction

1. **Start from his task.** A Fuel draft could contain candidate food IDs and portions. A workout draft could contain candidate movement IDs, sets, reps, units and a reference to the active set. Keep owner, task, current draft revision and request ID in application code. Pass only fields authorized for that task to the selected interpreter. Reject an unknown action or a reply for a draft he has since corrected. [S005] [S066] [S086] [S087]
2. **Let him fix what was understood.** Present the matched food and serving or each set and its unit. Ask him to choose when a reference is ambiguous. An unrecognized food can go to manual entry. A syntactically valid result may still select the wrong food or load. The confirmation record compares an editable card with the ordinary form and row-by-row confirmation. [S005] [S066] [S076] [S086] [S096]
3. **Save through the feature.** His confirmation would call the same application operation as manual entry, with a client-generated event ID retained through retries. Recheck the owner and draft revision before committing. On cancel, discard the proposal. A timeout after Save can recover the prior result for the same event. The interpreter would have no write credentials, timer control or sharing operation. A spoken command to finish a workout would still go through the workout feature. [S083] [S086] [S199]
4. **Restrict a lookup to reading or navigation.** Local code would resolve an allowed route, help card or reviewed reading ID against the current release. Use reviewed introduction text. A missing match opens the topic list or ordinary help. The guide would never compose a devotional, quote Scripture, interpret a private reflection for a score or provide counselling. Distress would go through the separate human-help choice. [S147] [S148] [S206] [S210]

## Running, disabling and changing a model

Version the task schema, prompt, provider/model identifier and compatible catalogue or help index together. Commands express the action requested; local feature code decides whether that action is currently possible. Keep source material and identifiers needed to review a release in version control. Keep member input, recordings, images and model replies out of logs, analytics and crash attachments. A client version with an unsupported schema would offer manual entry. [S066] [S083] [S086] [S147] [S206]

A personal off switch would keep the usual entry and navigation controls visible. A ministry switch could disable a provider or task without preventing manual entry. For an enforceable hosted allowance, reserve bounded usage before dispatch and reconcile the charge once per request. Reject over-budget requests at the backend even if the client holds an older flag. The amount, scope and reset period of any limit remain open. [S067] [S069] [S220] [S221]

## Alternatives, cost and evidence required

Feature-specific adapters require less initial coordination but can drift on confirmation and privacy. A shared local interpreter avoids a service while narrowing the phrases and devices it can support. A shared hosted interpreter adds operational cost, permission and vendor dependencies. It needs the [outside-services proposal](ADR-0013-outside-services-for-food-entry-and-the-ai-guide.md). Exact latency, reduction in entry time and pilot accuracy are NOT VERIFIED. [S036] [S061] [S065] [S083] [Cost scenarios](../research/2026-12-ai-guide-and-fuel/cost-model.md)

Under [ADR-0002](ADR-0002-emulator-first-firebase.md), contributor builds would inject a recorded-response adapter before any hosted SDK starts. Use synthetic cases with known results, including missing units, invalid IDs, an abandoned draft, a delayed reply, a double tap and a disabled service. Check for zero writes before confirmation, one durable effect after a retry, and successful manual completion offline. Evaluate any new model separately on held-out synthetic utterances before release. Report field errors, abstentions and unintended actions by task. Replay verifies the app’s handling of answers; a live accuracy claim requires a separate measurement. No implementation or model test was performed for this proposal. [S066] [S076] [S083] [S086]

The open [confirmation](../decisions/2026-12-07-guide-confirm-entry.md), [entry processing](../decisions/2026-12-07-guide-entry-processing.md), [task context](../decisions/2026-12-07-guide-task-context.md), [usage limits](../decisions/2026-12-07-guide-usage-limits.md) and [guide scope](../decisions/2026-12-07-guide-first-release.md) records determine whether this proposal would apply. [Devotional selection](../decisions/2026-12-07-guide-devotional-selection.md), [private writing](../decisions/2026-12-07-guide-private-writing.md) and [human help](../decisions/2026-12-07-guide-human-help.md) have their own decisions.

[Guide and evaluation cases](../research/2026-12-ai-guide-and-fuel/ai-guide.md) · [Speech trade](../research/2026-12-ai-guide-and-fuel/trade-studies/T3-dictation.md) · [Model-location trade](../research/2026-12-ai-guide-and-fuel/trade-studies/T4-model-location.md) · [Devotional-selection trade](../research/2026-12-ai-guide-and-fuel/trade-studies/T6-devotional-selection.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
