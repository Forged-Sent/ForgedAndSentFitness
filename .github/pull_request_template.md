## Summary
What changed, why, and which issue or decision it addresses:

## Scope
- [ ] HTML prototype or content
- [ ] Flutter app or cross-platform architecture
- [ ] Firebase/Auth/Firestore/Storage/scoring/private data
- [ ] Tooling, CI, agent instructions or security settings

## Docs are part of done
Each page is written as it will be true once this merges. Tick or mark n/a.
- [ ] My row in `docs/knowledge/WORK.md`, then `python3 tooling/knowledge/work_board.py --check` (the board view and "Do this next" are made where they are read, never committed)
- [ ] Screen status in `docs/knowledge/PROTOTYPE-PARITY.md`
- [ ] Feature contract status and test paths under `docs/features/`
- [ ] `docs/design/DESIGN-SYSTEM.md` for colors, type, spacing or shared widgets
- [ ] `docs/architecture/SYSTEM.md` or an ADR for a changed boundary or lasting decision
- [ ] Ran `python3 tooling/knowledge/live_status.py --pull` so the dashboard is current

## Verification (required)
Commands/tests actually run, plus NOT VERIFIED checks:

## UI / device evidence (if applicable)
Screenshots, emulator logs, browser test notes or known gaps:

## Security and review
- [ ] No credentials or real member, health or prayer records added
- [ ] Any auth/data access/scoring changes have negative/positive tests
- [ ] Maintainer considered the implications of any changed product decisions
- [ ] Optional non-author AI security review was run (attach evidence), OR clearly marked NOT VERIFIED

**Solo-maintainer policy:** `ci-gate` is required; another human or AI approval is not required. AI agents must not self-merge. The final merge decision stays with the maintainer.
