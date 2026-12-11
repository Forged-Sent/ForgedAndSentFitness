# T3 · Where does dictation happen?

**The weights are a proposal for the maintainer to change.** A man who has chalk on his hands wants to speak a short entry and check the result. The proposed speech decision for Fuel and workout logging would determine whether his audio can leave the phone. The separate shortcut decision would determine whether an operating-system assistant can start an entry. The first-release note requests dictated and typed entry. [S001]

## Options and evidence

Each option ends at an editable transcript. All four designs also offer typing. The cost column is transcription only, in USD per month for 15 / 150 men. Model hosting, parsing, connectivity, support and implementation labor are separate. No accuracy or latency measurement for these phones, speakers or gyms is available. [S031] [S036] [S040] [S045]

| Proposed path | What the man does and when it works | What leaves, terms and store exposure | Recognition evidence, cost and implementation |
|---|---|---|---|
| Local only | Tap the mic, speak, review. Type if the local engine, language pack or permission is missing. Download assets beforehand. [S031] [S032] [S036] [S037] | Proposed fail-closed path. Apple’s older recognizer requires a capability check as well as the request flag. Android’s default service can stream audio. Microphone permission is still necessary. [S034] [S036] [S038] | Local recognition has no hosted usage in this design ($0 / $0). Apple phrase hints and Android API 33 bias strings can help identify vocabulary. Neither proves a weight, rep count or serving was heard correctly. Two native paths need testing. [S035] [S038] [S039] |
| Local plus optional upload | Try local first. When unavailable or the result is poor, offer “Type instead” and a separate “Use online dictation” action explaining the recipient. Charge only for clips he chooses to send. [S034] [S037] [S040] | Local audio stays private until he chooses upload. Proposed in-memory transfer to a proxy and the file transcription endpoint. No silent retry with a cloud provider. [S040] [S042] | Same native work plus consent, proxy and error recovery. At a hypothetical 20% cloud share, $0.405 / $4.05 before bill rounding. The second recognizer's benefit needs a paired field test. [S040] [S041] |
| OpenAI upload | After permission, tap and speak on a connected phone. Upload a bounded clip. If offline, type. [S040] | Every voice entry goes via the proposed proxy to OpenAI. Its endpoint table lists no training, abuse-monitoring content retention or application-state retention for audio/transcriptions. Other endpoints have different rules. The proxy would need its own no-content logging policy. [S042] | GPT-Transcribe supports keyword hints, at $0.0045/min. Estimated $2.025 / $20.25. One common network adapter. Legacy Whisper and GPT-4o transcription models have an announced February 26, 2027 shutdown. [S040] [S041] |
| Google V1 upload | After permission, record a short clip, send synchronously, edit the text. Typing covers a lost connection. [S044] | Every clip goes via a proxy to Google. Under V1 without opt-in logging, Google describes processing synchronous audio in memory and temporarily logging request metadata. Asynchronous results have a different retention period. [S044] | Word and phrase adaptation depends on the model. At the V1 non-logging rate, $9.36 / $106.56 with the full monthly account allowance available. V2 Standard would cost $7.20 / $72.00. Its privacy terms need separate verification before using that tariff. [S043] [S044] [S045] |

**Workload assumptions.** Six ten-second mono clips per man per day across the entire app, for 30 days. Multiply people by days by clips by seconds and divide by 60. Assume every clip uploads in each cloud-first comparison, one fifth upload in the optional fallback and none upload in the local option. Multiply by that cloud share, subtract the available account allowance down to zero, and multiply by the duration rate. For these whole-second clips Google's per-request rounding adds nothing. Reusing an account with other workloads could reduce the available allowance. No nonprofit discount or signup credit is assumed. [Scenario inputs and exact outputs](T3-usage.csv). [S041] [S043]

## Scores

Ratings are research judgments under the [method](../method.md). Accuracy is tied because vocabulary support and vendor claims do not establish a difference on this task. Ease assumes working connectivity for the upload paths and some unsupported devices for the local path. [S032] [S033] [S036] [S040] [S045]

