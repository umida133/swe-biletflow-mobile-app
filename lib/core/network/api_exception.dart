import 'package:dio/dio.dart';

/// Every network failure surfaces to the UI as one of these, so feature code
/// never has to know about Dio.
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.cause,
    this.isOffline = false,
    this.code,
    this.details,
  });

  /// The [ApiException] behind [error]: the one [apiClientProvider]'s
  /// interceptor attached, or a fresh mapping for a bare Dio client.
  factory ApiException.unwrap(DioException error) => error.error is ApiException
      ? error.error! as ApiException
      : ApiException.fromDio(error);

  /// Maps a raw [DioException] onto a message that is safe to show a user.
  ///
  /// The backend answers errors as `{"error": {"code", "message", "details"}}`;
  /// its `message` is preferred over our generic wording.
  factory ApiException.fromDio(DioException error) {
    final status = error.response?.statusCode;
    final body = error.response?.data;
    String? serverMessage;
    String? code;
    Object? details;
    if (body is Map && body['error'] is Map) {
      final err = body['error'] as Map;
      serverMessage = err['message'] as String?;
      code = err['code'] as String?;
      details = err['details'];
    } else if (body is Map && body['message'] is String) {
      serverMessage = body['message'] as String;
    }

    final message = switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.transformTimeout =>
        'The server took too long to respond. Check your connection.',
      DioExceptionType.connectionError =>
        'Could not reach BiletFlow. Check your connection.',
      DioExceptionType.cancel => 'Request cancelled.',
      DioExceptionType.badCertificate => 'Could not verify the server.',
      DioExceptionType.badResponse =>
        _usable(serverMessage) ?? _messageForStatus(status),
      DioExceptionType.unknown => 'Something went wrong.',
    };

    return ApiException(
      message,
      statusCode: status,
      cause: error,
      code: code,
      details: details,
      isOffline: switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.connectionError => true,
        _ => false,
      },
    );
  }

  static String? _usable(String? m) =>
      (m == null || m.trim().isEmpty) ? null : m.trim();

  static String _messageForStatus(int? status) => switch (status) {
    401 => 'Your session expired. Please sign in again.',
    403 => 'You do not have access to this.',
    404 => 'Not found.',
    final int code when code >= 500 =>
      'BiletFlow is having trouble. Try again shortly.',
    _ => 'Request failed (HTTP $status).',
  };

  final String message;
  final int? statusCode;
  final Object? cause;

  /// Machine-readable backend code, e.g. `already_checked_in`.
  final String? code;

  /// Backend `error.details`: a map for check-in verdicts, a list for
  /// validation errors.
  final Object? details;

  /// True when the request never reached the backend (no network, or it timed
  /// out), as opposed to the backend answering with an error.
  final bool isOffline;

  /// True when the backend rejected our credentials -- the auth layer uses
  /// this to force a sign-out.
  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() =>
      'ApiException($statusCode${code == null ? '' : '/$code'}): $message';
}
