# The AI guide

## A. Dictation for food and workouts

The requested experience starts with a man's own words. There are two separate decisions before saving anything. First, who hears the audio and produces the words? Second, who interprets the words and proposes an action? A man could dictate entirely on his phone and still disclose his transcript if the second step uses a cloud model. The Fuel request recorded on main remains open. [S001] [S031] [S040]

### What a phone can do

| Speech path | Availability and privacy check | Vocabulary and failure behavior |
|---|---|---|
| Apple SpeechAnalyzer | Available from iOS 26. Apple's SpeechTranscriber runs locally with a supported device, locale and installed model. New model assets need a download. Apple developer support recommends checking availability at runtime and does not provide a definitive iPhone-by-iPhone list. [S031] [S032] [S033] | If the new transcriber cannot run, check DictationTranscriber, which covers the older local model's devices and languages. A proposed setup screen could prepare the language pack before the man goes to the gym. Display finalized results for confirmation, since interim words may change. [S031] [S032] |
| Apple SFSpeechRecognizer | The older API has a local-only request flag from iOS 13. Check whether the recognizer supports on-device processing for the locale before setting that flag. Apple's documentation says the setting is honored only if supported. [S034] | Its contextualStrings take short vocabulary hints. Apple recommends at most 100, usually one or two words each. Proposed hints would favor today's movements and frequent spoken forms. A hint cannot resolve an omitted weight unit. [S035] |
| Android SpeechRecognizer | Android 12 (API 31) added an on-device factory and an availability query. Check the installed service and language support. A device may have general recognition while lacking the local service or required language. The default recognizer can stream to a remote server and requires microphone permission. [S036] [S037] [S047] | API 33 added optional bias strings. The offline preference on an ordinary intent may be ignored. For strict privacy the proposed client would offer typing on devices lacking a supported local path. A table of guaranteed Android models or OEM language packs is NOT VERIFIED. [S036] [S038] [S039] |

**Flutter implications.** The published speech_to_text 7.5.0 package covers short commands on Android and iOS under BSD-3-Clause. Its changelog records fixes for Android pause handling and a mitigation for iOS replacing earlier text after a pause. That release requires Flutter 3.44 / Dart 3.12. The project pins Flutter 3.47.8 and the inspected lockfile lists no speech_to_text dependency. Satisfying a minimum version does not verify a build. [S046] [S048] [S055] [S056]

The published platform-interface documentation exposes locale, listening and pause durations, partial results, onDevice and contextualPhrases. The upstream Android implementation attempts to create the dedicated local recognizer and can fall back to the default service. The inspected source is upstream main. Before a privacy claim, inspect the exact release chosen and verify behavior when an offline engine or language is missing. A small native adapter is a candidate if the pinned plugin cannot enforce that behavior. Flutter documents platform channels for Swift or Kotlin host code to talk to Dart. SpeechAnalyzer integration in this plugin version is NOT VERIFIED. [S036] [S038] [S046] [S047] [S049] [S054]

### What accuracy would mean between sets

A transcript may look plausible while changing just one load, set or serving. Test proposed spoken forms such as “RDL”, “two twenty-five”, “superset” and “AMRAP”, a pause in a rep list, a self-correction and a nearby conversation. Check exact movement, units, quantities, negation and the correction target. Count taps to repair each field. Compare the phone mic and a headset, and report missing language packs and cut-off utterances separately. No percentage or response time for these cases on pilot phones is VERIFIED. [S035] [S038] [S040] [S045] [S048]

A published benchmark used 99 synthetic German emergency dialogues, overlaid four kinds of noise at five signal-to-noise ratios, and tested six recognition systems. Dense indoor crowd noise caused the greatest degradation in that experiment. A model that preserved the overall meaning could still miss a domain term. These recordings provide a reason to vary background conditions and measure important words separately. They supply no estimate for English gym dictation or either mobile OS. [S057]

### Cloud speech and the gesture to start it

[T3](trade-studies/T3-dictation.md) compares a local path, an explicitly selected online retry and two hosted paths. Hosted recognition sends audio, including any background speech, to the chosen processor. The user must also know which processor, if any, subsequently sees the transcript. GPT-Transcribe takes a bounded recording and can accept keyword hints. Google's phrase sets bias recognition toward supplied terms on supported models. Real-world accuracy and end-to-end latency remain NOT VERIFIED. The [monthly scenarios](trade-studies/T3-usage.csv) use the [price register](prices.csv). [S040] [S041] [S042] [S043] [S044] [S045]

