---
kind: decision
decision_id: 2026-12-05-rally-keeping
title: How long are Rally posts and their pictures kept?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-012 (Rally)
affects: FNS-012, FNS-005
supersedes: none
atlas_item: c-rally-keeping
code: Rally-Q4
---

## Question

The prototype's Terms say "Rally and challenge-proof photos and videos are deleted after 30 days", and nothing in it does so (finding I4). Posts are kept until deleted. Deleting his account removes his posts (S4a, proposed). How long are posts and their pictures kept?

- **A.** Posts until he deletes them; pictures and videos, if posts may hold them, for 30 days. Claude's pick.
- **B.** Posts and their pictures both for 30 days: the room keeps only the last month.
- **C.** Everything until he or the group owner deletes it.

**Why A:** it keeps the words of encouragement, keeps the promise the prototype made about media, and holds the least of what is heaviest and most personal.

**A in full.** He can scroll back through the group's words; a picture is gone after 30 days and its post says so. It costs a storage lifecycle rule, a placeholder for an expired picture, and the removal of a post's pictures when the post is deleted; if posts are text only, nothing beyond deletion. Replies stay with their post. Later, the Terms say the same. Privacy: pictures of faces and homes do not stay. No safety, scoring or licence consequence.

**Pros of A:** Keeps the words of encouragement · Pictures of faces and homes do not stay.

**Cons of A:** Needs a storage lifecycle rule.

**B in full.** He sees the last month only. It costs a scheduled server job that removes old posts with their replies and pictures, and tests. Later, the group loses its history. Privacy: the least kept. No safety, scoring or licence consequence.

**Pros of B:** Keeps the least.

**Cons of B:** The group loses its history.

**C in full.** He sees everything since the group began. It costs the least scheduled work: deletion by him, by the owner if the moderation record allows it, and with his account, each removing replies and pictures with the post, with rules and tests for each. It stores the most. Later, removing it all is only through deletion, so account deletion must reach every post, reply and picture. Privacy: the most kept, the longest. No safety, scoring or licence consequence.

**Pros of C:** Least scheduled work; the full history.

**Cons of C:** Stores the most, the longest · Account deletion must reach every post.

## Answer

Not answered yet.

## Consequences

What waits on it: the storage lifecycle and the keeping part of the proposed contract FNS-012 (`docs/features/rally/requirements.md`), which marks this BLOCKED, and the Terms text where it speaks of Rally. It does not decide challenge proof (its own contract) and does not approve FNS-012.

## Source

The prototype v254 (Terms item 9 and the About text in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; review finding I4; the S4a contract (FNS-005, proposed) for account deletion. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-rally`.
