import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/offline/offline_context.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/session/session_controller.dart';

class Food {
  const Food({
    required this.id,
    required this.name,
    required this.category,
    required this.kcalPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    required this.verified,
    this.servingLabel,
    this.servingGrams,
  });

  final String id;
  final String name;
  final String category;
  final double kcalPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final bool verified;
  final String? servingLabel;
  final double? servingGrams;

  /// Energy for the default household portion, when the catalogue knows one.
  double? get kcalPerServing {
    final grams = servingGrams;
    if (grams == null) {
      return null;
    }
    return kcalPer100g * grams / 100;
  }

  factory Food.fromJson(Map<String, dynamic> json) {
    final macros = json['per100g'] as Map<String, dynamic>? ?? const <String, dynamic>{};
    final serving = json['defaultServing'] as Map<String, dynamic>?;
    return Food(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String? ?? 'OTHER',
      kcalPer100g: (macros['kcal'] as num?)?.toDouble() ?? 0,
      proteinPer100g: (macros['proteinG'] as num?)?.toDouble() ?? 0,
      carbsPer100g: (macros['carbsG'] as num?)?.toDouble() ?? 0,
      fatPer100g: (macros['fatG'] as num?)?.toDouble() ?? 0,
      verified: json['verified'] as bool? ?? false,
      servingLabel: serving?['label'] as String?,
      servingGrams: (serving?['grams'] as num?)?.toDouble(),
    );
  }
}

/// Cache name of one catalogue food, shared with the diary overlay so a queued meal can
/// still show the food it mentions.
String foodCacheKey(String id) => 'food:$id';

class NutritionApi {
  NutritionApi(this._dio, {OfflineContext? offline}) : _offline = offline;

  final Dio _dio;
  final OfflineContext? _offline;

  /// The page cached when the catalogue opens with no query; offline search filters it.
  static const String _bootstrap = 'catalogue::30';

  Future<List<Food>> search({String? query, int limit = 30}) async {
    final trimmed = query?.trim() ?? '';
    final name = 'catalogue:$trimmed:$limit';

    try {
      final response = await _dio.get<List<dynamic>>(
        '/api/v1/foods',
        queryParameters: <String, dynamic>{
          if (trimmed.isNotEmpty) 'q': trimmed,
          'limit': limit,
        },
      );
      final data = response.data ?? const <dynamic>[];
      await _remember(name, data);
      _offline?.connectionRestored();
      return data
          .cast<Map<String, dynamic>>()
          .map(Food.fromJson)
          .toList(growable: false);
    } on DioException catch (error) {
      final offline = _offline;
      if (offline != null && isNetworkFailure(error)) {
        final cached = await _cachedSearch(offline, name, trimmed, limit);
        if (cached != null) {
          offline.markOffline();
          return cached;
        }
      }
      throw ApiException.fromDio(error);
    }
  }

  /// Stores the page and every food in it, so a meal logged offline can be named.
  Future<void> _remember(String name, List<dynamic> data) async {
    final offline = _offline;
    if (offline == null) {
      return;
    }
    await offline.remember(name, <String, dynamic>{'items': data});
    for (final raw in data) {
      if (raw is Map<String, dynamic> && raw['id'] is String) {
        await offline.remember(foodCacheKey(raw['id'] as String), raw);
      }
    }
  }

  /// Exact page if this query was already searched, otherwise the bootstrap page filtered
  /// on the phone — a mobile connection is not spent on a search that cannot arrive.
  Future<List<Food>?> _cachedSearch(
    OfflineContext offline,
    String name,
    String query,
    int limit,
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
    final matches = needle.isEmpty
        ? items
        : items
            .where((raw) => '${raw['name']}'.toLowerCase().contains(needle))
            .toList(growable: false);

    return matches.take(limit).map(Food.fromJson).toList(growable: false);
  }
}

final nutritionApiProvider = Provider<NutritionApi>(
  (ref) => NutritionApi(
    ref.watch(dioProvider),
    offline: ref.watch(offlineContextProvider),
  ),
);
