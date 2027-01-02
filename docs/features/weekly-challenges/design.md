# Weekly challenges design (proposed)

Design page for [FNS-013](requirements.md). **Group participation is proposed.** The offline guide is independent of that proposal. The open questions and their records are on the requirements page.

## Shape

- Train → Weekly challenges opens a reference guide with a week picker. Week 1 is the first page of the guide. No device date selects a group week or opens submissions.
- L11 and Challenges-Q3 A provide 52 weeks of Family, Iron and Endure. The bundled `challenge_guide.json` contains only display fields from `seed/weekly-challenges.json`. The loader checks week numbers and slot order. A failed read can be retried. The guide does not request permission, save a selection, record a result or read a member's profile.

- `domain/challenge_index.dart` matches only the bundled guide. `presentation/challenge_finder.dart` returns a position to `presentation/challenge_guide_sheet.dart`. No user data enters the index. A leading Back button cancels, and Clear stays in the field.
- `presentation/challenge_filters.dart` shows the three types and the distinct equipment labels from the guide. The text query and filters work together. Closing a picker leaves both unchanged. Reopening a picker brings the selected row into view for keyboard input.
- The Android API 36 emulator check also reached Endure in week 3 by picking Endure and Backpack. That combination matches ten challenges. Tests cover every type and label combination, no results, resetting filters, reuse after dismissal and a keyboard on a small display.
- Verified all 156 titles, week and slot ambiguity, numbers within a title, equipment, keyboard navigation, return after a delayed plan read and large text. The Android emulator check in the combined preview opened Endure in week 52 from week 2 and returned to Train. No group data or real member was used.

### Proposed group feature
- The phone sends an attempt, with an id made on the phone, to a server function; it cannot write an accepted attempt itself, and the rules deny it. The function checks his membership and the deadline against the server's clock, and only then writes the accepted attempt under the group's path (ADR-0006). A refused attempt leaves nothing the group can read and nothing to score. Another function works out standings into the ledger (ADR-0007). The phone never computes a score. Tests: a rules test that a direct write of an accepted attempt is refused for every client; a late attempt sent through the function with a new id creates no accepted attempt and no score; an id accepted before the cutoff, replayed after it, returns the original result.
- Proof, if the proof record keeps it, goes to Storage under the group's path with size and type rules, read rules as the viewer record decides, and removal with his account.
- The page lives under `mobile/lib/src/features/challenges/` with a view, a view model and a repository (ADR-0005); Firebase types stay in a data adapter.

## What the prototype does

Observations of v254, not decided behavior. Some are offered as choices in the open records (optional proof, proof any member can watch); the others the proposal does not take up:

- **The deadline is checked against the phone's clock** (`chalIsOpen` with the device date): a man can change his phone's date.
- **Scores are worked out in every browser from everyone's results** (`chalStandings`), including an age bracket from a birthday each man types in, which every member's phone can read.
- **Every member can read every attempt and watch every proof video** (`openChalProof`).
- **Proof is "optional, on your honor"**, while the review calls video proof the direction.
- **Protector and Bold Step are challenge slots added in code** and not in `seed/`, carrying points with no decision.
- **Account deletion does not remove challenge results or proof media.**
- **The "Under 30" bracket starts at 0**, with nothing that keeps the app to adults.

## Options

The choices for each open question, with their costs, are in the records listed on the requirements page. Claude's picks there are recommendations only.