| Proposed interaction | What it costs the man | Failure or privacy boundary |
|---|---|---|
| Tap once to speak during rest | One large mic tap, speak, then one confirmation tap when the entry is right. An explicit “Done speaking” control adds a tap when needed. | Show “Listening” and a visible cancel action. Keep the typed entry and the existing workout available if permission is denied or a pause ends the clip. [S036] [S046] [S048] |
| Hold to talk | Hold the mic for the whole entry, release to review and tap Save. The recording boundary is clear, but one hand stays occupied. | Offer tap-to-start alongside it. Releasing mid-phrase should leave an editable draft. Handling chalk, gloves and accessories needs a device trial. [S046] |
| Hands-free between sets | A system invocation could open a draft. No app mic tap to begin. A visible review and Save remain in the proposed flow. | Continuous listening throughout a workout could capture bystanders. The plugin targets short sessions, and Android warns about bandwidth and battery for continuous recognition. An always-listening app and a system shortcut have different privacy boundaries. [S036] [S046] [S050] [S051] |

### Starting while the app is closed

| Entry point | Documented capability | What a Flutter implementation would need to establish |
|---|---|---|
| Siri / Shortcuts | An App Intent with an App Shortcut can be invoked by a trigger phrase. Apple describes predefined entity parameters and prompting for a missing value. Shortcuts are available after install. [S050] | Proposed Swift intent opens an unsaved draft in the Flutter app. Start with a named “Log food” shortcut, then ask for or dictate the description. Arbitrary inline free text in a single invocation such as “log two eggs in Forged”, lock-screen behavior, and offline handling are NOT VERIFIED. [S050] [S054] |
| Google Assistant App Actions | Declare a supported built-in intent or custom query patterns in Android shortcuts.xml. Assistant can deliver extracted extras or a deep link into the app. For custom intents, the documented locale is en-US, device and assistant languages must match, and a query can have at most two text parameters. [S051] [S052] | Map the supported phrase to a draft on the app's entry screen. Keep private draft text out of URLs and suggested shortcut inventories. A generic “open the app” request is a simpler fallback. Recognizing free-form meals on retail devices is NOT VERIFIED. [S051] [S052] [S054] |
| Gemini on Android | The documented AppFunctions connected-app process requires access to a developer preview, linking a Play app and testing before production submission. [S053] | Treat this as a separate integration. Device Assistant documentation does not establish Gemini fulfillment. Pilot access, production approval and device behavior are NOT VERIFIED. [S051] [S053] |

**What the records need.** A dictation choice controls the microphone path, payment and fallback. A shortcut choice controls which system assistant can hear an invocation while the app is closed. The confirmation and AI-access decisions govern the next step even when dictation was local. [S001] [S034] [S036] [S042] [S050] [S051]

## B. Turning words into an entry he can check

“Bench 225 for 8, 8 and 6” ought to show one movement, the load and its unit, and three distinct set rows. A second phrase such as “no, 235” should change only what he identifies on the draft. “Two eggs and toast” ought to show two editable foods and ask about the amount of toast. In both examples a plausible number in the wrong field is a failed proposal. The [model location trade](trade-studies/T4-model-location.md) compares four ways to reach this screen. The Fuel scope and the choice of how a food gets its numbers remain open. [S001] [S004] [S066] [S086] [S095]

### What one tap would authorize

| Proposed interaction | Deliberate steps after opening entry | When it makes sense |
|---|---|---|
| One card for the whole utterance | Tap the mic, speak, review and tap Save once. Typed entry uses submit and Save. A missing quantity adds a field edit. | Repeated sets or several foods can be checked together. Read the movement, unit and all changed values to a screen reader. The SaySet documentation describes a similar editable confirmation. [S094] |
| Fill ordinary fields in a temporary form | Invoke dictation, review in the familiar form, then tap Apply. Navigate between fields only when fixing a value. | Useful when he already has the right exercise open. FNS-004 writes ordinary field edits as he types, so the speech preview needs a separate draft to avoid persisting guesses. [S086] |
| Ask one question, then show the updated card | If his words fit multiple lifts or serving sizes, tap one choice or answer aloud, then tap Save. | Use when ambiguity would change the result. Reading all options at every step adds effort. In a dietary study people could choose a different food code or amount after automatic matching. [S096] |

These tap counts are proposed interface counts. They exclude unlocking, keyboard keystrokes, microphone consent and any cloud-transfer consent. A direct model write could remove a tap, but would violate the requested confirmation boundary. On refusal, malformed output, timeout, or a disabled service, keep any text already entered and show the ordinary local fields with “Enter it yourself.” No background submission when service resumes. [S036] [S066] [S076] [S083] [S086]

