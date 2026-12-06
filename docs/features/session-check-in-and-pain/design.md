# Pre-session check-in and pain flow: design (proposed)

Canonical metadata: [requirements](requirements.md) (FNS-008). Not approved; nothing is built.

## Data

| Record | Holds | Sensitivity |
|---|---|---|
| Check-in | session, sleep, soreness, pain answer, drive, whether skipped, which session he chose (as written, lighter, rest) | Health-related; device only |
| Stop event | session, lift, time, his choice (skip or end) | Health-related; device only |

No free text, no body area, no severity, nothing about the emergency line. The lighter session is derived from the prescription when it is shown; the written prescription is never changed. In the Flutter app both records are tables of their own in his database file, apart from the workout tables, so that the workout sync proposed in S4a (FNS-005) can never carry them. This layout and field list are the draft's: which fields are kept follows record `2026-11-24-fns-008-item-10-fns-004-and-body-data`, and whether they sit in his database file or in a file of their own follows record `2026-12-06-fns-008-phone-backups`; the migration and its tests follow both.

## Rules

Pure functions, tested without a screen:

- **Pain yes, or a little pain,** gives the rest screen. Nothing else is evaluated (decided 2026-11-28).
- **Two of the three poor signals** (rough sleep, more soreness than usual, low drive), **or a drop in reps across two sessions,** gives the lighter suggestion (decided 2026-11-28). What makes two sessions comparable is BLOCKED (item 5, record `2026-11-24-fns-008-item-5-comparable-sessions`).
- **Otherwise** the session is as written.
- **Lighter session,** for three sessions (decided 2026-11-28): sets cut 3 to 2, 4 to 3, 5 to 3, 6 to 4, and three or more reps left in each set. Never raised; never below one set. A prescription with a set count outside that table, or with none, is not settled by the decision: record `2026-12-06-fns-008-lighter-outside-table`. Nor is which two sets of a three-set ramp ("1 x 5, 1 x 3, 1 x 1") a lighter session keeps: record `2026-12-06-fns-008-lighter-ramps`.
- **Stop · Pain:** the only outcomes are skip this lift or end the workout. The alternates list is not opened from this screen. The screen shows the one fixed emergency line, whose words are BLOCKED on the maintainer's approval (record `2026-12-05-emergency-line-words`).

Every threshold is a named pilot default in one place, so the pilot can change it without touching the rules.

## Trust boundaries

Everything is on the device. A leader or brother sees only what he would see for any skipped lift or rest day. A later sync must leave both records out unless the maintainer decides otherwise. The maintainer learns of pain reports by asking the men; nothing is built for it (decided 2026-11-28).

## Why this shape

The maintainer's decision of 2026-11-24: the app tells him to stop and points him to his doctor, and does not sort symptoms. So the pain screens carry no lists and collect nothing beyond the fact of the tap. His decision of 2026-11-28 adds one fixed emergency line to the Stop screen, and keeps the lists and the question about where it hurts out.

## Targets

**One build, in the Flutter app**, which is the pilot app (decided 2026-11-28: "Item 9: Flutter."), after FNS-007. The prototype's v256 build is a reference, not a source of rules. Where the prototype keeps these answers no longer blocks anything.
