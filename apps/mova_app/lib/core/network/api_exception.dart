import 'package:dio/dio.dart';

/// Client-facing error with a stable `code` (matches the backend error envelope) and a
/// message that can be shown to the user as-is.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
  });

  final String code;
  final String message;
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

  /// True when the server was never reached, so the write is safe to keep and retry.
  bool get isOffline => code == 'network_unavailable';

  /// Maps a [DioException] onto the backend's `ApiError` envelope when present.
  factory ApiException.fromDio(DioException error) {
    final response = error.response;
    if (response == null) {
      return const ApiException(
        code: 'network_unavailable',
        message: 'Sem ligação ao servidor. Verifica a tua internet e tenta de novo.',
      );
    }

    final data = response.data;
    if (data is Map<String, dynamic>) {
      final code = data['code'] as String? ?? 'request_failed';
      final message = data['message'] as String? ?? 'O pedido falhou.';
      return ApiException(
        code: code,
        message: message,
        statusCode: response.statusCode,
      );
    }

    return ApiException(
      code: 'request_failed',
      message: 'O pedido falhou (${response.statusCode}).',
      statusCode: response.statusCode,
    );
  }

  @override
  String toString() => 'ApiException($code): $message';
}

/// True when the failure is the network, not the server — safe to retry and to surface as "offline".
///
/// Deliberately free of `dart:io` so the same code compiles for web.
bool isNetworkFailure(Object error) {
  if (error is DioException) {
    return error.response == null ||
        error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout;
  }
  return false;
}
