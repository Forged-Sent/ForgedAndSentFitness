import '../domain/workout_plan.dart';

/// Program guidance only. The weight and progression sections of the
/// source are deliberately excluded (Workout-Q13 and weight advice A).
typedef CoachBrief = ({String mission, List<String> why, List<String> focus});

/// Use the workout's own plan day even after a trade. For a session this
/// comes from its snapshot, without reopening the plan or asset bundle.
/// The parity test covers every day of the bundled Forged schedule.
CoachBrief? coachBriefFor({
  required String program,
  required int day,
  required int week,
  required String sessionType,
}) {
  if (program != WorkoutPlan.defaultProgram ||
      day < 1 ||
      day > 365 ||
      week != 1 + (day - 1) ~/ 7) {
    return null;
  }
  return switch (((day - 1) % 7 + 1, sessionType)) {
    (1, 'Core') => _squat,
    (2 || 4, 'Recovery') => _recovery,
    (3, 'Core') => _deadlift,
    (5, 'Core') => _press,
    (6, 'Optional') => _optional,
    _ => null,
  };
}

// Copied from seed/workout-themes.json for the program in the app.
const CoachBrief _squat = (
  mission: 'Get stronger. Day A: the squat.',
  why: <String>[
    'Challenging weights, clean form, repeated week after week. That\'s how strength is built.',
    'Full body every session, so no single day is make-or-break.',
  ],
  focus: <String>[
    'Squat first, so your legs get your freshest effort.',
    'Warm up well. Build to your first working set gradually.',
  ],
);

const CoachBrief _recovery = (
  mission: 'Recover. Don\'t train.',
  why: <String>[
    'Easy movement sends blood to sore muscles and loosens stiff joints.',
    'Hard effort today steals from the days that build you.',
  ],
  focus: <String>[
    'At home, no equipment, 30 minutes or less.',
    'Easy effort only. Finish feeling better than you started.',
    'Feel good? Don\'t turn it into a workout. That\'s how men stall.',
    'Core work lives on recovery days so it never tires you before heavy sets.',
    'Two short core holds: hold steady, breathe, stop before your form slips.',
  ],
);

const CoachBrief _deadlift = (
  mission: 'Get stronger. Day B: the deadlift.',
  why: <String>[
    'Challenging weights, clean form, repeated week after week. That\'s how strength is built.',
    'Full body every session, so no single day is make-or-break.',
  ],
  focus: <String>[
    'Hinge and row: build the back of your body.',
    'Keep your back flat on every hinge and row.',
  ],
);

const CoachBrief _press = (
  mission: 'Get stronger. Day C: the bench press.',
  why: <String>[
    'Challenging weights, clean form, repeated week after week. That\'s how strength is built.',
    'Full body every session, so no single day is make-or-break.',
  ],
  focus: <String>[
    'Press and pull: build chest, shoulders and back.',
    'Shoulder blades pulled back and down on every press.',
  ],
);

const CoachBrief _optional = (
  mission: 'Bonus practice. Optional.',
  why: <String>[
    'Extra practice on your lifts and a little more muscle-building volume.',
  ],
  focus: <String>[
    'Sore, tired, busy or sleeping poorly? Skip it. Skipping never hurts your progress.',
  ],
);
