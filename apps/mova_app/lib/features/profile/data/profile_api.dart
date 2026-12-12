import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/session/session_controller.dart';

/// The account itself (identity module) — changes rarely.
class Account {
  const Account({
    required this.id,
    required this.email,
    required this.locale,
    required this.region,
    required this.createdAt,
    this.phone,
  });

  final String id;
  final String email;
  final String locale;
  final String region;
  final DateTime createdAt;
  final String? phone;

  factory Account.fromJson(Map<String, dynamic> json) {
    return Account(
      id: json['id'] as String,
      email: json['email'] as String,
      locale: json['locale'] as String? ?? 'pt-AO',
      region: json['region'] as String? ?? 'AO',
      createdAt: DateTime.parse(json['createdAt'] as String),
      phone: json['phone'] as String?,
    );
  }
}

/// Profile traits that drive plans. Enums arrive as their server names
/// (FAT_LOSS, HOME, PRIVATE, ...) and are translated for display only.
class Profile {
  const Profile({
    required this.displayName,
    this.birthDate,
    this.sex,
    this.heightCm,
    this.primaryGoal,
    this.experienceLevel,
    this.trainingLocation,
    this.visibility,
    this.avatarUrl,
  });

  final String? displayName;
  final String? birthDate;
  final String? sex;
  final double? heightCm;
  final String? primaryGoal;
  final String? experienceLevel;
  final String? trainingLocation;
  final String? visibility;
  final String? avatarUrl;

  factory Profile.fromJson(Map<String, dynamic> json) {
    return Profile(
      displayName: json['displayName'] as String?,
      birthDate: json['birthDate'] as String?,
      sex: json['sex'] as String?,
      heightCm: (json['heightCm'] as num?)?.toDouble(),
      primaryGoal: json['primaryGoal'] as String?,
      experienceLevel: json['experienceLevel'] as String?,
      trainingLocation: json['trainingLocation'] as String?,
      visibility: json['visibility'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
    );
  }
}

class Me {
  const Me({required this.account, required this.profile});

  final Account account;
  final Profile profile;

  factory Me.fromJson(Map<String, dynamic> json) {
    return Me(
      account: Account.fromJson(json['user'] as Map<String, dynamic>),
      profile: Profile.fromJson(json['profile'] as Map<String, dynamic>),
    );
  }
}

class ProfileApi {
  ProfileApi(this._dio);

  final Dio _dio;

  Future<Me> me() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/api/v1/me');
      return Me.fromJson(response.data ?? const <String, dynamic>{});
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  /// Partial update: fields left out keep their current value. Sending an
  /// explicit value always wins.
  Future<Profile> update({
    String? displayName,
    String? birthDate,
    String? sex,
    double? heightCm,
    String? primaryGoal,
    String? experienceLevel,
    String? trainingLocation,
    String? visibility,
  }) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/api/v1/me/profile',
        data: <String, dynamic>{
          if (displayName != null) 'displayName': displayName,
          if (birthDate != null) 'birthDate': birthDate,
          if (sex != null) 'sex': sex,
          if (heightCm != null) 'heightCm': heightCm,
          if (primaryGoal != null) 'primaryGoal': primaryGoal,
          if (experienceLevel != null) 'experienceLevel': experienceLevel,
          if (trainingLocation != null) 'trainingLocation': trainingLocation,
          if (visibility != null) 'visibility': visibility,
        },
      );
      return Profile.fromJson(response.data ?? const <String, dynamic>{});
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}

final profileApiProvider =
    Provider<ProfileApi>((ref) => ProfileApi(ref.watch(dioProvider)));

/// Account + profile of the signed-in user, shared by the dashboard and the
/// profile tab. Call `ref.invalidate(meProvider)` after changes.
final meProvider = FutureProvider<Me>((ref) {
  return ref.watch(profileApiProvider).me();
});

