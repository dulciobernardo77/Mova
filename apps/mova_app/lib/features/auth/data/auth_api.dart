import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/session/session.dart';

class AuthApi {
  AuthApi(this._dio);

  final Dio _dio;

  Future<Session> register({
    required String email,
    required String password,
    required String displayName,
    String? phone,
  }) {
    return _sessionCall(
      () => _dio.post<Map<String, dynamic>>(
        '/api/v1/auth/register',
        data: <String, dynamic>{
          'email': email.trim(),
          'password': password,
          'displayName': displayName.trim(),
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        },
      ),
    );
  }

  Future<Session> login({required String email, required String password}) {
    return _sessionCall(
      () => _dio.post<Map<String, dynamic>>(
        '/api/v1/auth/login',
        data: <String, dynamic>{
          'email': email.trim(),
          'password': password,
        },
      ),
    );
  }

  Future<Session> _sessionCall(
    Future<Response<Map<String, dynamic>>> Function() request,
  ) async {
    try {
      final response = await request();
      final payload = response.data;
      if (payload == null) {
        throw const ApiException(
          code: 'empty_response',
          message: 'Resposta inválida do servidor.',
        );
      }
      return Session.fromAuthPayload(payload);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}

final authApiProvider = Provider<AuthApi>((ref) => AuthApi(ref.watch(bareDioProvider)));
