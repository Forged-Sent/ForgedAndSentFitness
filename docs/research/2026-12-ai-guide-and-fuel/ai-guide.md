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

## C. Finding his way through the app

If he asks how to share a finished workout, a truthful pilot answer today is “Sharing a workout isn't available here yet.” An image export, a Rally post and omitting sharing are choices in an open record. The existence of the Train tab gives the guide no basis for inventing a Share button. Help and Ask itself is proposed, with no implementation or verified tests. [S206] [S209] [S211]

| Option the maintainer could offer | What he does and sees | Build and recurring cost | Information needed |
|---|---|---|---|
| Help for this screen, including rules | Tap Help, then a plain-language question. Read an editorial answer in place. A privacy card could explain who can see a food log. A points card could explain the current rule without showing hidden point values. | Small editorial and screen-reader testing task per built screen. No model calls. | Screen ID and the help text shipped with this build. Neither a food entry nor his score is needed. [S003] [S148] [S206] |
| Search with **Take me there** | Type, or dictate with an approved recognizer. Select a result, then open the named screen. If wording is ambiguous, show the matching topics with a short description. | Local search adds synonyms, an index and a destination test per answer. No inference charge. Optional cloud interpretation consumes one text action in [T4's usage model](trade-studies/T4-usage.csv), plus any authorized cloud dictation. | Local version keeps the question on his phone. Hosted version sends the question and eligible help topics to the named processor. A local recognizer alone cannot keep a subsequent hosted request private. [S207] [S032] [S065] [S071] |
| Optional first-days walkthrough | At setup, offer a short walk through built tabs. Let him skip a step, leave, and start again from Settings. A later-day prompt could let him reopen the next step when he chooses. | Authored cards, local progress and skip/replay tests. Zero inference calls. Revising a screen can require editing its card. | Proposed local tour needs only completed step or dismissal. No daily devotional history or inference about how he is doing. Setup and the first-release tour remain dependencies. [S206] [S208] |
| Ask in his own words | Retrieve approved help, then select an answer ID locally or through an approved processor. Display the original answer with **Open page**. A separately chosen generated paraphrase would need claim-by-claim support, a visible help link and a reporting path. | Highest language coverage is a hypothesis. Add evaluation of paraphrases, abstentions and obsolete instructions at every release. Local inference on eligible devices has no request charge. A hosted reply consumes the same text budget as search. | The hosted minimum is the immediate question and a short list of public, shipped help cards. Account records, page history and previous conversation are unnecessary for this option. [S058] [S061] [S071] [S084] [S207] [S213] |

### What counts as an answer

GitBook documents an embeddable help assistant with keyword search, suggested questions and expandable sources. Its assistant can also use connected material and previously viewed pages. A small app can borrow the **question → help article → destination** interaction while choosing a much narrower source collection. Published documentation describes this pattern. It supplies no accuracy measurement for this app. [S213]

A proposed release would ship a small list of reviewed answers. Each carries its wording, search terms, release version and optional destination ID. Build the list from help for features a man can actually use in that release. Exclude proposed contracts, decision alternatives, prototype copy and placeholder destinations. Resolve any returned ID against the list on the phone before drawing a button. A tap opens the ordinary screen under its existing access rules. Opening a page never confirms a write, posts to a group or shares a workout. If nothing fits, show **Browse help**, retain a working Back button, and say when a feature is unavailable. [S086] [S206] [S209] [S210] [S211] [S212]

Test the list with ordinary questions, alternate names, a stale ID from a previous version, an unavailable action, and the same question after a role or screen changes. Count separately whether the guide found the right card, gave an answer with no supporting card, or offered a destination the man could not use. Human readers would check whether someone unfamiliar with the phone could finish the task from the displayed steps. No usability study, device navigation or guide-answer accuracy is VERIFIED. [S206] [S210] [S211] [S213]

### What it can see

For “where do I go?” the route ID, app version and available destinations suffice. Keep field values and visible screen contents out of the request. For help on a private page use generic help for that page. A separate, confirmed food or workout edit can receive only the fields needed for that proposal, as in §B. Never give a guide a general read tool for a member, journal or group. A man seeing a shared item inside the app does not itself authorize sending that item to a processor. Any future group destination would open through ordinary server-enforced group and role checks. No request for help supplies scoring information. [S003] [S086] [S148] [S149] [S212]

The open header-search record already covers local search, hiding the button, or recording a possible hosted direction for later. The separate tour record owns setup placement, skipping and replay. A new guide-scope record would decide whether natural-language action entry also includes grounded help, navigation or developmental guidance through his first days. It would confer no permission to send questions, no tour approval and no workout-sharing decision. [S206] [S207] [S208] [S209]

## D. Choosing a devotional

A man could open **Find a reading**, pick a topic or describe what he wants, and see a single invitation such as “You chose grief. Open a reading selected for that topic?” The sentence would come from a reviewed template. The button would open the existing reading in its own view. The guide would return only a catalogue ID and a permitted reason, with no generated devotional, excerpt, Scripture quotation, interpretation or personal counsel. A bereaved man could also choose **Browse topics** or **Return to today** without explaining his loss. These are design options. [S146] [S147] [T6 selection and costs](trade-studies/T6-devotional-selection.md)

### What the pilot library contains

The maintainer confirmed the v254 readings as the pilot collection. FNS-002 assigns today's reading by local month and day, repeating annually. A local parse of the seed found **366 dated readings** including leap day. All have a headline, opening prayer, reference, reading text, “In Jesus” paragraph, reflection prompt and action. A series label occurs on 29 dates. The optional flags occur on 48 dates for Sent and 55 for Spirit-led. The contract treats both as display text. Each of the 12 month records has a name, theme and tag. The schema has no per-reading field for life situation, review of a recommendation, contraindication, or successor reading. How many readings an editor would approve for grief or new parenthood is NOT VERIFIED. [S146] [S147]

| Proposed use | Minimum information | Relationship to the daily reading |
|---|---|---|
| A reading for what he faces | He selects a topic or supplies words for this search. Local matching can discard the request on dismissal. Hosted matching would disclose those words. | A companion card could open it without changing today's box. Allowing him to substitute it would change FNS-002's scheduled reading and would need a decision on completion and undo. [S042] [S146] [S147] |
| A short series for a season | A chosen topic, reviewed ordered reading IDs and the next position, kept locally. No dates of a birth, death or job loss are needed. | A separate **Continue series** action could sit beside Today. A series that occupies the daily slot would need rules for starting, skipping, resuming and returning to the calendar. [S146] [S147] [S155] [S156] |
| What to read after one he finished | The ID of the reading he just opened or completed and a reviewed next ID. A **Next in series** link needs no profile of his beliefs. | A link after the reader could be optional and unscored. Assigning tomorrow's reading from his history would alter the annual cycle. Opening a suggestion should never itself emit a completion event. [S147] [S148] [S154] |

### What the editors would do

One proposed pilot vocabulary covers grief, anger, reconciliation, loneliness, parenting, work or loss of work, gratitude, rest and service. The list is an editorial starting point. For each theme an editor would read the full entry, record the intended situation, unsuitable contexts, a short navigation label and any deliberate next reading. Another editor would approve or decline the association. Record the reading key and content version so an edit can retire a stale tag. A model might propose a topic from an approved local description. Approval of the actual association would still belong to a person. A cloud tagging workflow would separately need a decision about the material it may receive. [S146] [S147] [S151] [S152]

A proposed publication minimum is one reviewed match for a named reading, two distinct approved matches before offering **Another reading**, and three deliberately ordered readings before advertising a three-part series. These are minimums for the promised interaction. They do not establish pastoral suitability. Leave empty themes unpublished or show a plain no-match message and offer the calendar reading. For a small collection, an editor can inspect every result for each launch theme. Test synonyms, negation, ambiguous terms and unrelated situations with synthetic scenarios. Count inappropriate matches and correct abstentions as well as accepted matches. Freeze ratings before comparing lexical and semantic retrieval. Domain-specific performance and pilot handset latency are NOT VERIFIED. [S146] [S150] [S151] [S152]

### Where other apps draw the boundary

| App | Documented pattern | Relevance to this choice |
|---|---|---|
| YouVersion | Android offers topic keywords, suggestions based on completed plans, and options to sample or save. [S154] | A reader can choose explicitly or resume from history. The page does not establish where its ranking runs. |
| Hallow | Discover searches titles or keywords and distinguishes a single session from a collection and a category. [S155] | A man can recognize whether he is opening one reading or committing to a series. |
| Glorify | Describes a daily devotional and separate multiday audio courses. [S156] | A scheduled devotional and an optional journey can coexist as distinct entry points. |
| Bible Chat | Its terms describe informational and devotional use, exclude medical, psychological and pastoral counselling, and direct people in distress toward human support. [S157] | A published scope gives readers boundaries. The terms alone do not verify the app's response to a particular message. |
| Logos | Smart Search can produce a synopsis with links to the material that informed it. [S158] | A direct link lets the man inspect the original work. In this proposal the guide would use an editorial label and a link, without generating a synopsis. |

### What a private reflection could contribute

| Option for the maintainer | Data read and destination | Consequence |
|---|---|---|
| No free text | Only the topic he taps. The selector reads neither guide prose nor journal entries. | Smallest exposure. He must recognize a topic himself. [S148] [S149] |
| Only what he tells the guide now | The selector accepts an explicit request. Local and hosted variants have different destinations. The journal is outside the input. | Natural phrasing is possible. A cloud option would disclose a concern even if he never kept a journal. [S042] [S148] [S153] |
| Journal-assisted, on device only | With a new permission decision, match a deliberately selected entry locally. Keep text, derived vector and result out of logs, analytics and backups outside the pilot rules. | Requires an explanation at the point of access, a delete path for any derived data and an alternative for unsupported phones. Current local storage alone grants no AI access. [S148] [S149] [S152] |
| He chooses per entry whether to send an excerpt | Preview the selected excerpt, destination and purpose before sending. Any cloud copy would cross the existing Q8 boundary. | Would require a changed, approved journal contract, processor terms and a decision on deletion limits. A tap cannot retroactively amend Q8 or recall provider monitoring data. [S042] [S148] [S149] |

In all four proposals, matching and selection would supply no points or group-visible signals. Choosing a devotional, selecting a topic or mentioning distress would never request prayer from the group. The fast-day prayer action remains a separate explicit action. [S148]

### Distress and the limit of the guide

The decided FNS-008 record covers **one fixed emergency line on the workout Stop screen**, with no symptom list, questions or storage. Its exact words remain an open decision. Neither record approves wording for the guide or a rule that classifies a private spiritual concern as an emergency. [S159] [S160]

For the guide, one option would provide an always-available human-help link and suppress reading suggestions when a man explicitly asks for urgent help. Another would also recognize distress language locally and show separately reviewed help text. The latter adds the risks of missing a cry for help and interrupting an ordinary request about grief. Either would require a guide-specific decision on trigger, locales, wording, destination and fallback before release. There would be no diagnostic questions, therapeutic advice, pastoral interpretation, silent group notification or retained risk label. A false match should be dismissible. No distress detector or safety outcome was tested. [S148] [S149] [S157] [S159] [S160]
