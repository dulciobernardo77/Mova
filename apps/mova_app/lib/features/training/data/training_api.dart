import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ids.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/offline/offline_context.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/session/session_controller.dart';
import 'plan_models.dart';
import 'session_models.dart';
import 'session_overlay.dart';

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.muscleGroup,
    required this.equipment,
    required this.difficulty,
    required this.unilateral,
    this.instructions,
  });

  final String id;
  final String name;
  final String muscleGroup;
  final String equipment;
  final String difficulty;
  final bool unilateral;
  final String? instructions;

  factory Exercise.fromJson(Map<String, dynamic> json) {
    return Exercise(
      id: json['id'] as String,
      name: json['name'] as String,
      muscleGroup: json['muscleGroup'] as String,
      equipment: json['equipment'] as String,
      difficulty: json['difficulty'] as String,
      unilateral: json['unilateral'] as bool? ?? false,
      instructions: json['instructions'] as String?,
    );
  }
}

class TrainingApi {
  TrainingApi(this._dio, {OfflineContext? offline}) : _offline = offline;

  final Dio _dio;
  final OfflineContext? _offline;

  /// The unfiltered list cached at first open; offline filters run over it.
  static const String _bootstrap = 'exercises:::50';

  Future<List<Exercise>> search({String? query, String? muscleGroup}) async {
    final trimmed = query?.trim() ?? '';
    final group = muscleGroup ?? '';
    final name = 'exercises:$trimmed:$group:50';

    try {
      final response = await _dio.get<List<dynamic>>(
        '/api/v1/exercises',
        queryParameters: <String, dynamic>{
          if (trimmed.isNotEmpty) 'q': trimmed,
          if (group.isNotEmpty) 'muscleGroup': group,
          'limit': 50,
        },
      );
      final data = response.data ?? const <dynamic>[];
      final offline = _offline;
      if (offline != null) {
        await offline.remember(name, <String, dynamic>{'items': data});
        offline.connectionRestored();
      }
      return data
          .cast<Map<String, dynamic>>()
          .map(Exercise.fromJson)
          .toList(growable: false);
    } on DioException catch (error) {
      final offline = _offline;
      if (offline != null && isNetworkFailure(error)) {
        final cached = await _cachedSearch(offline, name, trimmed, group);
        if (cached != null) {
          offline.markOffline();
          return cached;
        }
      }
      throw ApiException.fromDio(error);
    }
  }