| Criterion (proposed weight) | Local only | Local plus optional upload | OpenAI upload | Google V1 upload |
|---|---|---|---|---|
| Privacy (20) | 5 · No audio leaves on a supported strict path | 4 · Only expressly selected clips leave | 2 · Every submitted clip leaves | 2 · Every submitted clip leaves |
| Accuracy (16) | 3 · Bias available but field accuracy unmeasured | 3 · Retry offers another transcript with no proven gain | 3 · Keyword hints without gym measurements | 3 · Phrase bias without gym measurements |
| Ease (15) | 3 · Older or unprepared devices need typing | 4 · More devices can dictate with one extra opt-in step | 4 · Same interaction across connected phones | 4 · Same interaction across connected phones |
| Offline (12) | 4 · Works after a compatible locale is installed | 4 · Local path still works after preparation | 1 · Upload needs network | 1 · Upload needs network |
| Cost (10) | 5 · No hosted transcription minutes | 4 · Fraction of minutes billed | 4 · Low published duration charge | 3 · Higher recurring cost after allowance |
| Terms (8) | 4 · Native SDK and plugin licence review | 3 · Both SDK and processor terms | 3 · Endpoint-specific retention documented | 3 · Non-logged sync path documented |
| Store policy (7) | 4 · Microphone disclosure and permission | 3 · Disclose transfer and microphone use | 2 · All voice input crosses processor boundary | 2 · All voice input crosses processor boundary |
| Maintenance (7) | 2 · Two native capability checks and fallbacks | 1 · Two local engines plus proxy and consent | 4 · Single bounded-request path plus proxy | 3 · Proxy plus recognition and logging configuration |
| Independence (5) | 4 · No hosted supplier but two OS dependencies | 4 · Native path survives provider loss | 2 · Remote model lifecycle and availability | 2 · Remote model and project dependency |
| Weighted mean / 5 | 3.85 | 3.48 | 2.76 | 2.59 |

Multiply each rating by its weight, sum, then divide by the sum of weights. [Ratings and reasons as CSV](T3-scores.csv).

## Sensitivity and risks

With other weights redistributed proportionately, local-only leads at the proposed weights. The local-plus-upload path ties it when ease rises from 15% to 37.956% and leads above that threshold until the ease-only endpoint, where the two upload options also tie. OpenAI upload ties local-only when maintenance rises from 7% to 39.806% and leads above that threshold. Both are feasible changes. No other single weight produces a different sole leader. At 100% accuracy all four tie. Google V1 cannot become the sole leader by reweighting these ratings because OpenAI upload matches or exceeds every one. [Calculation inputs](T3-scores.csv).

| Path | Severity and condition that could change the ranking |
|---|---|
| Local only | **High** if “on device” quietly uses the default recognizer. Android can ignore the offline preference. The Flutter plugin's upstream Android factory can fall back when a local recognizer is unavailable. Check the pinned implementation before committing to a privacy promise. **Medium** if many pilot phones lack assets and men must type. [S036] [S038] [S046] [S047] |
| Local plus optional upload | **High** if an error sends a previous clip without informed choice. **Medium** if men repeatedly need fallback and have to repeat themselves. Additional coverage could justify this complexity if the ease weight crosses the threshold. [S034] [S037] [S040] |
| OpenAI upload | **High** if a nearby voice or a private entry is captured and transferred unintentionally. **Medium** if service or model retirement interrupts dictation. Its lower integration burden may matter more than the current rating implies. [S040] [S041] [S042] |
| Google V1 upload | **High** if logging is enabled or audio is put in a storage bucket. **Medium** if the pilot needs different locale support or shares the free allowance. It could rank higher with measured task accuracy or an existing, appropriately governed integration. [S043] [S044] [S045] |

**What the records need.** Decide local-only, optional online fallback, cloud as the usual path, or typed-only for the pilot. Name the allowed recipient, failure behavior and consent point. Decide external assistant entry separately because handing audio to an assistant can precede any in-app microphone use. Keep “Save” in the proposed confirmation decision. No choice has been accepted. [S001] [S034] [S036] [S042] [S044]
