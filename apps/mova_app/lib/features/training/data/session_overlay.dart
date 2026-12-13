import '../../../core/offline/outbox.dart';
import 'session_models.dart';

/// Merges the workouts still sitting in the outbox into the day the server already answered.
///
/// Without this the user finishes a workout in the gym basement and the screen says "sem treinos
/// hoje" until signal returns — the same problem the diary overlay solves for meals.
///
/// Pure on purpose: no Dio, no storage, so the merge rules are unit-testable.
SessionDay withPendingSessions(SessionDay day, List<PendingWrite> pending) {
  final items = <WorkoutSessionLog>[...day.items];
  var added = false;

  for (final write in pending) {
    if (write.path != sessionsPath || write.method != 'POST') {
      continue;
    }
    if (!_isOn(write, day.date)) {
      continue;
    }
    final session = _sessionFrom(write);
    if (session == null) {
      continue;
    }
    items.add(session);
    added = true;
  }

  if (!added) {
    return day;
  }

  items.sort((a, b) => a.startedAt.compareTo(b.startedAt));

  var sets = 0;
  var volume = 0.0;
  for (final item in items) {
    sets += item.setCount;
    volume += item.volumeKg;
  }

  return SessionDay(
    date: day.date,
    sessions: items.length,
    sets: sets,
    volumeKg: round1(volume),
    items: List<WorkoutSessionLog>.unmodifiable(items),
  );
}

/// True when a queued session belongs to the day being shown. The server derives the day from
/// the stored `startedAt`, so the overlay must use the same rule.
bool _isOn(PendingWrite write, DateTime day) {
  final moment = _startedAt(write).toLocal();
  return moment.year == day.year && moment.month == day.month && moment.day == day.day;
}

DateTime _startedAt(PendingWrite write) {
  final raw = write.body['startedAt'];
  if (raw is String) {
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) {
      return parsed;
    }
  }
  return write.createdAt;
}

WorkoutSessionLog? _sessionFrom(PendingWrite write) {
  final rawSets = write.body['sets'] as List<dynamic>? ?? const <dynamic>[];
  final sets = <LogSetItem>[];

  for (final raw in rawSets) {
    if (raw is! Map<String, dynamic>) {
      continue;
    }
    final exerciseId = raw['exerciseId'];
    if (exerciseId is! String) {
      continue;
    }
    sets.add(LogSetItem(
      exerciseId: exerciseId,
      reps: (raw['reps'] as num?)?.toInt() ?? 0,
      weightKg: (raw['weightKg'] as num?)?.toDouble() ?? 0,
      rpe: (raw['rpe'] as num?)?.toDouble(),
    ));
  }

  if (sets.isEmpty) {
    return null;
  }

  return WorkoutSessionLog.queued(
    clientId: write.clientId,
    startedAt: _startedAt(write).toLocal(),
    sets: sets,
    perceivedEffort: (write.body['perceivedEffort'] as num?)?.toInt(),
    notes: write.body['notes'] as String?,
  );
}
