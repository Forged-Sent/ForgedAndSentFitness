# Names whose weight setting is doubtful

Whether a set needs a weight is a field in `seed/movements.json`, `weightByEquipment`, since the change described in the [workout contract](feature.md) under "Proposed addition, written after the approval: whether a set needs a weight comes from `seed/`". Every value in it is the answer the old name rule gave (the prototype's `needsWeight` and `canAddWeight`): nothing on screen changed. This page lists the names for which that answer is doubtful. **None of them is changed.** Which change is an open question: [Which doubtful names change their weight setting?](../../decisions/2026-12-05-which-doubtful-names-change-their-weight-setting.md)

**How the list was made.** On 2026-12-05, from `main` at `4f26f6e`, by a read-only script that applied the rule to every movement and equipment setup in `seed/movements.json` (218 movements, 872 movement-and-setup pairs, 438 different names; each name gets the same answer wherever it appears), and then by reading every name with the rule's reason beside it. A name is listed where the rule asks for a weight that nothing in the name can have, where the answer stops a man logging a set he did, or where the movement's own instructions say the opposite of the answer. A list of doubtful names was written up for the maintainer on 2026-11-22 against an earlier branch; that write-up was not on the machine that made this page, so this list was built again from `main`. It agrees with what was known of it: Band Pull-Apart is the one name a man in the pilot meets.

**What the three values do on the workout page.** `required`: a weight box, and a set with reps and no weight holds Finish up ("add the weight") until he types a number, 0 included. A timed set is never held up for its weight. `optional`: a weight box for added weight that may stay empty. `none`: no weight box.

**Who is in the pilot.** Every member gets the Forged program and a full gym (the S3 row on the [work board](../../knowledge/WORK.md)). So a name a pilot man can reach is a Full Gym name of a movement that the Forged program lists among a day's exercises with a prescription of sets. The app shows no warm-ups yet, and an exercise whose prescription describes no sets ("4 rounds: 30 sec hard / 60 sec easy") gets one "Done?" tick and no weight box, whatever the value.

| Name | Setups that show it | Today's value | Why it is doubtful | Value expected | Can a pilot man (Forged, Full Gym) reach it? |
|---|---|---|---|---|---|
| **Band Pull-Apart** | Full Gym, Home Gym, Dumbbells Only | `required` | "band" counts as a loaded implement. A band has no weight in pounds, yet a set with reps and no weight holds Finish up until he types a number | `none` | **Yes.** Forged lists it on 32 plan days, the first on plan day 57, as "3 x 8-10 (RIR 2, rest 60 sec)", as the app shows it from `seed/workouts.json` (the copy inside `index.html` leaves out RIR) |
| Banded Lateral Walk | Home Gym, Dumbbells Only | `required` | A band, as above | `none` | No: not a Full Gym name, and no program lists the movement |
| Band Terminal Knee Extension | Home Gym, Dumbbells Only | `required` | A band, as above | `none` | No: not a Full Gym name, and no program lists the movement |
| Banded Clamshell | Full Gym, Home Gym, Dumbbells Only | `required` | A band, as above | `none` | No: the programs list Clamshell only as a warm-up, which the app does not show |
| Band Shoulder Pass-Through | Full Gym | `required` | A band, as above | `none` | No: a warm-up only |
| Dowel or Band Shoulder Pass-Through | Home Gym | `required` | A band or a dowel, as above | `none` | No: not a Full Gym name; a warm-up only |
| Band or Towel Shoulder Pass-Through | Dumbbells Only | `required` | A band or a towel, as above | `none` | No: not a Full Gym name; a warm-up only |
| Banded Lat Stretch | Full Gym | `required` | A band in a stretch | `none` | No: a warm-up only |
| Stationary Bike | Full Gym | `required` | "bike" counts as a loaded implement. A ride has no weight | `none` | No: a warm-up only |
| Stationary Bike or Road Ride | Home Gym | `required` | As above | `none` | No: not a Full Gym name; a warm-up only |
| Incline Treadmill Walk (10 to 12 percent) | Full Gym | `required` | "treadmill" counts as a loaded implement. A walk has no weight | `none` | No: a warm-up only |
| Air Bike | Full Gym | `required` | A cardio machine, as above. "Elliptical Trainer" is `none`, so machines disagree | `none` | No: only the Engine program lists it, which the app does not bundle, and there with rounds, not sets |
| Rowing Machine | Full Gym | `required` | As above | `none` | No: Engine only, with rounds |
| SkiErg | Full Gym | `required` | As above ("ski") | `none` | No: Engine only, with rounds |
| Treadmill Run | Full Gym | `required` | As above | `none` | No: Engine only, with rounds |
| Hill Sprint (or treadmill at 8 percent incline) | Full Gym | `required` | "treadmill" in the words of an alternative. A sprint has no weight | `none` | No: Engine only, with rounds |
| Backpack Row (staggered stance) | Bodyweight Only | `required` | A backpack is a load, but a man with no equipment may not know what it weighs, and a set with reps and no weight holds Finish up | `optional` | No: Bodyweight Only is not the pilot's setup |
| Backpack Front Raise | Bodyweight Only | `required` | As above | `optional` | No: Bodyweight Only |
| Backpack Lateral Raise | Bodyweight Only | `required` | As above | `optional` | No: Bodyweight Only |
| Backpack Pullover (lying) | Bodyweight Only | `required` | As above | `optional` | No: Bodyweight Only, and only the Built program lists it |
| Backpack Concentration Curl | Bodyweight Only | `required` | As above | `optional` | No: Bodyweight Only |
| Backpack Shrug | Bodyweight Only | `required` | As above | `optional` | No: Bodyweight Only, and no program lists the movement |
| Backpack Zottman Curl | Bodyweight Only | `required` | As above | `optional` | No: Bodyweight Only, and no program lists the movement |
| Backpack Reverse Curl | Bodyweight Only | `required` | As above | `optional` | No: Bodyweight Only, and no program lists the movement |
| Jefferson Curl (light barbell) | Full Gym, Home Gym | `required` | "barbell" counts as a loaded implement, but the movement's own instructions say "Stand on a low box or floor with no weight" and "go bodyweight only", while its cue says "Light load" | `optional` | No: no program lists the movement |
| Jefferson Curl (light dumbbell) | Dumbbells Only | `required` | As above, with "dumbbell" | `optional` | No: not a Full Gym name, and no program lists the movement |
| Loaded Backpack Carry | Bodyweight Only | `required` | As above. The program gives it timed sets, which a missing weight never holds up, so only the box's wording differs | `optional` | No: Bodyweight Only |
| Single-Arm Loaded Backpack Carry | Bodyweight Only | `required` | As above | `optional` | No: Bodyweight Only |

**Names read and not listed.** A name decided by the last step of the rule (it names no implement and no known bodyweight move, so it needs a weight if it differs from the Bodyweight Only name) gives a sound answer in every case found: Reverse Pec Deck and T-Bar Row need one, and the 37 names that are their movement's own Bodyweight Only name (Cossack Squat, Jump Rope, Flutter Kick, Cat-Cow and the like) need none. Pull-ups, chin-ups, dips and the 45 degree back extension may take added weight, as the rule says, and the scapular pull-up takes none. Turkish Get-Up needs a weight; its instructions suggest practising with none, which is a way to learn it, not the lift.

**What a change would touch.** Each value is one line in `seed/movements.json`; the app's copy follows by a byte copy, and the copy inside `index.html` by `python3 tooling/prototype/embed_seed.py --write`. The test that holds every value to the old rule (`mobile/test/features/workout/weight_by_equipment_test.dart`) lists each changed movement and setup in `_changedOnPurpose`, in the same pull request, with its new value, and updates its counts. A workout already started keeps the setting it was started with. The prototype still decides from the name, so a changed value would differ there until it reads the field: that is a second open question, [Should the prototype read the weight field too?](../../decisions/2026-12-05-prototype-reads-the-weight-field.md)
