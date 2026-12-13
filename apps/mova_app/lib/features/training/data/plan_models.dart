/// Path shared by the API client, the UI and the tests, so a renamed route cannot drift.
const String plansPath = '/api/v1/training/plans';

/// One card of the plan picker: what the user needs to choose, without the exercise list.
class PlanSummary {
  const PlanSummary({
    required this.id,
    required this.title,
    required this.goal,
    required this.level,
    required this.location,
    required this.daysPerWeek,
    required this.days,
  });

  final String id;
  final String title;
  final String goal;
  final String level;
  final String location;
  final int daysPerWeek;

  /// Day titles in rotation order.
  final List<String> days;

  factory PlanSummary.fromJson(Map<String, dynamic> json) {
    return PlanSummary(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Plano',
      goal: json['goal'] as String? ?? '',
      level: json['level'] as String? ?? '',
      location: json['location'] as String? ?? '',
      daysPerWeek: (json['daysPerWeek'] as num?)?.toInt() ?? 0,
      days: (json['days'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<String>()
          .toList(growable: false),
    );
  }
}

/// A prescribed exercise: sets and a rep range, no load — weight is earned in the session.
class PlanExerciseRef {
  const PlanExerciseRef({
    required this.exerciseId,
    required this.name,
    required this.muscleGroup,
    required this.equipment,
    required this.sets,
    required this.repsMin,
    required this.repsMax,
    required this.restSeconds,
    this.notes,
  });

  final String exerciseId;
  final String? name;
  final String? muscleGroup;
  final String? equipment;
  final int sets;
  final int repsMin;
  final int repsMax;
  final int restSeconds;
  final String? notes;

  /// "3 × 8-12", or "3 × 10" when the range is a single number.
  String get prescription =>
      repsMin == repsMax ? '$sets × $repsMin' : '$sets × $repsMin-$repsMax';

  factory PlanExerciseRef.fromJson(Map<String, dynamic> json) {
    return PlanExerciseRef(
      exerciseId: json['exerciseId'] as String,
      name: json['name'] as String?,
      muscleGroup: json['muscleGroup'] as String?,
      equipment: json['equipment'] as String?,
      sets: (json['sets'] as num?)?.toInt() ?? 0,
      repsMin: (json['repsMin'] as num?)?.toInt() ?? 0,
      repsMax: (json['repsMax'] as num?)?.toInt() ?? 0,
      restSeconds: (json['restSeconds'] as num?)?.toInt() ?? 0,
      notes: json['notes'] as String?,
    );
  }
}

class PlanDay {
  const PlanDay({
    required this.id,
    required this.dayIndex,
    required this.title,
    required this.focus,
    required this.exercises,
  });

  final String id;
  final int dayIndex;
  final String title;
  final String? focus;
  final List<PlanExerciseRef> exercises;

  factory PlanDay.fromJson(Map<String, dynamic> json) {
    return PlanDay(
      id: json['id'] as String,
      dayIndex: (json['dayIndex'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? 'Treino',
      focus: json['focus'] as String?,
      exercises: (json['exercises'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(PlanExerciseRef.fromJson)
          .toList(growable: false),
    );
  }
}

/// A whole plan. `template` tells whether this is a MOVA template or the user's private copy.
class PlanDetail {
  const PlanDetail({
    required this.id,
    required this.title,
    required this.goal,
    required this.level,
    required this.location,
    required this.daysPerWeek,
    required this.template,
    required this.days,
  });

  final String id;
  final String title;
  final String goal;
  final String level;
  final String location;
  final int daysPerWeek;
  final bool template;
  final List<PlanDay> days;

  PlanDay? dayAt(int index) {
    for (final day in days) {
      if (day.dayIndex == index) {
        return day;
      }
    }
    return null;
  }

  factory PlanDetail.fromJson(Map<String, dynamic> json) {
    return PlanDetail(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Plano',
      goal: json['goal'] as String? ?? '',
      level: json['level'] as String? ?? '',
      location: json['location'] as String? ?? '',
      daysPerWeek: (json['daysPerWeek'] as num?)?.toInt() ?? 0,
      template: json['template'] as bool? ?? false,
      days: (json['days'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(PlanDay.fromJson)
          .toList(growable: false),
    );
  }
}

/// The plan being followed plus the day the rotation is on.
///
/// The rotation advances one day per logged session (the server derives it), so the screen never
/// has to guess from the weekday.
class ActivePlan {
  const ActivePlan({required this.plan, required this.nextDayIndex});

  final PlanDetail plan;
  final int nextDayIndex;

  /// The day to train now; falls back to the first day if the rotation index has no match.
  PlanDay? get today => plan.dayAt(nextDayIndex) ?? (plan.days.isEmpty ? null : plan.days.first);

  factory ActivePlan.fromJson(Map<String, dynamic> json) {
    return ActivePlan(
      plan: PlanDetail.fromJson(json['plan'] as Map<String, dynamic>? ?? const <String, dynamic>{}),
      nextDayIndex: (json['nextDayIndex'] as num?)?.toInt() ?? 0,
    );
  }
}
