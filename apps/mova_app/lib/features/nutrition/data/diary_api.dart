import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ids.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/offline/offline_context.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/offline/outbox.dart';
import '../../../core/session/session_controller.dart';
import 'diary_paths.dart';
import 'nutrition_api.dart';
import 'pending_overlay.dart';

double _toDouble(Object? value) => (value as num?)?.toDouble() ?? 0;

int _toInt(Object? value) => (value as num?)?.toInt() ?? 0;

/// Macro totals for a day or a meal. The server already rounds to one decimal.
class MacroTotals {
  const MacroTotals({
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  static const MacroTotals zero =
      MacroTotals(kcal: 0, proteinG: 0, carbsG: 0, fatG: 0);

  final double kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;

  factory MacroTotals.fromJson(Map<String, dynamic> json) {
    return MacroTotals(
      kcal: _toDouble(json['kcal']),
      proteinG: _toDouble(json['proteinG']),
      carbsG: _toDouble(json['carbsG']),
      fatG: _toDouble(json['fatG']),
    );
  }
}

/// One line of a meal log, frozen at write time (catalogue edits never rewrite history).
class MealItem {
  const MealItem({
    required this.id,
    required this.label,
    required this.grams,
    required this.kcal,
    this.foodId,
  });

  final String id;
  final String? foodId;
  final String label;
  final double grams;
  final double kcal;

  factory MealItem.fromJson(Map<String, dynamic> json) {
    return MealItem(
      id: json['id'] as String? ?? '',
      foodId: json['foodId'] as String?,
      label: json['label'] as String? ?? 'Sem nome',
      grams: _toDouble(json['grams']),
      kcal: _toDouble(json['kcal']),
    );
  }
}

class MealLog {
  const MealLog({
    required this.id,
    required this.mealType,
    required this.loggedAt,
    required this.items,
  });

  final String id;
  final String mealType;
  final DateTime loggedAt;
  final List<MealItem> items;

  double get kcal =>
      items.fold<double>(0, (sum, item) => sum + item.kcal);

  String get summary => items.map((item) => item.label).join(' · ');

  factory MealLog.fromJson(Map<String, dynamic> json) {
    final items = (json['items'] as List<dynamic>? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>()
        .map(MealItem.fromJson)
        .toList(growable: false);
    return MealLog(
      id: json['id'] as String? ?? '',
      mealType: json['mealType'] as String? ?? 'SNACK',
      loggedAt: DateTime.tryParse(json['loggedAt'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      items: items,
    );
  }
}

class NutritionTarget {
  const NutritionTarget({
    required this.strategy,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final String strategy;
  final int kcal;
  final int proteinG;
  final int carbsG;
  final int fatG;

  factory NutritionTarget.fromJson(Map<String, dynamic> json) {
    return NutritionTarget(
      strategy: json['strategy'] as String? ?? 'DEFAULT',
      kcal: _toInt(json['kcal']),
      proteinG: _toInt(json['proteinG']),
      carbsG: _toInt(json['carbsG']),
      fatG: _toInt(json['fatG']),
    );
  }
}

/// Everything the nutrition screen needs for one day, in a single round trip.
class NutritionDay {
  const NutritionDay({
    required this.date,
    required this.totals,
    required this.target,
    required this.waterMl,
    required this.meals,
  });

  final DateTime date;
  final MacroTotals totals;
  final NutritionTarget target;
  final int waterMl;
  final List<MealLog> meals;

  factory NutritionDay.fromJson(Map<String, dynamic> json) {
    final totals = json['totals'] as Map<String, dynamic>?;
    final target = json['target'] as Map<String, dynamic>?;
    final meals = (json['meals'] as List<dynamic>? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>()
        .map(MealLog.fromJson)
        .toList(growable: false);
    return NutritionDay(
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      totals: totals == null ? MacroTotals.zero : MacroTotals.fromJson(totals),
      target: target == null
          ? const NutritionTarget(
              strategy: 'DEFAULT',
              kcal: 2000,
              proteinG: 120,
              carbsG: 220,
              fatG: 65,
            )
          : NutritionTarget.fromJson(target),
      waterMl: _toInt(json['waterMl']),
      meals: meals,
    );
  }
}

/// A line to write: either a catalogue food plus grams, or free text that carries its own kcal.
class LogMealItem {
  const LogMealItem._({
    this.foodId,
    this.label,
    required this.grams,
    this.kcal,
  });

  factory LogMealItem.food({required String foodId, required double grams}) {
    return LogMealItem._(foodId: foodId, grams: grams);
  }

  factory LogMealItem.freeText({
    required String label,
    required double grams,
    required double kcal,
  }) {
    return LogMealItem._(label: label, grams: grams, kcal: kcal);
  }

  final String? foodId;
  final String? label;
  final double grams;
  final double? kcal;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      if (foodId != null) 'foodId': foodId else 'label': label,
      'grams': grams,
      if (kcal != null) 'kcal': kcal,
    };
  }
}

class DiaryApi {
  DiaryApi(this._dio, {OfflineContext? offline}) : _offline = offline;

  final Dio _dio;

  /// Absent in tests and for callers that only want the network path.
  final OfflineContext? _offline;

  static const String mealsPath = diaryMealsPath;
  static const String waterPath = diaryWaterPath;

  /// Day view; `null` asks the server for "today" in Africa/Luanda.
  ///
  /// A successful read refreshes the cache; without a network the last cached day is
  /// returned with the queued writes merged in, so the screen keeps making sense.
  Future<NutritionDay> day({DateTime? date}) async {
    final target = date ?? DateTime.now();
    final name = 'day:${isoDate(target)}';

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/v1/nutrition/day',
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
      return await _merged(NutritionDay.fromJson(payload));
    } on DioException catch (error) {
      final offline = _offline;
      if (offline != null && isNetworkFailure(error)) {
        final cached = await offline.cached(name);
        if (cached != null) {
          offline.markOffline();
          return _merged(NutritionDay.fromJson(cached.payload));
        }
      }
      throw ApiException.fromDio(error);
    }
  }

  /// Adds a meal. With no network the write goes to the outbox and comes back as a
  /// `local:` entry, which the day view renders until the queue is drained.
  Future<MealLog> logMeal({
    required String mealType,
    required List<LogMealItem> items,
    String? clientId,
  }) async {
    final id = clientId ?? newClientId();
    final loggedAt = DateTime.now();
    final body = <String, dynamic>{
      'clientId': id,
      'mealType': mealType,
      'source': 'APP',
      'items': items.map((item) => item.toJson()).toList(growable: false),
    };

    try {
      final response = await _dio.post<Map<String, dynamic>>(mealsPath, data: body);
      _offline?.connectionRestored();
      return MealLog.fromJson(response.data ?? const <String, dynamic>{});
    } on DioException catch (error) {
      final offline = _offline;
      if (offline != null && isNetworkFailure(error)) {
        // `loggedAt` is frozen at queue time so a replay keeps the original moment even
        // when the phone only gets signal hours later.
        await offline.enqueue(
          clientId: id,
          path: mealsPath,
          body: <String, dynamic>{
            ...body,
            'loggedAt': loggedAt.toUtc().toIso8601String(),
          },
          at: loggedAt,
        );
        return MealLog(
          id: 'local:$id',
          mealType: mealType,
          loggedAt: loggedAt,
          items: <MealItem>[
            for (final item in items)
              MealItem(
                id: 'local:$id',
                foodId: item.foodId,
                label: item.label ?? 'Alimento por sincronizar',
                grams: item.grams,
                kcal: item.kcal ?? 0,
              ),
          ],
        );
      }
      throw ApiException.fromDio(error);
    }
  }

  /// Removes a meal. A meal still in the outbox never reached the server, so dropping it
  /// from the queue is enough; a stored meal needs the network.
  Future<void> deleteMeal(String mealId) async {
    final clientId = mealId.startsWith('local:') ? mealId.substring(6) : null;
    if (clientId != null) {
      final offline = _offline;
      if (offline != null) {
        await offline.outbox.remove(clientId);
        await offline.sync.refreshPending();
        return;
      }
    }

    try {
      await _dio.delete<void>('$mealsPath/$mealId');
      _offline?.connectionRestored();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  /// Returns the day's water total, so callers can update without a second request.
  Future<int> addWater(int amountMl) async {
    final id = newClientId();
    final loggedAt = DateTime.now();

    try {
      final response = await _dio.post<Map<String, dynamic>>(
        waterPath,
        data: <String, dynamic>{
          'clientId': id,
          'amountMl': amountMl,
        },
      );
      _offline?.connectionRestored();
      final data = response.data ?? const <String, dynamic>{};
      return _toInt(data['waterMl']);
    } on DioException catch (error) {
      final offline = _offline;
      if (offline != null && isNetworkFailure(error)) {
        await offline.enqueue(
          clientId: id,
          path: waterPath,
          body: <String, dynamic>{
            'clientId': id,
            'amountMl': amountMl,
            'loggedAt': loggedAt.toUtc().toIso8601String(),
          },
          at: loggedAt,
        );
        return _offlineWater(loggedAt);
      }
      throw ApiException.fromDio(error);
    }
  }

  /// Merges the queued writes into a day, resolving catalogue names from the cache.
  Future<NutritionDay> _merged(NutritionDay day) async {
    final offline = _offline;
    if (offline == null) {
      return day;
    }
    final pending = await offline.pending();
    if (pending.isEmpty) {
      return day;
    }
    final foods = await _foodsFor(pending);
    return withPendingWrites(
      day: day,
      pending: pending,
      foodOf: (foodId) => foods[foodId],
    );
  }

  /// Catalogue entries the queued meals mention, read from the cache only: offline there
  /// is nothing else to read from.
  Future<Map<String, Food>> _foodsFor(List<PendingWrite> pending) async {
    final offline = _offline;
    if (offline == null) {
      return const <String, Food>{};
    }
    final foods = <String, Food>{};
    for (final write in pending) {
      final items = write.body['items'] as List<dynamic>? ?? const <dynamic>[];
      for (final raw in items) {
        if (raw is! Map<String, dynamic>) {
          continue;
        }
        final id = raw['foodId'] as String?;
        if (id == null || foods.containsKey(id)) {
          continue;
        }
        final entry = await offline.cached(foodCacheKey(id));
        if (entry == null) {
          continue;
        }
        try {
          foods[id] = Food.fromJson(entry.payload);
        } catch (_) {
          // An outdated cached shape is not worth crashing the diary over.
        }
      }
    }
    return foods;
  }

  /// Water total the user should see while offline: cached day plus queued glasses.
  Future<int> _offlineWater(DateTime at) async {
    final offline = _offline;
    if (offline == null) {
      return 0;
    }
    final cached = await offline.cached('day:${isoDate(at)}');
    final base = cached == null
        ? NutritionDay(
            date: DateTime(at.year, at.month, at.day),
            totals: MacroTotals.zero,
            target: const NutritionTarget(
              strategy: 'DEFAULT',
              kcal: 2000,
              proteinG: 120,
              carbsG: 220,
              fatG: 65,
            ),
            waterMl: 0,
            meals: const <MealLog>[],
          )
        : NutritionDay.fromJson(cached.payload);
    final pending = await offline.pending();
    // Water never needs the catalogue, so the lookup is skipped here.
    final overlay = withPendingWrites(day: base, pending: pending);
    return overlay.waterMl;
  }
}

final diaryApiProvider = Provider<DiaryApi>(
  (ref) => DiaryApi(ref.watch(dioProvider), offline: ref.watch(offlineContextProvider)),
);
