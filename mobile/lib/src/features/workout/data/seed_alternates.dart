// A copy of part of `seed/alternates.json`, in Dart, so no file is added to
// the app's bundle: its disclaimer, the reasons of the types "Equipment" and
// "Impact", and for each movement the alternates it lists under them. Edit
// the seed file, never this one; `workout_alternates_test.dart` fails when
// the two differ. The seed's other reasons (the five body areas and "Any
// Discomfort") are left out on purpose: the workout page never asks where it
// hurts.

/// The seed's own line about every swap.
const String swapDisclaimer =
    'Swap suggestions are general guidance based on common physical therapy principles, not medical advice. Stop if pain increases and see a clinician.';

/// The reasons he may pick a swap for, in the seed's order: its id and what
/// it says.
const List<(String id, String note)> swapReasons = <(String, String)>[
  ('No Barbell', 'Swap when no barbell or rack is available.'),
  ('No Bench', 'Swap when no bench or box is available.'),
  ('No Pull-Up Bar', 'Swap when no pull-up, dip or hanging bar is available.'),
  (
    'No Cable or Machine',
    'Swap when no cable stack, machine, sled or cardio machine is available.',
  ),
  (
    'Low Impact',
    'Replaces jumping, running and landing with lower-impact options.',
  ),
];

