---
kind: decision
decision_id: 2026-12-07-guide-dictation
title: Who can hear a spoken food or workout entry?
status: open
decided_on:
decided_by: maintainer
recorded_from: first-release Fuel and guide research of 2026-12-07
affects: FNS-004, FNS-011
supersedes: none
---

## Question

He wants to log food and sets in his own words. When he taps the microphone inside the app, may a recording leave his phone, and what can he do when recognition is unavailable? The first-release request is still an open note. [S001]

- **A.** Offer typing and the ordinary entry screens, with no in-app microphone.
- **B.** Offer a microphone when the phone can transcribe locally. Otherwise let him type. Claude's pick.
- **C.** Try local speech first and offer to send a short clip to a named service if he chooses.
- **D.** Use a named online transcription service for spoken entries, with typing available offline.

**Why B:** It gives him voice entry between sets on a compatible phone and a predictable answer about who hears the recording.

**A in full.** He types the meal or uses the usual fields for his sets. This is the smallest build and avoids an app audio processor or speech-service terms. It leaves one-handed voice entry for later. The app would promise only that its own recorder is off.

**B in full.** He taps once, speaks, then sees editable words. If his phone lacks the recognizer, permission or language files, show the text field and explain why. Build and test separate native capability checks. Android’s ordinary offline preference can be ignored, and the inspected plugin implementation can fall back to the system default. A local-only promise needs a verified fail-closed path. Gym accuracy remains unmeasured. [S032] [S034] [S036] [S038] [S047]

**C in full.** He can type or deliberately send one clip after seeing the recipient and what may be heard in the background. Build B plus a bounded recording, a consent screen, a proxy, expiry and failure handling. It adds another attempt when local recognition fails. Review that endpoint’s retention terms and include its billed minutes. No background retry would send a cancelled clip. [S040] [S041] [S042] [S044] [S103]

**D in full.** He sees that the microphone needs a connection and who receives the clip before he starts. Build one transcription path, a short recording limit and typing on denial or outage. This can simplify platform coverage but makes each spoken meal and nearby speech available to a processor. Provider pricing, processing terms and future model changes become operating constraints. Confirm units and quantities from the draft. [S040] [S041] [S042] [S043] [S044]

## Answer

Not answered yet.

## Consequences

Dictated Fuel and workout entry in the requested first release wait on this answer. Typing can proceed under the relevant entry contract. Any permission to transcribe applies to audio only. A hosted interpreter receiving the resulting words needs its own authority. No option grants group access, awards points or changes a saved entry by itself. [S001] [S003] [S065] [S086] [S103]

## Source

[AI guide report](../research/2026-12-ai-guide-and-fuel/ai-guide.md#a-dictation-for-food-and-workouts) · [T3 · dictation](../research/2026-12-ai-guide-and-fuel/trade-studies/T3-dictation.md) · [Source register](../research/2026-12-ai-guide-and-fuel/sources.csv)