  /// MOVA plans the user can adopt. Cached like the catalogue: the picker opens offline.
  Future<List<PlanSummary>> plans() async {
    const name = 'plans';

    try {
      final response = await _dio.get<List<dynamic>>(plansPath);
      final data = response.data ?? const <dynamic>[];
      final offline = _offline;
      if (offline != null) {
        await offline.remember(name, <String, dynamic>{'items': data});
        offline.connectionRestored();
      }
      return data
          .whereType<Map<String, dynamic>>()
          .map(PlanSummary.fromJson)
          .toList(growable: false);
    } on DioException catch (error) {
      final offline = _offline;
      if (offline != null && isNetworkFailure(error)) {
        final cached = await offline.cached(name);
        if (cached != null) {
          offline.markOffline();
          return (cached.payload['items'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map<String, dynamic>>()
              .map(PlanSummary.fromJson)
              .toList(growable: false);
        }
      }
      throw ApiException.fromDio(error);
    }
  }

  /// The plan being followed, or null when the user has not adopted one yet.
  ///
  /// `no_active_plan` is a normal state, not an error: the card offers the picker instead. When the
  /// network is gone the cached copy answers, so the plan of the day survives the gym basement.
  Future<ActivePlan?> activePlan() async {
    const name = 'plan:active';

    try {
      final response = await _dio.get<Map<String, dynamic>>('$plansPath/active');
      final payload = response.data ?? const <String, dynamic>{};
      final offline = _offline;
      if (offline != null) {
        await offline.remember(name, payload);
        offline.connectionRestored();
      }
      return ActivePlan.fromJson(payload);
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) {
        return null;
      }
      final offline = _offline;
      if (offline != null && isNetworkFailure(error)) {
        final cached = await offline.cached(name);
        if (cached != null) {
          offline.markOffline();
          return ActivePlan.fromJson(cached.payload);
        }
      }
      throw ApiException.fromDio(error);
    }
  }

  /// Copies a template into the user's private plan. Adoption is a deliberate online action: with
  /// no network the user gets the error instead of a plan that only exists on this phone.
  Future<PlanDetail> adoptPlan(String planId) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>('$plansPath/$planId/adopt');
      _offline?.connectionRestored();
      return PlanDetail.fromJson(response.data ?? const <String, dynamic>{});
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  /// History of one day with the queued sessions merged in, so a workout finished without
  /// signal stays on screen until the queue drains.
  Future<SessionDay> day({DateTime? date}) async {
    final target = date ?? DateTime.now();
    final name = 'sessions:${isoDate(target)}';

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        sessionsPath,
        queryParameters: <String, dynamic>{
          if (date != null) 'date': isoDate(date),
        },
      );
      final payload = response.data ?? const <String, dynamic>{};
      final offline = _offline;
      if (offline != null) {
        await offline.remember(name, payload);
        offline.connectionRestored();
      }
      return await _withPending(SessionDay.fromJson(payload));
    } on DioException catch (error) {
      final offline = _offline;
      if (offline != null && isNetworkFailure(error)) {
        final cached = await offline.cached(name);
        if (cached != null) {
          offline.markOffline();
          return _withPending(SessionDay.fromJson(cached.payload));
        }
      }
      throw ApiException.fromDio(error);
    }
  }

  /// Logs a performed workout. With no network the write goes to the outbox and comes back as a
  /// `local:` session; `startedAt` is frozen at queue time so a replay lands on the day the user
  /// trained, not the day signal returned.
  Future<WorkoutSessionLog> logSession({
    required List<LogSetItem> sets,
    int? perceivedEffort,
    String? notes,
    String? planDayId,
    String? clientId,
  }) async {
    final id = clientId ?? newClientId();
    final startedAt = DateTime.now();
    final body = <String, dynamic>{
      'clientId': id,
      if (planDayId != null) 'planDayId': planDayId,
      if (perceivedEffort != null) 'perceivedEffort': perceivedEffort,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      'sets': sets.map((item) => item.toJson()).toList(growable: false),
    };

    try {
      final response = await _dio.post<Map<String, dynamic>>(sessionsPath, data: body);
      _offline?.connectionRestored();
      return WorkoutSessionLog.fromJson(response.data ?? const <String, dynamic>{});
    } on DioException catch (error) {
      final offline = _offline;
      if (offline != null && isNetworkFailure(error)) {
        await offline.enqueue(
          clientId: id,
          path: sessionsPath,
          body: <String, dynamic>{...body, 'startedAt': startedAt.toUtc().toIso8601String()},
        );
        return WorkoutSessionLog.queued(
          clientId: id,
          startedAt: startedAt,
          sets: sets,
          perceivedEffort: perceivedEffort,
          notes: notes?.trim(),
          planDayId: planDayId,
        );
      }
      throw ApiException.fromDio(error);
    }
  }

  Future<SessionDay> _withPending(SessionDay base) async {
    final offline = _offline;
    if (offline == null) {
      return base;
    }
    return withPendingSessions(base, await offline.pending());
  }

  Future<List<Exercise>?> _cachedSearch(
    OfflineContext offline,
    String name,
    String query,
    String group,
  ) async {
    final exact = await offline.cached(name);
    final pool = exact ?? await offline.cached(_bootstrap);
    if (pool == null) {
      return null;
    }

    final items = (pool.payload['items'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
    final needle = query.toLowerCase();
    final matches = items.where((raw) {
      final byName = needle.isEmpty ||
          '${raw['name']}'.toLowerCase().contains(needle);
      final byGroup = group.isEmpty || raw['muscleGroup'] == group;
      return byName && byGroup;
    }).toList(growable: false);

    return matches.map(Exercise.fromJson).toList(growable: false);
  }
}

final trainingApiProvider = Provider<TrainingApi>(
  (ref) => TrainingApi(
    ref.watch(dioProvider),
    offline: ref.watch(offlineContextProvider),
  ),
);
