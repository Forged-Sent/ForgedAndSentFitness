---
kind: decision
decision_id: 2026-12-07-guide-system-shortcuts
title: Can he start logging with his phone’s assistant before opening the app?
status: open
decided_on:
decided_by: maintainer
recorded_from: first-release Fuel and guide research of 2026-12-07
affects: FNS-004, FNS-011
supersedes: none
---

## Question

When his hands are chalky, should the phone’s assistant open the right screen, or may it also pass food or workout details into a draft? Siri and Android assistant integrations have different invocation and parameter rules. [S050] [S051] [S052] [S053]

- **A.** Have him open the app himself and start from Fuel or Workout.
- **B.** Offer shortcuts that open an empty food or workout entry screen. Claude's pick.
- **C.** Also accept spoken fields on iOS. Keep Android shortcuts limited to opening the screen.
- **D.** Accept spoken fields on each platform where the exact assistant and language have passed a device test.

**Why B:** A short invocation gets him to the right place without asking the system assistant to handle meal descriptions or set values.

**A in full.** He opens the app as usual. Build no custom voice shortcut and keep microphone permissions inside the chosen entry flow. This is the least work, but he still needs to navigate to the form during a rest. An outside assistant is unnecessary for the proposed flow. [S086]

**B in full.** He can ask for the food or workout screen, unlock the phone where required, then enter the details inside the app. Build two allowlisted destinations and native shortcut definitions. Keep food names and workout history out of shortcut titles, suggestions and URLs. The assistant can still hear the launch phrase before the app opens. Whether a particular phrase works locked or offline needs a device run. [S050] [S051] [S052] [S054]

**C in full.** He starts an iOS shortcut and provides details when prompted. The app opens an editable draft. Build the Swift intent and validate incoming fields in Flutter. Android users get the simpler launch shortcut. This creates two experiences to support. A one-utterance free-text invocation on the lock screen is NOT VERIFIED. Explain who receives the words before he enables the shortcut. [S050] [S051] [S054]

**D in full.** He can start a draft with fields wherever the integration is supported. Show an ordinary launch shortcut elsewhere. This adds language, device, authentication and platform-review work. Android custom App Actions document US English and limits on text parameters. Gemini’s AppFunctions route has a separate preview and submission process. Do not promise the same phrase everywhere. Each assistant’s processing and disclosure terms need review before shipping. [S050] [S051] [S052] [S053]

## Answer

Not answered yet.

## Consequences

Only outside-app entry waits on this answer. In-app dictation and typed entry can be scoped independently. Every proposed shortcut opens the correct user’s screen or an unsaved draft. It cannot save, share, change scoring, prescribe a load or finish a workout. The assistant may hear the invocation before the app can show its own permission screen. [S050] [S051] [S086] [S103]

## Source

[AI guide report](../research/2026-12-ai-guide-and-fuel/ai-guide.md#starting-while-the-app-is-closed) · [T3 · dictation and external assistants](../research/2026-12-ai-guide-and-fuel/trade-studies/T3-dictation.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