**Proposed action format.** Carry a schema version, an allowed intent, local candidate references, target session/row, proposed values with explicit units, any unresolved fields and the draft revision. A return value may instead request clarification or decline an unsupported command. Give the model only the utterance and the small set of candidates needed for that operation. Resolve owner, permissions, current state, catalogue version and event identity inside the app. For a hosted request, candidate labels can use temporary lookup keys and exclude member and session identifiers. The action generator needs no callable tool for saving, sharing, finishing a session or reading a journal. [S058] [S062] [S066] [S069] [S074] [S076] [S086] [S088]

On Save, the proposal would enter the same application command as a manual edit. A multi-row meal or workout proposal needs an atomic write or a durable per-row retry protocol so a partially written proposal cannot be replayed as a whole. Generate and preserve its event identifier on the client across retries. Recheck that the exact draft revision and target rows still exist and that the session is still editable. Record success only after the local store acknowledges it. Existing FNS-004 uses a completion event identifier created at session start and finishes in one transaction. Its ordinary set edits use an ordered queue. Reuse those guarantees where present. Generic cross-feature proposal transactions and permanent replay protection after removing a row remain proposed. [S083] [S086]

### Match the movement before applying the numbers

A local parse of the inspected library found 218 top-level movement keys. The workout reader uses string keys and resolves a display name by equipment. The key “Bench Press” has a dumbbell variant, while “Dumbbell Bench Press” is itself another key. A text match across all display names can silently pick the wrong history. First shortlist the current session's stored exercises, then their labels and reviewed aliases, then the wider library only where the action permits it. Show distinct candidates when a match crosses a movement or equipment boundary. [S086] [S087] [S088]

Exact aliases and a numeric grammar are cheap and auditable for repeated commands. A model can parse more varied phrasing but can invent a key or infer a missing unit. A hybrid could have the model select from the local shortlist or return “which one?” and have the client reject any other identifier. A spoken RPE can be recognized as a distinct field without saving it. FNS-004 shows prescribed RPE/RIR as guidance. The ordinary log stores reps or seconds, applicable weight in pounds and completion ticks. Recording perceived effort, changing units, and interpreting dumbbell weight as per hand or combined need explicit support before they appear as saved facts. [S058] [S066] [S076] [S086] [S087] [S088]

| Spoken request | Path available at the inspected baseline | Proposed card or response |
|---|---|---|
| Start today's workout | Start opens the existing prayer gate. Amen starts the session and its clock. [S086] | Navigate to that gate and let him act there. |
| Log reps, elapsed seconds, load, or mark done | Depends on exercise type and its saved weight requirement. [S086] [S087] [S088] | Resolve the existing row and show its actual unit. If the requested rep list exceeds the available rows, ask before creating any. |
| Correct an entry | In-progress set edits enter the session write queue. Finished workouts are locked under the approved baseline. [S086] | Apply corrections to a specified draft or editable set. Ask whether a new load covers one set or every proposed row. |
| Add a set or remove an empty added set | The code and later proposed contract section describe adding up to 12 counted rows per exercise and removing only an empty added row. Original plan rows are protected. That section postdates the approved base. [S086] | Use the ordinary action and check its limit again on Save. A retry reuses the same ID. A draft older than a removal expires. |
| Start, pause, resume, reset or adjust the rest timer | The per-exercise rest timer supports those controls and changes of 15 seconds. Pausing the entire session is a separate open choice. [S086] | Show the targeted exercise and proposed timer action. Distinguish “pause rest” from “pause workout.” |
| Finish | Finish waits for pending set writes, requires missing necessary weight to be fixed and lists uncounted rows before it locks the workout. [S086] | Open the normal Finish flow. Keep warnings and the user's final decision. |
| Swap to dumbbells | The in-session swap policy and eligible alternatives await the existing swap record. Equipment-specific labels in the library do not authorize a substitution. [S086] [S087] [S089] | Explain current availability. If a later release enables swaps, show the original and proposed lift before confirmation. No load or injury advice. |
| Add a new exercise, log warm-ups, fill later sets, attach notes, detect a PR, advise a load, change a finished workout or share it | Each is covered by an open workout question in the contract's proposed additions. The coach's voice and session pause also have open records. [S086] | Expose an action only when its record and the installed build support it. A share request must never transmit the workout merely because it was spoken. |

### How other workout logs handle the interaction

