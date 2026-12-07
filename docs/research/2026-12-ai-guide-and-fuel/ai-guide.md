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
