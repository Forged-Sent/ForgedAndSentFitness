/// Read-only bundled guidance. Lists cannot be changed by callers.
class ChallengeGuide {
  ChallengeGuide({required List<ChallengeWeek> weeks})
    : weeks = List.unmodifiable(weeks);

  final List<ChallengeWeek> weeks;
}

class ChallengeWeek {
  ChallengeWeek({
    required this.number,
    required this.seasonName,
    required List<GuideChallenge> challenges,
  }) : challenges = List.unmodifiable(challenges);

  final int number;
  final String seasonName;
  final List<GuideChallenge> challenges;
}

class GuideChallenge {
  const GuideChallenge({
    required this.slot,
    required this.name,
    required this.description,
    required this.equipment,
    required this.scripture,
    required this.scaleDown,
    required this.alternate,
    required this.target,
    required this.unit,
  });

  final String slot;
  final String name;
  final String description;
  final String equipment;
  final String? scripture;
  final String? scaleDown;
  final String? alternate;
  final num target;
  final String unit;
}