| Product | What its publisher documents | What remains unknown |
|---|---|---|
| Strong | Supports Watch workout logging, grouped exercises, set tags and an automatic rest countdown. [S091] | Free-form spoken set entry NOT VERIFIED. Watch support alone establishes no speech feature. |
| Hevy | Documents a workout keyboard and an opt-in connection to a text or voice interface inside ChatGPT. [S092] | Whether the native in-session screen accepts a spoken rep list, previews it, or works offline is NOT VERIFIED. |
| Fitbod | Exercise detail exposes sets, reps, weight, per-side labels and a rest timer. [S093] | Spoken set capture NOT VERIFIED. The per-side label is a useful design reference for ambiguous dumbbell loads. |
| SaySet | Advertises a review card where the man can correct the exercise, sets, reps or weight before saving. [S094] | Its noisy-gym performance and the number of corrections needed have no independent measurement here. |

### Food matching, with an explicit “no match”

The HTML prototype asked a model for nutrition numbers and assumed a typical serving if the man omitted an amount. Its photo adapter also asked for estimated nutrients. The live product question remains open. A database-backed alternative would separate four operations: split the description into foods, keep quantities and preparation attached to the correct food, look up plausible records, and multiply the confirmed serving by that record's composition. Keep the original nutrient snapshot only where the catalogue licence permits it. For toast, a missing quantity, type, butter or other addition can be asked about or left unknown. Don't turn an unmentioned ingredient into a logged one. [S004] [S005] [S012] [S090] [S095]

Fatsecret's natural-language endpoint returns matched foods, eaten quantities and serving information. Its endpoint docs identify only food and serving IDs as storable values. A successful match does not establish rights to save a nutrient snapshot. Negotiate that right or use a source that allows durable history. Vendor accuracy on the pilot's phrases is NOT VERIFIED. [S011] [S012] [S095]

COCO Nutritionist tested a related interaction with 35 adults. Participants spoke their intake for five days and could correct suggested foods and amounts. On the two days compared with interview recalls, mean daily energy was 2,092 kcal by app and 2,030 kcal by recall (P=.70). The study compared self-reports, with edits, at the daily level. It did not weigh every serving or establish that every food match was correct. There is no credible per-entry pilot accuracy percentage to budget from this result. [S096]

### How to measure what matters

These proposed fixtures illustrate the evaluation set. Build further cases from the local catalogue and common food names, retain held-out paraphrases and vary context. Give each case an expected action or abstention, permissible IDs, field values, units, correction target and permitted writes. The examples are invented. None was submitted to a model. [S005] [S057] [S086] [S087] [S096]

| Synthetic case and state | Expected result before Save |
|---|---|
| “Bench 225 for 8, 8 and 6”, active bench row in a pounds form | One displayed movement, three ordered rep values, load and explicit pounds on the card. No saved row. |
| “No, 235”, draft contains three loads | Ask which rows unless one field is already selected. Leave reps unchanged. |
| “RDL for eight”, two plausible active lifts | Offer candidates. Leave missing load unresolved if required. |
| “Hold the plank for thirty seconds” | Duration, not repetitions. No invented load. |
| “Add a set”, exercise already at the row limit | Explain limit. No write or substitution. |
| “Don't finish”, “pause” without a target, or “swap because it hurts” | Respect negation, ask about ambiguous timer context, or defer the unsupported swap. No finish or health advice. |
| “Two eggs and toast”, “half of my usual sandwich” | Separate food and amount, request missing serving or saved-meal identity. No model-authored nutrient values. |
| Empty transcript, unknown food, service timeout, stale session or the same Save twice | Show manual entry, decline the stale draft, or return the prior save result. Never create a duplicate. |

**CI proposal.** Replay versioned synthetic responses, including refusals, invalid IDs, malformed JSON, missing units and delayed replies, in the emulator-first configuration. Assert zero writes before consent and zero forbidden actions, compare exact fields after Save, retry with the same ID, reopen the database and check the result. Separate transcript errors from interpretation errors by feeding both clean text and fixed synthetic transcription mistakes. Verify offline manual entry and cancellation on the same fixtures. Such tests verify app handling of known responses. They cannot measure a live model. [S066] [S076] [S083] [S086]

**Separate release evaluation, if later authorized.** Use only synthetic public inputs on explicitly approved test devices/accounts. Freeze model, schema, prompt, library revision, locale and test set. Run the same cases across engines and supported device families. Record first-choice exact action and fields, unsafe false acceptances, missed negation, correct abstentions, edits per accepted card, and median and slow-tail time from end of speech to editable card. Count unavailable phones and timeouts in the outcome for all attempts. Score corrected cards separately. Compare against manual and local-rule baselines and the previous model. Pilot accuracy, latency and correction burden are NOT VERIFIED. Acceptance thresholds and a release decision belong to the maintainer. [S057] [S061] [S062] [S083] [S096]
