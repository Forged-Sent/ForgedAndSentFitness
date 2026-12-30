---
kind: decision
decision_id: 2026-12-06-settings-download-my-data
title: Where does he download his data, and what does it gather?
status: decided
decided_on: 2026-12-26
decided_by: maintainer
recorded_from: the overnight run of 2026-12-06, writing the proposed contract FNS-015 (Settings)
affects: FNS-015, FNS-003
supersedes: none
atlas_item: c-settings-export
code: Settings-Q2
option: A
proposed_by: sfcsmithc-afk
answer_number: 224
---

## Question

Q8 keeps journal and body data on the phone for the pilot, "with manual export". No export is built or scheduled (FNS-003); what the screening answers of plan setup do in an export is open (record `2026-11-24-fns-007-item-12-backups-sign-out-export`, in pull request #109). Prototype v254's Settings has "Download my data: Save a copy of everything you've logged", once a day. How the journal's own export works is asked in record `2026-12-06-journal-export` (pull request #134), whose choices B and C also put a file in Settings; the two records are best answered together. What each area puts in an export is that area's contract to say; this asks whether Settings has one download for every area, and what it gathers.

- **A.** One "Download my data" in Settings that saves one file holding what every built area keeps on this phone, each part as its own contract says. Claude's pick.
- **B.** No row in Settings: each area exports from its own page, the journal from the journal.
- **C.** Only the export Q8 asks for: the journal and body data, from Settings, and nothing else.

**Why A:** a man looking for all he has kept finds it in one place, and each area still decides what of its own goes in.

**A in full.** He taps "Download my data", is told the file holds private things such as his journal, and saves or shares one file he can open. It costs one export that asks each built area for its part, a file format a person can read, the phone's save or share sheet, and tests that each area's part is there and nothing of another man is. Later, every new area adds its part in the pull request that builds it. Privacy: once saved or shared, the file is outside the protection of the app, and it holds his most private data; the screen says so before he goes on. No safety, scoring or licence consequence, provided scripture text he did not write is left out.

**Pros of A:** Everything he kept, in one place · Each area still decides its own part.

**Cons of A:** Once saved, the file holds his most private data outside the app · Every new area must add its part.

**B in full.** He exports his journal from the journal and other data, where there is any, from each page. It costs an export for each area that has one, each with its tests. Later, there is no one place for all of it, and each new area decides again. Privacy as A, part by part. No safety, scoring or licence consequence.

**Pros of B:** Each export sits with its own data.

**Cons of B:** No one place for all of it · Each new area decides again.

**C in full.** He taps "Download my data" and gets his journal and his body data. It costs A narrowed to two areas. Later, workouts and days are not in it, so a man moving phones without an account has no copy of them. Privacy as A. No safety, scoring or licence consequence.

**Pros of C:** Smaller: only what Q8 asks for.

**Cons of C:** Workouts and days are left out, so a man without an account has no copy of them.

## Answer

**A.** One "Download my data" in Settings that saves one file holding what every built area keeps on this phone, each part as its own contract says.

Proposed by sfcsmithc-afk in [answer 224](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/224). Accepted by the maintainer on 2026-12-26.

## Consequences

What waits on it: the Export item of Settings in the Atlas and the export section of the proposed contract FNS-015 (`docs/features/settings/requirements.md`). What the journal's own part holds stays with FNS-003, and what the screening answers do stays with their record.

This record does not approve FNS-015 or change FNS-003.

## Source

Q8 on the [Decisions page](../reviews/2026-11-10-prototype-to-flutter/01-DECISIONS.md). The prototype v254 (`versions/app-v254.html` on branch `app/v241-bold`, the commit the Atlas pins): the Settings section "Download my data" (`h-s-export`), described here and not decided. Written as an open record by the overnight run of 2026-12-06 (the maintainer's decision D1 of 2026-12-05), branch `claude/contract-settings`.

Recorded on 2026-12-26 by the workflow `decision-record.yml` from [answer 224](https://github.com/Forged-Sent/ForgedAndSentFitness/issues/224), which sfcsmithc-afk posted and the maintainer accepted. It is decided only once the pull request that carries this change is merged.
