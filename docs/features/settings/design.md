# Settings design (proposed)

Design page for [FNS-015](requirements.md). **Proposed, not approved. Only the reminder is built.** Everything here is a proposal for the implementing pull requests to confirm or change in review.

## Shape

- Settings stays one page, reached from the profile button in Today's header (FNS-002). Each section is a small widget that the feature it serves registers when it is built, so a section that is not built is simply not there.
- Each section reads and writes through its own feature's repository (ADR-0005); Settings itself holds only appearance and reminders, if their records keep them, in the phone's own store.
- The export follows its record. Choice A: Settings asks each built feature for its part through one interface, writes one file on the phone, and hands it to the phone's save or share sheet. Choice B: Settings has no export; each area's export lives where its own contract puts it. Choice C: Settings writes one file of the journal and the body data only, the same way as A.
- The reminder is a notification the phone schedules itself, behind a capability of its own, `DevotionalReminders`, as ADR-0011 (proposed) asks of a second feature, so the UI never imports the plugin. `DevotionalReminderKeeper` brings the phone in line with the stored setting at each start and return to the app. It gives the phone moments in UTC worked out by Dart from his calendar. A repeating notification would need the phone's time zone by name, and so a new package.

## Trust boundaries

Everything in this contract is on the phone. Nothing is sent to a server except what FNS-005 lists for his account. The export file is the one thing that leaves the app's own storage, and only where he puts it.

## What the prototype does

Observations of v254, not decided behavior:

- Sixteen sections on one page, among them a reminders section that schedules nothing ("Notifications turn on when the mobile app launches"), and a health section that connects nothing.
- "Delete my data" removes check-ins, food, water, workouts, targets, profile, posts, likes and photos from the prototype's storage, and leaves other things (finding U8).
- Appearance "saved to your account"; birthday, weight and height in a "Service record" used for calorie plans and challenge age brackets; a "Privacy and safety" text that says the group sees "checked boxes, points, PRs, mission and posts".
- A test date and owner tools, shown by a flag on the phone.

## Options

The choices for each open question, with their costs, are in the records listed on the requirements page. Claude's picks there are recommendations only.
