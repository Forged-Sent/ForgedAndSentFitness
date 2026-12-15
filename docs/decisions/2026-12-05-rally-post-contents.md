---
kind: decision
decision_id: 2026-12-05-rally-post-contents
title: What may a Rally post contain in the first release?
status: open
decided_on:
decided_by: maintainer
recorded_from: the overnight run of 2026-12-05, drafting the proposed contract FNS-012 (Rally)
affects: FNS-012
supersedes: none
atlas_item: c-rally-contents
code: Rally-Q6
---

## Question

In the prototype a post is up to 1,000 characters with up to four photos or videos: photos made smaller on the phone (2,048 px, 2 MB), videos up to 20 MB and three minutes. The review found that a 30-day deletion of media is promised in the prototype's Terms and that no code does it (finding I4). What may a post contain in the first release?

- **A.** Text only. Claude's pick.
- **B.** Text and up to four photos, made smaller on the phone.
- **C.** Text, photos and videos, as the prototype does.

**Why A:** it opens the room without storing anyone's pictures, and photos can be added once their rules are in place.

**A in full.** He writes words; there is no attach button. What a shared workout card shows is the workout page's contract. It costs nothing for media: no storage rules, no limits, no lifecycle. Later, photos are added as their own step. No privacy, safety, scoring or licence consequence from media.

**Pros of A:** Opens the room without storing pictures · No media cost.

**Cons of A:** No photos at first.

**B in full.** He can attach up to four photos (the prototype's limit, proposed; answering B approves four photos at 2,048 px and 2 MB each unless the answer says otherwise). It costs storage rules under the group path, size and type checks, the keeping record's lifecycle, removal with his account, and moderation of images. Later, video is a further step. Privacy: photos show faces, homes and bodies, and his group sees them. Safety: an image can break the group's standards, so the moderation record matters more. Licence: he may only post what he may share. Scoring: none.

**Pros of B:** Photos in posts.

**Cons of B:** Storage, limits and image moderation · Photos show faces, homes and bodies.

**C in full.** He can attach photos and videos as the prototype allows. It costs B and more: video size and length limits, storage cost, and moderation of video. Later, more storage and more to review than photos, since a video holds more than a picture. Privacy and licence as B, with more in a video than a photo. Safety: more to moderate, and harder to review quickly. Scoring: none.

**Pros of C:** Everything the prototype allows.

**Cons of C:** Costs B and more · Video is harder to moderate quickly.

## Answer

Not answered yet.

## Consequences

What waits on it: "Pictures or videos in a post" on the Rally screen in the Atlas, the storage rules for Rally, and the contents part of the proposed contract FNS-012 (`docs/features/rally/requirements.md`), which marks this BLOCKED. Whether challenge proof shares Rally's storage is for the challenges contract.

It does not approve FNS-012.

## Source

The prototype v254 (`submitPost`, `compressImage`, the video limits, Terms item 9 in `versions/app-v254.html` on branch `app/v241-bold`), described here and not decided; review finding I4. Written as an open record by the overnight run of 2026-12-05 (decisions D1 and D4 of that day), branch `claude/contract-rally`.
