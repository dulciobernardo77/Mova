import 'dart:convert';

/// Authenticated session: the access token is short-lived (15 min) and the refresh token is
/// single-use, rotated on every refresh by the backend.
class Session {
  const Session({
    required this.userId,
    required this.email,
    required this.accessToken,
    required this.refreshToken,
    required this.accessTokenExpiresAt,
  });

  final String userId;
  final String email;
  final String accessToken;
  final String refreshToken;
  final DateTime accessTokenExpiresAt;

  factory Session.fromAuthPayload(Map<String, dynamic> payload) {
    final user = payload['user'] as Map<String, dynamic>;
    final tokens = payload['tokens'] as Map<String, dynamic>;
    return Session(
      userId: user['id'] as String,
      email: user['email'] as String,
      accessToken: tokens['accessToken'] as String,
      refreshToken: tokens['refreshToken'] as String,
      accessTokenExpiresAt: DateTime.parse(tokens['accessTokenExpiresAt'] as String),
    );
  }

  Map<String, dynamic> toStorageJson() => <String, dynamic>{
        'userId': userId,
        'email': email,
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'accessTokenExpiresAt': accessTokenExpiresAt.toIso8601String(),
      };

  factory Session.fromStorageJson(Map<String, dynamic> json) => Session(
        userId: json['userId'] as String,
        email: json['email'] as String,
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
        accessTokenExpiresAt:
            DateTime.parse(json['accessTokenExpiresAt'] as String),
      );

  String encode() => jsonEncode(toStorageJson());

  static Session? decode(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return Session.fromStorageJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
  }

  Session copyWith({String? accessToken, String? refreshToken, DateTime? accessTokenExpiresAt}) {
    return Session(
      userId: userId,
      email: email,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      accessTokenExpiresAt: accessTokenExpiresAt ?? this.accessTokenExpiresAt,
    );
  }
}
