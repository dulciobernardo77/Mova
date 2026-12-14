/// Paths shared by the API client, the page and the tests, so a renamed route cannot drift.
const String socialFeedPath = '/api/v1/social/feed';
const String socialAthletesPath = '/api/v1/social/athletes';
const String socialFollowingPath = '/api/v1/social/following';

String followPath(String userId) => '$socialFollowingPath/$userId';

String kudosPath(String sessionId) => '/api/v1/social/sessions/$sessionId/kudos';

/// One workout in the feed: the session totals, who did it and how many people congratulated it.
class FeedItem {
  const FeedItem({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.startedAt,
    required this.setCount,
    required this.totalReps,
    required this.volumeKg,
    required this.exercises,
    required this.kudos,
    required this.kudosByMe,
    this.authorAvatarUrl,
    this.perceivedEffort,
    this.notes,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String? authorAvatarUrl;
  final DateTime startedAt;
  final int? perceivedEffort;
  final String? notes;
  final int setCount;
  final int totalReps;
  final double volumeKg;

  /// Exercise names resolved by the server, in first-seen order of the session.
  final List<String> exercises;
  final int kudos;
  final bool kudosByMe;

  /// Used after a toggle: the server returns the fresh count, so the card never refetches.
  FeedItem copyWith({int? kudos, bool? kudosByMe}) {
    return FeedItem(
      id: id,
      authorId: authorId,
      authorName: authorName,
      authorAvatarUrl: authorAvatarUrl,
      startedAt: startedAt,
      perceivedEffort: perceivedEffort,
      notes: notes,
      setCount: setCount,
      totalReps: totalReps,
      volumeKg: volumeKg,
      exercises: exercises,
      kudos: kudos ?? this.kudos,
      kudosByMe: kudosByMe ?? this.kudosByMe,
    );
  }

  factory FeedItem.fromJson(Map<String, dynamic> json) {
    return FeedItem(
      id: json['id'] as String,
      authorId: json['authorId'] as String? ?? '',
      authorName: json['authorName'] as String? ?? 'Atleta MOVA',
      authorAvatarUrl: json['authorAvatarUrl'] as String?,
      startedAt: DateTime.tryParse('${json['startedAt']}')?.toLocal() ?? DateTime.now(),
      perceivedEffort: (json['perceivedEffort'] as num?)?.toInt(),
      notes: json['notes'] as String?,
      setCount: (json['setCount'] as num?)?.toInt() ?? 0,
      totalReps: (json['totalReps'] as num?)?.toInt() ?? 0,
      volumeKg: (json['volumeKg'] as num?)?.toDouble() ?? 0,
      exercises: (json['exercises'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<String>()
          .toList(growable: false),
      kudos: (json['kudos'] as num?)?.toInt() ?? 0,
      kudosByMe: json['kudosByMe'] as bool? ?? false,
    );
  }
}

/// One page of the feed. [nextBefore] is the keyset cursor of the next page, null at the end.
class FeedPage {
  const FeedPage({required this.items, this.nextBefore});

  final List<FeedItem> items;
  final DateTime? nextBefore;

  bool get hasMore => nextBefore != null;

  factory FeedPage.fromJson(Map<String, dynamic> json) {
    return FeedPage(
      items: (json['items'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(FeedItem.fromJson)
          .toList(growable: false),
      nextBefore: json['nextBefore'] == null
          ? null
          : DateTime.tryParse('${json['nextBefore']}')?.toLocal(),
    );
  }
}

/// Someone in the discover list, with whether the current user already follows them.
class Athlete {
  const Athlete({
    required this.id,
    required this.displayName,
    required this.visibility,
    required this.following,
  });

  final String id;
  final String displayName;
  final String visibility;
  final bool following;

  /// Public profiles only in discovery; the server already hides the private ones.
  bool get isPublic => visibility == 'PUBLIC';

  Athlete copyWith({bool? following}) {
    return Athlete(
      id: id,
      displayName: displayName,
      visibility: visibility,
      following: following ?? this.following,
    );
  }

  factory Athlete.fromJson(Map<String, dynamic> json) {
    return Athlete(
      id: json['id'] as String,
      displayName: json['displayName'] as String? ?? 'Atleta MOVA',
      visibility: json['visibility'] as String? ?? 'PRIVATE',
      following: json['following'] as bool? ?? false,
    );
  }
}

/// The count after a kudos toggle.
class Kudos {
  const Kudos({required this.kudos, required this.kudosByMe});

  final int kudos;
  final bool kudosByMe;

  factory Kudos.fromJson(Map<String, dynamic> json) {
    return Kudos(
      kudos: (json['kudos'] as num?)?.toInt() ?? 0,
      kudosByMe: json['kudosByMe'] as bool? ?? false,
    );
  }
}
