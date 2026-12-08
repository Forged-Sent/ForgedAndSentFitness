---
kind: decision
decision_id: 2026-12-07-body-data-in-the-phones-encrypted-backup
title: His weigh-ins and progress photos may be kept in the phone's encrypted backup
status: decided
decided_on: 2026-12-07
decided_by: maintainer
recorded_from: conversation of 2026-12-07
affects: FNS-002
supersedes: none
option: B
---

## Question

Should his body data kept on the phone, his weigh-ins and his progress photos, be in the phone's own backup? Today's proposed section (FNS-002, in the batch pull request #153) keeps his weight per date in his database file. The phone's own backup copies that file, as it copies the journal. That section left open whether body data should be kept out of the backup, and no record asked it.

- **A. Kept out of the phone's backup.** A phone restored from a backup has none of his weigh-ins or photos.
- **B. In the phone's encrypted backup,** with the rest of his database file, as the journal is.
- **C. Only in the manual export** that Q8 already gives, and not in the phone's backup.

## Answer

> In the phone encrypted backup

The maintainer, in conversation on 2026-12-07: choice B.

## Consequences

- His weigh-ins, and his progress photos if the Profile contract keeps them on the phone, may be copied by the phone's own backup with the rest of his database file, as the journal is. The app does not leave them out of it.
- The answer names an encrypted backup. The design keeps body data out of any backup the phone does not encrypt, and says how on each platform.
- Nothing goes to the project's servers: Q8 still keeps journal and body data on the phone for the pilot, with a manual export.
- It answers nothing about screening answers, check-ins or steps. Their own records ask about backups.
- Whether progress photos and weigh-ins are in the pilot at all is still asked in the Profile contract's open record, `2026-12-05-profile-progress-photos`.

## Source

The maintainer's answer in conversation on 2026-12-07, to the question raised by the review of #153 on `docs/features/today-devotional/feature.md`. Recorded by the pull request that adds this file; his merge of it is the approval.
