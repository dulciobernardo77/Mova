import 'package:flutter_test/flutter_test.dart';
import 'package:mova_app/core/session/session.dart';

void main() {
  final session = Session(
    userId: '0193f2a1-0000-7000-8000-000000000001',
    email: 'atleta@mova.ao',
    accessToken: 'access-1',
    refreshToken: 'refresh-1',
    accessTokenExpiresAt: _expiry,
  );

  group('Session', () {
    test('survives an encode/decode round trip', () {
      final restored = Session.decode(session.encode());

      expect(restored, isNotNull);
      expect(restored!.userId, session.userId);
      expect(restored.email, session.email);
      expect(restored.accessToken, 'access-1');
      expect(restored.refreshToken, 'refresh-1');
      expect(restored.accessTokenExpiresAt, _expiry);
    });

    test('decode returns null for missing or empty payloads', () {
      expect(Session.decode(null), isNull);
      expect(Session.decode(''), isNull);
    });

    test('reads the auth envelope the backend returns', () {
      final parsed = Session.fromAuthPayload(<String, dynamic>{
        'user': <String, dynamic>{
          'id': 'u-1',
          'email': 'atleta@mova.ao',
          'locale': 'pt-AO',
          'region': 'AO',
        },
        'tokens': <String, dynamic>{
          'accessToken': 'a',
          'refreshToken': 'r',
          'accessTokenExpiresAt': '2026-12-11T10:15:00Z',
        },
      });

      expect(parsed.userId, 'u-1');
      expect(parsed.accessToken, 'a');
      expect(parsed.refreshToken, 'r');
      expect(parsed.accessTokenExpiresAt.isUtc, isTrue);
    });

    test('copyWith replaces only the tokens that were rotated', () {
      final rotated = session.copyWith(refreshToken: 'refresh-2');

      expect(rotated.refreshToken, 'refresh-2');
      expect(rotated.accessToken, session.accessToken);
      expect(rotated.userId, session.userId);
    });
  });
}

final DateTime _expiry = DateTime.utc(2026, 12, 11, 10, 15);