/// For each movement, by reason, the ids of the movements that can stand in
/// for it.
const Map<String, Map<String, List<String>>> swapAlternates =
    <String, Map<String, List<String>>>{
      'Back Squat': <String, List<String>>{
        'No Barbell': <String>[
          'Goblet Squat',
          'Sumo Squat',
          'Hack Squat',
          'Leg Press',
        ],
      },
      'Front Squat': <String, List<String>>{
        'No Barbell': <String>[
          'Goblet Squat',
          'Sumo Squat',
          'Hack Squat',
          'Leg Press',
        ],
      },
      'Pause Squat': <String, List<String>>{
        'No Barbell': <String>[
          'Goblet Squat',
          'Sumo Squat',
          'Hack Squat',
          'Leg Press',
        ],
      },
      'Box Squat': <String, List<String>>{
        'No Barbell': <String>[
          'Goblet Squat',
          'Sumo Squat',
          'Hack Squat',
          'Leg Press',
        ],
        'No Bench': <String>[
          'Goblet Squat',
          'Pause Squat',
          'Tempo Squat',
          'Back Squat',
        ],
      },
      'Tempo Squat': <String, List<String>>{
        'No Barbell': <String>[
          'Goblet Squat',
          'Sumo Squat',
          'Hack Squat',
          'Leg Press',
        ],
      },
      'Leg Press': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Goblet Squat',
          'Split Squat',
          'Wall Sit',
          'Sumo Squat',
        ],
      },
      'Hack Squat': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Goblet Squat',
          'Heel-Elevated Squat',
          'Split Squat',
          'Wall Sit',
        ],
      },
      'Bulgarian Split Squat': <String, List<String>>{
        'No Bench': <String>[
          'Split Squat',
          'Reverse Lunge',
          'Forward Lunge',
          'Curtsy Lunge',
        ],
      },
      'Walking Lunge': <String, List<String>>{
        'No Barbell': <String>[
          'Step-Up',
          'Lateral Step-Up',
          'Bulgarian Split Squat',
          'Split Squat',
        ],
      },
      'Reverse Lunge': <String, List<String>>{
        'No Barbell': <String>[
          'Bulgarian Split Squat',
          'Split Squat',
          'Step-Up',
          'Lateral Step-Up',
        ],
      },
      'Step-Up': <String, List<String>>{
        'No Bench': <String>[
          'Split Squat',
          'Reverse Lunge',
          'Forward Lunge',
          'Curtsy Lunge',
        ],
      },
      'Deadlift': <String, List<String>>{
        'No Barbell': <String>[
          'Single-Leg Romanian Deadlift',
          'Kettlebell Swing',
          'Cable Pull-Through',
          'Glute Bridge',
        ],
      },
      'Trap Bar Deadlift': <String, List<String>>{
        'No Barbell': <String>[
          'Single-Leg Romanian Deadlift',
          'Kettlebell Swing',
          'Cable Pull-Through',
          'Glute Bridge',
        ],
      },
      'Deficit Deadlift': <String, List<String>>{
        'No Barbell': <String>[
          'Single-Leg Romanian Deadlift',
          'Kettlebell Swing',
          'Cable Pull-Through',
          'Glute Bridge',
        ],
      },
      'Pause Deadlift': <String, List<String>>{
        'No Barbell': <String>[
          'Single-Leg Romanian Deadlift',
          'Kettlebell Swing',
          'Cable Pull-Through',
          'Glute Bridge',
        ],
      },
      'Sumo Deadlift': <String, List<String>>{
        'No Barbell': <String>[
          'Single-Leg Romanian Deadlift',
          'Kettlebell Swing',
          'Cable Pull-Through',
          'Glute Bridge',
        ],
      },
      'Romanian Deadlift': <String, List<String>>{
        'No Barbell': <String>[
          'Single-Leg Romanian Deadlift',
          'Kettlebell Swing',
          'Cable Pull-Through',
          'Glute Bridge',
        ],
      },
      'Good Morning': <String, List<String>>{
        'No Barbell': <String>[
          'Single-Leg Romanian Deadlift',
          'Kettlebell Swing',
          'Cable Pull-Through',
          'Glute Bridge',
        ],
      },
      'Hip Thrust': <String, List<String>>{
        'No Barbell': <String>[
          'Glute Bridge',
          'Cable Pull-Through',
          'Kettlebell Swing',
          'Slider Hamstring Curl',
        ],
        'No Bench': <String>[
          'Glute Bridge',
          'Cable Pull-Through',
          'Romanian Deadlift',
          'Slider Hamstring Curl',
        ],
      },
      'Back Extension': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Glute Bridge',
          'Single-Leg Hip Thrust',
          'Hip Thrust',
          'Slider Hamstring Curl',
        ],
      },
      'Leg Curl': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Slider Hamstring Curl',
          'Nordic Hamstring Curl',
          'Single-Leg Romanian Deadlift',
          'Glute Bridge',
        ],
      },
      'Bench Press': <String, List<String>>{
        'No Barbell': <String>[
          'Dumbbell Bench Press',
          'Incline Dumbbell Press',
          'Machine Chest Press',
          'Push-Up',
        ],
        'No Bench': <String>[
          'Floor Press',
          'Push-Up',
          'Fist Push-Up',
          'Machine Chest Press',
        ],
      },
      'Pause Bench Press': <String, List<String>>{
        'No Barbell': <String>[
          'Dumbbell Bench Press',
          'Incline Dumbbell Press',
          'Machine Chest Press',
          'Push-Up',
        ],
        'No Bench': <String>[
          'Floor Press',
          'Push-Up',
          'Fist Push-Up',
          'Machine Chest Press',
        ],
      },
      'Incline Bench Press': <String, List<String>>{
        'No Barbell': <String>[
          'Dumbbell Bench Press',
          'Incline Dumbbell Press',
          'Machine Chest Press',
          'Push-Up',
        ],
        'No Bench': <String>[
          'Landmine Press',
          'Pike Push-Up',
          'Floor Press',
          'Push-Up',
        ],
      },
      'Close-Grip Bench Press': <String, List<String>>{
        'No Barbell': <String>[
          'Diamond Push-Up',
          'Dumbbell Bench Press',
          'Triceps Pushdown',
          'Floor Press',
        ],
        'No Bench': <String>[
          'Floor Press',
          'Push-Up',
          'Fist Push-Up',
          'Machine Chest Press',
        ],
      },
      'Floor Press': <String, List<String>>{
        'No Barbell': <String>[
          'Dumbbell Bench Press',
          'Incline Dumbbell Press',
          'Machine Chest Press',
          'Push-Up',
        ],
      },
      'Dumbbell Bench Press': <String, List<String>>{
        'No Bench': <String>[
          'Floor Press',
          'Push-Up',
          'Fist Push-Up',
          'Machine Chest Press',
        ],
      },
      'Incline Dumbbell Press': <String, List<String>>{
        'No Bench': <String>[
          'Landmine Press',
          'Pike Push-Up',
          'Floor Press',
          'Push-Up',
        ],
      },
      'Dips': <String, List<String>>{
        'No Bench': <String>[
          'Push-Up',
          'Diamond Push-Up',
          'Triceps Pushdown',
          'Floor Press',
        ],
        'No Pull-Up Bar': <String>[
          'Push-Up',
          'Diamond Push-Up',
          'Triceps Pushdown',
          'Floor Press',
        ],
      },
      'Chest Fly': <String, List<String>>{
        'No Bench': <String>[
          'Cable Crossover',
          'Pec Deck Fly',
          'Push-Up',
          'Floor Press',
        ],
      },
      'Overhead Press': <String, List<String>>{
        'No Barbell': <String>[
          'Seated Dumbbell Press',
          'Standing Dumbbell Press',
          'Arnold Press',
          'Pike Push-Up',
        ],
      },
      'Push Press': <String, List<String>>{
        'No Barbell': <String>[
          'Seated Dumbbell Press',
          'Standing Dumbbell Press',
          'Arnold Press',
          'Pike Push-Up',
        ],
      },
      'Seated Dumbbell Press': <String, List<String>>{
        'No Bench': <String>[
          'Standing Dumbbell Press',
          'Arnold Press',
          'Pike Push-Up',
          'Landmine Press',
        ],
      },
      'Landmine Press': <String, List<String>>{
        'No Barbell': <String>[
          'Arnold Press',
          'Pike Push-Up',
          'Standing Dumbbell Press',
          'Lateral Raise',
        ],
      },
      'Barbell Row': <String, List<String>>{
        'No Barbell': <String>[
          'Dumbbell Row',
          'Chest-Supported Row',
          'Seated Cable Row',
          'Single-Arm Cable Row',
        ],
      },
      'Pendlay Row': <String, List<String>>{
        'No Barbell': <String>[
          'Dumbbell Row',
          'Chest-Supported Row',
          'Seated Cable Row',
          'Single-Arm Cable Row',
        ],
      },
      'Chest-Supported Row': <String, List<String>>{
        'No Bench': <String>[
          'Dumbbell Row',
          'Inverted Row',
          'Seated Cable Row',
          'Barbell Row',
        ],
      },
      'Seated Cable Row': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Dumbbell Row',
          'Inverted Row',
          'Barbell Row',
          'Chest-Supported Row',
        ],
      },
      'Face Pull': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Band Pull-Apart',
          'Dumbbell Row',
          'Inverted Row',
          'Shrug',
        ],
      },
      'Rear Delt Fly': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Band Pull-Apart',
          'Dumbbell Row',
          'Inverted Row',
        ],
      },
      'Pull-Up': <String, List<String>>{
        'No Pull-Up Bar': <String>[
          'Inverted Row',
          'Lat Pulldown',
          'Dumbbell Pullover',
          'Dumbbell Row',
        ],
      },
      'Chin-Up': <String, List<String>>{
        'No Pull-Up Bar': <String>[
          'Inverted Row',
          'Lat Pulldown',
          'Dumbbell Pullover',
          'Dumbbell Row',
        ],
      },
      'Lat Pulldown': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Inverted Row',
          'Dumbbell Pullover',
          'Pull-Up',
          'Chin-Up',
        ],
      },
      'Straight-Arm Pulldown': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Dumbbell Pullover',
          'Inverted Row',
          'Pull-Up',
        ],
      },
      'Barbell Curl': <String, List<String>>{
        'No Barbell': <String>[
          'Hammer Curl',
          'Incline Curl',
          'Cable Curl',
          'Preacher Curl',
        ],
      },
      'Incline Curl': <String, List<String>>{
        'No Bench': <String>[
          'Hammer Curl',
          'Barbell Curl',
          'Cable Curl',
          'Zottman Curl',
        ],
      },
      'Cable Curl': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Barbell Curl',
          'Hammer Curl',
          'Incline Curl',
          'Concentration Curl',
        ],
      },
      'Triceps Pushdown': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Skull Crusher',
          'Diamond Push-Up',
          'Close-Grip Bench Press',
          'Dips',
        ],
      },
      'Skull Crusher': <String, List<String>>{
        'No Barbell': <String>[
          'Triceps Pushdown',
          'Overhead Triceps Extension',
          'Triceps Kickback',
        ],
        'No Bench': <String>[
          'Triceps Pushdown',
          'Overhead Triceps Extension',
          'Triceps Kickback',
          'Diamond Push-Up',
        ],
      },
      'Overhead Triceps Extension': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Skull Crusher',
          'Diamond Push-Up',
          'Close-Grip Bench Press',
          'Dips',
        ],
      },
      'Pallof Press': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Side Plank',
          'Dead Bug',
          'Plank',
          'Russian Twist',
        ],
      },
      'Hanging Knee Raise': <String, List<String>>{
        'No Pull-Up Bar': <String>[
          'Lying Leg Raise',
          'Reverse Crunch',
          'V-Up',
          'Bicycle Crunch',
        ],
      },
      'Cable Crunch': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Reverse Crunch',
          'V-Up',
          'Bicycle Crunch',
          'Sit-Up',
        ],
      },
      'Sled Push': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Weighted Ruck March',
          'Farmer Carry',
          'Bear Crawl',
          'Suitcase Carry',
        ],
      },
      'Air Bike Sprint': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Hill Sprint',
          'Burpee',
          'Shuttle Run',
          'Jump Rope',
        ],
      },
      'Rowing Machine': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Jump Rope',
          'Burpee',
          'Shuttle Run',
          'Mountain Climber',
        ],
      },
      'SkiErg': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Jump Rope',
          'Burpee',
          'Shuttle Run',
          'Mountain Climber',
        ],
      },
      'Treadmill Run': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Hill Sprint',
          'Flat Sprint',
          'Shuttle Run',
          'Jump Rope',
        ],
        'Low Impact': <String>[
          'Stationary Bike Ride',
          'Rowing Machine',
          'Elliptical Trainer',
          'Incline Treadmill Walk',
        ],
      },
      'Jump Rope': <String, List<String>>{
        'Low Impact': <String>[
          'Stationary Bike Ride',
          'Rowing Machine',
          'Elliptical Trainer',
          'Incline Treadmill Walk',
        ],
      },
      'Burpee': <String, List<String>>{
        'Low Impact': <String>[
          'Stationary Bike Ride',
          'Rowing Machine',
          'Elliptical Trainer',
          'Incline Treadmill Walk',
        ],
      },
      'Mountain Climber': <String, List<String>>{
        'Low Impact': <String>[
          'Stationary Bike Ride',
          'Rowing Machine',
          'Elliptical Trainer',
          'Incline Treadmill Walk',
        ],
      },
      'Shuttle Run': <String, List<String>>{
        'Low Impact': <String>[
          'Stationary Bike Ride',
          'Rowing Machine',
          'Elliptical Trainer',
          'Incline Treadmill Walk',
        ],
      },
      'Sprawl': <String, List<String>>{
        'Low Impact': <String>[
          'Stationary Bike Ride',
          'Rowing Machine',
          'Elliptical Trainer',
          'Incline Treadmill Walk',
        ],
      },
      'Power Clean': <String, List<String>>{
        'No Barbell': <String>[
          'Dumbbell Clean and Press',
          'Dumbbell Snatch',
          'Thruster',
          'Kettlebell Snatch',
        ],
      },
      'Jump Squat': <String, List<String>>{
        'Low Impact': <String>[
          'Goblet Squat',
          'Step-Up',
          'Kettlebell Swing',
          'Hip Thrust',
        ],
      },
      'Box Jump': <String, List<String>>{
        'No Bench': <String>[
          'Jump Squat',
          'Broad Jump',
          'Tuck Jump',
          'Split Jump',
        ],
        'Low Impact': <String>[
          'Step-Up',
          'Goblet Squat',
          'Kettlebell Swing',
          'Hip Thrust',
        ],
      },
      'Broad Jump': <String, List<String>>{
        'Low Impact': <String>[
          'Goblet Squat',
          'Step-Up',
          'Kettlebell Swing',
          'Hip Thrust',
        ],
      },
      'Plyometric Push-Up': <String, List<String>>{
        'Low Impact': <String>[
          'Push-Up',
          'Medicine Ball Chest Pass',
          'Floor Press',
        ],
      },
      'Lateral Bound': <String, List<String>>{
        'Low Impact': <String>[
          'Goblet Squat',
          'Step-Up',
          'Kettlebell Swing',
          'Hip Thrust',
        ],
      },
      'Skater Jump': <String, List<String>>{
        'Low Impact': <String>[
          'Goblet Squat',
          'Step-Up',
          'Kettlebell Swing',
          'Hip Thrust',
        ],
      },
      'Zercher Squat': <String, List<String>>{
        'No Barbell': <String>[
          'Goblet Squat',
          'Sumo Squat',
          'Hack Squat',
          'Leg Press',
        ],
      },
      'Leg Extension': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Sissy Squat',
          'Wall Sit',
          'Split Squat',
          'Goblet Squat',
        ],
      },
      'Curtsy Lunge': <String, List<String>>{
        'No Barbell': <String>[
          'Lateral Step-Up',
          'Lateral Lunge',
          'Step-Up',
          'Pistol Squat',
        ],
      },
      'Forward Lunge': <String, List<String>>{
        'No Barbell': <String>[
          'Bulgarian Split Squat',
          'Step-Up',
          'Split Squat',
          'Lateral Step-Up',
        ],
      },
      'Heel-Elevated Squat': <String, List<String>>{
        'No Barbell': <String>[
          'Goblet Squat',
          'Sumo Squat',
          'Hack Squat',
          'Leg Press',
        ],
      },
      'Lateral Step-Up': <String, List<String>>{
        'No Bench': <String>[
          'Split Squat',
          'Reverse Lunge',
          'Forward Lunge',
          'Curtsy Lunge',
        ],
      },
      'Stiff-Leg Deadlift': <String, List<String>>{
        'No Barbell': <String>[
          'Single-Leg Romanian Deadlift',
          'Kettlebell Swing',
          'Cable Pull-Through',
          'Glute Bridge',
        ],
      },
      'Rack Pull': <String, List<String>>{
        'No Barbell': <String>[
          'Single-Leg Romanian Deadlift',
          'Kettlebell Swing',
          'Cable Pull-Through',
          'Glute Bridge',
        ],
      },
      'Single-Leg Hip Thrust': <String, List<String>>{
        'No Barbell': <String>[
          'Glute Bridge',
          'Cable Pull-Through',
          'Kettlebell Swing',
          'Slider Hamstring Curl',
        ],
        'No Bench': <String>[
          'Glute Bridge',
          'Cable Pull-Through',
          'Romanian Deadlift',
          'Slider Hamstring Curl',
        ],
      },
      'Cable Pull-Through': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Kettlebell Swing',
          'Romanian Deadlift',
          'Single-Leg Romanian Deadlift',
          'Glute Bridge',
        ],
      },
      'Reverse Hyperextension': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Glute Bridge',
          'Slider Hamstring Curl',
          'Single-Leg Hip Thrust',
          'Nordic Hamstring Curl',
        ],
      },
      'Decline Bench Press': <String, List<String>>{
        'No Barbell': <String>[
          'Dumbbell Bench Press',
          'Incline Dumbbell Press',
          'Machine Chest Press',
          'Push-Up',
        ],
        'No Bench': <String>[
          'Floor Press',
          'Push-Up',
          'Fist Push-Up',
          'Machine Chest Press',
        ],
      },
      'Machine Chest Press': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Incline Dumbbell Press',
          'Push-Up',
          'Dumbbell Bench Press',
          'Fist Push-Up',
        ],
      },
      'Cable Crossover': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Chest Fly',
          'Push-Up',
          'Floor Press',
          'Dumbbell Bench Press',
        ],
      },
      'Pec Deck Fly': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Chest Fly',
          'Push-Up',
          'Floor Press',
          'Dumbbell Bench Press',
        ],
      },
      'Z Press': <String, List<String>>{
        'No Barbell': <String>[
          'Seated Dumbbell Press',
          'Standing Dumbbell Press',
          'Arnold Press',
          'Pike Push-Up',
        ],
      },
      'Cable Lateral Raise': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Lateral Raise',
          'Front Raise',
          'Pike Push-Up',
          'Landmine Press',
        ],
      },
      'Triceps Kickback': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Skull Crusher',
          'Diamond Push-Up',
          'Close-Grip Bench Press',
          'Dips',
        ],
      },
      'JM Press': <String, List<String>>{
        'No Barbell': <String>[
          'Triceps Pushdown',
          'Overhead Triceps Extension',
          'Triceps Kickback',
          'Diamond Push-Up',
        ],
        'No Bench': <String>[
          'Triceps Pushdown',
          'Overhead Triceps Extension',
          'Triceps Kickback',
          'Diamond Push-Up',
        ],
      },
      'Meadows Row': <String, List<String>>{
        'No Barbell': <String>[
          'Dumbbell Row',
          'Chest-Supported Row',
          'Seated Cable Row',
          'Single-Arm Cable Row',
        ],
      },
      'T-Bar Row': <String, List<String>>{
        'No Barbell': <String>[
          'Dumbbell Row',
          'Chest-Supported Row',
          'Seated Cable Row',
          'Single-Arm Cable Row',
        ],
      },
      'Single-Arm Cable Row': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Dumbbell Row',
          'Inverted Row',
          'Barbell Row',
          'Chest-Supported Row',
        ],
      },
      'Neutral-Grip Pull-Up': <String, List<String>>{
        'No Pull-Up Bar': <String>[
          'Inverted Row',
          'Lat Pulldown',
          'Dumbbell Pullover',
          'Dumbbell Row',
        ],
      },
      'Wide-Grip Pull-Up': <String, List<String>>{
        'No Pull-Up Bar': <String>[
          'Inverted Row',
          'Lat Pulldown',
          'Dumbbell Pullover',
          'Dumbbell Row',
        ],
      },
      'Scapular Pull-Up': <String, List<String>>{
        'No Pull-Up Bar': <String>[
          'Inverted Row',
          'Lat Pulldown',
          'Dumbbell Pullover',
          'Dumbbell Row',
        ],
      },
      'Preacher Curl': <String, List<String>>{
        'No Bench': <String>[
          'Hammer Curl',
          'Barbell Curl',
          'Cable Curl',
          'Zottman Curl',
        ],
      },
      'Concentration Curl': <String, List<String>>{
        'No Bench': <String>[
          'Hammer Curl',
          'Barbell Curl',
          'Cable Curl',
          'Zottman Curl',
        ],
      },
      'Reverse Curl': <String, List<String>>{
        'No Barbell': <String>['Hammer Curl', 'Zottman Curl', 'Cable Curl'],
      },
      'Wrist Curl': <String, List<String>>{
        'No Barbell': <String>['Farmer Carry', 'Hammer Curl', 'Zottman Curl'],
      },
      'Hanging Leg Raise': <String, List<String>>{
        'No Pull-Up Bar': <String>[
          'Lying Leg Raise',
          'Reverse Crunch',
          'V-Up',
          'Bicycle Crunch',
        ],
      },
      'Toes-to-Bar': <String, List<String>>{
        'No Pull-Up Bar': <String>[
          'Lying Leg Raise',
          'Reverse Crunch',
          'V-Up',
          'Bicycle Crunch',
        ],
      },
      'L-Sit': <String, List<String>>{
        'No Pull-Up Bar': <String>[
          'Hollow Hold',
          'Lying Leg Raise',
          'Reverse Crunch',
          'Plank',
        ],
      },
      'Landmine Rotation': <String, List<String>>{
        'No Barbell': <String>[
          'Russian Twist',
          'Dumbbell Woodchop',
          'Medicine Ball Rotational Throw',
        ],
      },
      'Sled Pull': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Weighted Ruck March',
          'Farmer Carry',
          'Bear Crawl',
          'Suitcase Carry',
        ],
      },
      'Hang Power Clean': <String, List<String>>{
        'No Barbell': <String>[
          'Thruster',
          'Dumbbell Clean and Press',
          'Dumbbell Complex',
          'Dumbbell Snatch',
        ],
      },
      'Tuck Jump': <String, List<String>>{
        'Low Impact': <String>[
          'Goblet Squat',
          'Step-Up',
          'Kettlebell Swing',
          'Hip Thrust',
        ],
      },
      'Split Jump': <String, List<String>>{
        'Low Impact': <String>[
          'Goblet Squat',
          'Step-Up',
          'Kettlebell Swing',
          'Hip Thrust',
        ],
      },
      'Single-Leg Hop': <String, List<String>>{
        'Low Impact': <String>[
          'Goblet Squat',
          'Step-Up',
          'Kettlebell Swing',
          'Hip Thrust',
        ],
      },
      'Bounding': <String, List<String>>{
        'Low Impact': <String>[
          'Goblet Squat',
          'Step-Up',
          'Kettlebell Swing',
          'Hip Thrust',
        ],
      },
      'High Knees': <String, List<String>>{
        'Low Impact': <String>[
          'Stationary Bike Ride',
          'Rowing Machine',
          'Elliptical Trainer',
          'Incline Treadmill Walk',
        ],
      },
      'Jumping Jack': <String, List<String>>{
        'Low Impact': <String>[
          'Stationary Bike Ride',
          'Rowing Machine',
          'Elliptical Trainer',
          'Incline Treadmill Walk',
        ],
      },
      'Battle Rope Wave': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Medicine Ball Slam',
          'Overhead Medicine Ball Throw',
          'Burpee',
          'Mountain Climber',
        ],
      },
      'Battle Rope Slam': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Medicine Ball Slam',
          'Overhead Medicine Ball Throw',
          'Burpee',
          'Mountain Climber',
        ],
      },
      'Incline Treadmill Walk': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Weighted Ruck March',
          'Jump Rope',
          'Shuttle Run',
          'Burpee',
        ],
      },
      'Stationary Bike Ride': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Weighted Ruck March',
          'Jump Rope',
          'Shuttle Run',
          'Burpee',
        ],
      },
      'Hill Sprint': <String, List<String>>{
        'Low Impact': <String>[
          'Stationary Bike Ride',
          'Rowing Machine',
          'Elliptical Trainer',
          'Incline Treadmill Walk',
        ],
      },
      'Flat Sprint': <String, List<String>>{
        'Low Impact': <String>[
          'Stationary Bike Ride',
          'Rowing Machine',
          'Elliptical Trainer',
          'Incline Treadmill Walk',
        ],
      },
      'Stair Climb': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Step-Up',
          'Hill Sprint',
          'Burpee',
          'Mountain Climber',
        ],
        'Low Impact': <String>[
          'Stationary Bike Ride',
          'Rowing Machine',
          'Elliptical Trainer',
          'Incline Treadmill Walk',
        ],
      },
      'Elliptical Trainer': <String, List<String>>{
        'No Cable or Machine': <String>[
          'Weighted Ruck March',
          'Jump Rope',
          'Shuttle Run',
          'Burpee',
        ],
      },
    };
