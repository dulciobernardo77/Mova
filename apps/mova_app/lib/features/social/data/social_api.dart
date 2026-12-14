import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/offline/offline_context.dart';
import '../../../core/offline/offline_providers.dart';
import '../../../core/session/session_controller.dart';
import 'social_models.dart';

/// Client of the social module: follow graph, feed and kudos.
///
/// Reads fall back to the last cached page, so the tab opens with no signal. Writes are
/// deliberate online actions and fail loudly instead of being queued — a kudos replayed
/// tomorrow would congratulate a workout nobody remembers, and a follow is a decision of now.
class SocialApi {
  SocialApi(this._dio, {OfflineContext? offline}) : _offline = offline;

  final Dio _dio;
  final OfflineContext? _offline;

  static const String _feed = 'social:feed';
  static const String _athletes = 'social:athletes';
  static const String _following = 'social:following';

  static const int _pageSize = 20;

  /// Newest page of the feed. Older pages are live-only: the cache keeps the page that opens
  /// the tab, not an ever-growing history of every workout the user ever scrolled past.
  Future<FeedPage> feed({DateTime? before}) async {
    final first = before == null;

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        socialFeedPath,
        queryParameters: <String, dynamic>{
          if (before != null) 'before': before.toUtc().toIso8601String(),
          'limit': _pageSize,
        },
      );
      final payload = response.data ?? const <String, dynamic>{};
      final offline = _offline;
      if (offline != null) {
        if (first) {
          await offline.remember(_feed, payload);
        }
        offline.connectionRestored();
      }
      return FeedPage.fromJson(payload);
    } on DioException catch (error) {
      final offline = _offline;
      if (first && offline != null && isNetworkFailure(error)) {
        final cached = await offline.cached(_feed);
        if (cached != null) {
          offline.markOffline();
          return FeedPage.fromJson(cached.payload);
        }
      }
      throw ApiException.fromDio(error);
    }
  }

  /// Athletes who are not private. The unfiltered list is cached; the search runs over it offline.
  Future<List<Athlete>> athletes({String? query}) async {
    final trimmed = query?.trim() ?? '';

    try {
      final response = await _dio.get<List<dynamic>>(
        socialAthletesPath,
        queryParameters: <String, dynamic>{
          if (trimmed.isNotEmpty) 'query': trimmed,
        },
      );
      final data = response.data ?? const <dynamic>[];
      final offline = _offline;
      if (offline != null) {
        if (trimmed.isEmpty) {
          await offline.remember(_athletes, <String, dynamic>{'items': data});
        }
        offline.connectionRestored();
      }
      return data
          .whereType<Map<String, dynamic>>()
          .map(Athlete.fromJson)
          .toList(growable: false);
    } on DioException catch (error) {
      final offline = _offline;
      if (offline != null && isNetworkFailure(error)) {
        final cached = await offline.cached(_athletes);
        if (cached != null) {
          offline.markOffline();
          final needle = trimmed.toLowerCase();
          return (cached.payload['items'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map<String, dynamic>>()
              .map(Athlete.fromJson)
              .where((athlete) =>
                  needle.isEmpty || athlete.displayName.toLowerCase().contains(needle))
              .toList(growable: false);
        }
      }
      throw ApiException.fromDio(error);
    }
  }

  Future<List<Athlete>> following() async {
    try {
      final response = await _dio.get<List<dynamic>>(socialFollowingPath);
      final data = response.data ?? const <dynamic>[];
      final offline = _offline;
      if (offline != null) {
        await offline.remember(_following, <String, dynamic>{'items': data});
        offline.connectionRestored();
      }
      return data
          .whereType<Map<String, dynamic>>()
          .map(Athlete.fromJson)
          .toList(growable: false);
    } on DioException catch (error) {
      final offline = _offline;
      if (offline != null && isNetworkFailure(error)) {
        final cached = await offline.cached(_following);
        if (cached != null) {
          offline.markOffline();
          return (cached.payload['items'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map<String, dynamic>>()
              .map(Athlete.fromJson)
              .toList(growable: false);
        }
      }
      throw ApiException.fromDio(error);
    }
  }

  /// Idempotent on the server: following twice is still one edge.
  Future<Athlete> follow(String userId) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(followPath(userId));
      _offline?.connectionRestored();
      return Athlete.fromJson(response.data ?? const <String, dynamic>{});
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<void> unfollow(String userId) async {
    try {
      await _dio.delete<void>(followPath(userId));
      _offline?.connectionRestored();
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  /// `on: true` congratulates, `false` takes it back; the answer carries the fresh count.
  Future<Kudos> toggleKudos(String sessionId, {required bool on}) async {
    final path = kudosPath(sessionId);
    try {
      final response = on
          ? await _dio.post<Map<String, dynamic>>(path)
          : await _dio.delete<Map<String, dynamic>>(path);
      _offline?.connectionRestored();
      return Kudos.fromJson(response.data ?? const <String, dynamic>{});
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}

final socialApiProvider = Provider<SocialApi>(
  (ref) => SocialApi(
    ref.watch(dioProvider),
    offline: ref.watch(offlineContextProvider),
  ),
);
