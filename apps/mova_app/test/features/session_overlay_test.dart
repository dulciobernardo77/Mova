import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/core/offline/outbox.dart';
import 'package:mova_app/features/training/data/session_models.dart';
import 'package:mova_app/features/training/data/session_overlay.dart';

SessionDay _day(DateTime date, {List<WorkoutSessionLog> items = const <WorkoutSessionLog>[]}) {
  var sets = 0;
  var volume = 0.0;
  for (final item in items) {
    sets += item.setCount;
    volume += item.volumeKg;
  }
  return SessionDay(
    date: date,
    sessions: items.length,
    sets: sets,
    volumeKg: round1(volume),
    items: items,
  );
}

PendingWrite _sessionWrite(
  String clientId,
  DateTime startedAt, {
  List<({String exerciseId, int reps, double weightKg})> sets =
      const <({String exerciseId, int reps, double weightKg})>[],
  int? perceivedEffort,
  String path = sessionsPath,
  String method = 'POST',
}) {
  return PendingWrite(
    clientId: clientId,
    method: method,
    path: path,
    body: <String, dynamic>{
      'clientId': clientId,
      'startedAt': startedAt.toUtc().toIso8601String(),
      if (perceivedEffort != null) 'perceivedEffort': perceivedEffort,
      'sets': <Map<String, dynamic>>[
        for (final set in sets)
          <String, dynamic>{
            'exerciseId': set.exerciseId,
            'reps': set.reps,
            'weightKg': set.weightKg,
          },
      ],
    },
    createdAt: startedAt,
  );
}

void main() {
  final day = DateTime(2026, 12, 13);

  test('a queued session adds its sets and volume to the cached day', () {
    final merged = withPendingSessions(
      _day(day),
      <PendingWrite>[
        _sessionWrite(
          'c1',
          DateTime(2026, 12, 13, 7, 30),
          sets: const <({String exerciseId, int reps, double weightKg})>[
            (exerciseId: 'ex-1', reps: 12, weightKg: 50),
            (exerciseId: 'ex-1', reps: 8, weightKg: 50),
          ],
          perceivedEffort: 8,
        ),
      ],
    );

    expect(merged.sessions, 1);
    expect(merged.sets, 2);
    expect(merged.items.single.id, 'local:c1');
    expect(merged.items.single.isLocal, isTrue);
    expect(merged.items.single.totalReps, 20);
    expect(merged.items.single.perceivedEffort, 8);
    expect(merged.volumeKg, closeTo(1000, 0.01));
  });

  test('volume keeps the server rounding after the merge', () {
    final base = _day(
      day,
      items: <WorkoutSessionLog>[
        WorkoutSessionLog(
          id: 'session-1',
          clientId: 'c-0',
          startedAt: DateTime(2026, 12, 13, 6),
          setCount: 1,
          totalReps: 5,
          volumeKg: 60,
          sets: const <LoggedSet>[
            LoggedSet(exerciseId: 'ex-1', setIndex: 1, reps: 5, weightKg: 12),
          ],
        ),
      ],
    );

    final merged = withPendingSessions(
      base,
      <PendingWrite>[
        _sessionWrite(
          'c1',
          DateTime(2026, 12, 13, 18),
          sets: const <({String exerciseId, int reps, double weightKg})>[
            (exerciseId: 'ex-2', reps: 3, weightKg: 1.75),
          ],
        ),
      ],
    );

    // 60 + 5.25 = 65.25, rounded the way the server rounds.
    expect(merged.volumeKg, closeTo(65.3, 0.01));
    expect(merged.sets, 2);
    expect(merged.sessions, 2);
  });

  test('a session from another day is left alone', () {
    final merged = withPendingSessions(
      _day(day),
      <PendingWrite>[
        _sessionWrite(
          'c1',
          DateTime(2026, 12, 12, 20),
          sets: const <({String exerciseId, int reps, double weightKg})>[
            (exerciseId: 'ex-1', reps: 10, weightKg: 40),
          ],
        ),
      ],
    );

    expect(merged.items, isEmpty);
    expect(merged.volumeKg, 0);
  });

  test('writes for other routes or methods never leak into the day', () {
    final merged = withPendingSessions(
      _day(day),
      <PendingWrite>[
        _sessionWrite(
          'c1',
          DateTime(2026, 12, 13, 9),
          path: '/api/v1/nutrition/meals',
          sets: const <({String exerciseId, int reps, double weightKg})>[
            (exerciseId: 'ex-1', reps: 10, weightKg: 40),
          ],
        ),
        _sessionWrite(
          'c2',
          DateTime(2026, 12, 13, 9),
          method: 'DELETE',
          sets: const <({String exerciseId, int reps, double weightKg})>[
            (exerciseId: 'ex-1', reps: 10, weightKg: 40),
          ],
        ),
      ],
    );

    expect(merged.items, isEmpty);
  });

  test('a queued write without sets is ignored instead of inventing a session', () {
    final merged = withPendingSessions(
      _day(day),
      <PendingWrite>[_sessionWrite('c1', DateTime(2026, 12, 13, 7))],
    );

    expect(merged.items, isEmpty);
  });

  test('sessions stay chronological after the merge', () {
    final base = _day(
      day,
      items: <WorkoutSessionLog>[
        WorkoutSessionLog(
          id: 'session-late',
          clientId: 'c-late',
          startedAt: DateTime(2026, 12, 13, 19),
          setCount: 1,
          totalReps: 8,
          volumeKg: 400,
          sets: const <LoggedSet>[
            LoggedSet(exerciseId: 'ex-1', setIndex: 1, reps: 8, weightKg: 50),
          ],
        ),
      ],
    );

    final merged = withPendingSessions(
      base,
      <PendingWrite>[
        _sessionWrite(
          'c1',
          DateTime(2026, 12, 13, 7),
          sets: const <({String exerciseId, int reps, double weightKg})>[
            (exerciseId: 'ex-2', reps: 10, weightKg: 30),
          ],
        ),
      ],
    );

    expect(
      merged.items.map((item) => item.startedAt.hour),
      <int>[7, 19],
    );
    expect(merged.items.first.id, 'local:c1');
  });
}
