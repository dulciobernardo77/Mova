/// Path shared by the API client, the overlay and the tests, so a renamed route cannot drift.
const String sessionsPath = '/api/v1/training/sessions';

/// One set as the user entered it. The server assigns `setIndex` from the list order, so the
/// client never sends a second numbering that could disagree with the first.
class LogSetItem {
  const LogSetItem({
    required this.exerciseId,
    required this.reps,
    required this.weightKg,
    this.rpe,
  });

  final String exerciseId;
  final int reps;
  final double weightKg;
  final double? rpe;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'exerciseId': exerciseId,
      'reps': reps,
      'weightKg': weightKg,
      if (rpe != null) 'rpe': rpe,
    };
  }
}

class LoggedSet {
  const LoggedSet({
    required this.exerciseId,
    required this.setIndex,
    required this.reps,
    required this.weightKg,
    this.rpe,
  });

  final String exerciseId;
  final int setIndex;
  final int reps;
  final double weightKg;
  final double? rpe;

  factory LoggedSet.fromJson(Map<String, dynamic> json) {
    return LoggedSet(
      exerciseId: json['exerciseId'] as String,
      setIndex: (json['setIndex'] as num?)?.toInt() ?? 1,
      reps: (json['reps'] as num?)?.toInt() ?? 0,
      weightKg: (json['weightKg'] as num?)?.toDouble() ?? 0,
      rpe: (json['rpe'] as num?)?.toDouble(),
    );
  }
}

/// One performed workout. A session that never reached the server is `local:<clientId>`,
/// mirroring how the diary marks queued meals.
class WorkoutSessionLog {
  const WorkoutSessionLog({
    required this.id,
    required this.clientId,
    required this.startedAt,
    this.finishedAt,
    this.perceivedEffort,
    this.notes,
    this.planDayId,
    required this.setCount,
    required this.totalReps,
    required this.volumeKg,
    required this.sets,
  });

  final String id;
  final String clientId;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final int? perceivedEffort;
  final String? notes;

  /// The plan day the session was started from; null for an ad-hoc workout, and also for a queued
  /// session whose plan day the server dropped as stale.
  final String? planDayId;
  final int setCount;
  final int totalReps;
  final double volumeKg;
  final List<LoggedSet> sets;

  bool get isLocal => id.startsWith('local:');

  factory WorkoutSessionLog.fromJson(Map<String, dynamic> json) {
    final sets = (json['sets'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(LoggedSet.fromJson)
        .toList(growable: false);

    return WorkoutSessionLog(
      id: json['id'] as String,
      clientId: json['clientId'] as String? ?? '',
      startedAt: DateTime.parse(json['startedAt'] as String).toLocal(),
      finishedAt: json['finishedAt'] == null
          ? null
          : DateTime.parse(json['finishedAt'] as String).toLocal(),
      perceivedEffort: (json['perceivedEffort'] as num?)?.toInt(),
      notes: json['notes'] as String?,
      planDayId: json['planDayId'] as String?,
      setCount: (json['setCount'] as num?)?.toInt() ?? sets.length,
      totalReps: (json['totalReps'] as num?)?.toInt() ?? 0,
      volumeKg: (json['volumeKg'] as num?)?.toDouble() ?? 0,
      sets: sets,
    );
  }

  /// What a queued write would look like once the server accepted it: same totals the server
  /// computes (reps summed, volume = reps × kg), so the screen does not jump after a sync.
  factory WorkoutSessionLog.queued({
    required String clientId,
    required DateTime startedAt,
    required List<LogSetItem> sets,
    int? perceivedEffort,
    String? notes,
    String? planDayId,
  }) {
    var totalReps = 0;
    var volume = 0.0;
    final logged = <LoggedSet>[];

    for (var index = 0; index < sets.length; index++) {
      final item = sets[index];
      totalReps += item.reps;
      volume += item.reps * item.weightKg;
      logged.add(LoggedSet(
        exerciseId: item.exerciseId,
        setIndex: index + 1,
        reps: item.reps,
        weightKg: item.weightKg,
        rpe: item.rpe,
      ));
    }

    return WorkoutSessionLog(
      id: 'local:$clientId',
      clientId: clientId,
      startedAt: startedAt,
      perceivedEffort: perceivedEffort,
      notes: notes,
      planDayId: planDayId,
      setCount: logged.length,
      totalReps: totalReps,
      volumeKg: round1(volume),
      sets: List<LoggedSet>.unmodifiable(logged),
    );
  }
}

/// One day of training with its totals, as the server aggregates them.
class SessionDay {
  const SessionDay({
    required this.date,
    required this.sessions,
    required this.sets,
    required this.volumeKg,
    required this.items,
  });

  final DateTime date;
  final int sessions;
  final int sets;
  final double volumeKg;
  final List<WorkoutSessionLog> items;

  bool get hasAny => items.isNotEmpty;

  factory SessionDay.fromJson(Map<String, dynamic> json) {
    final items = (json['items'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(WorkoutSessionLog.fromJson)
        .toList(growable: false);

    return SessionDay(
      date: DateTime.parse(json['date'] as String),
      sessions: (json['sessions'] as num?)?.toInt() ?? items.length,
      sets: (json['sets'] as num?)?.toInt() ?? 0,
      volumeKg: (json['volumeKg'] as num?)?.toDouble() ?? 0,
      items: items,
    );
  }

  static SessionDay empty(DateTime date) {
    return SessionDay(date: date, sessions: 0, sets: 0, volumeKg: 0, items: const <WorkoutSessionLog>[]);
  }
}

/// One decimal, matching the rounding the server applies to volume.
double round1(double value) => (value * 10).roundToDouble() / 10;
