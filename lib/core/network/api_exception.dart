import 'package:dio/dio.dart';

/// Every network failure surfaces to the UI as one of these, so feature code
/// never has to know about Dio.
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.cause,
    this.isOffline = false,
  });

  /// The [ApiException] behind [error]: the one [apiClientProvider]'s
  /// interceptor attached, or a fresh mapping for a bare Dio client.
  factory ApiException.unwrap(DioException error) => error.error is ApiException
      ? error.error! as ApiException
      : ApiException.fromDio(error);

  /// Maps a raw [DioException] onto a message that is safe to show a user.
  factory ApiException.fromDio(DioException error) {
    final status = error.response?.statusCode;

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
      DioExceptionType.badResponse => _messageForStatus(status),
      DioExceptionType.unknown => 'Something went wrong.',
    };

    return ApiException(
      message,
      statusCode: status,
      cause: error,
      isOffline: switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.connectionError => true,
        _ => false,
      },
    );
  }

  static String _messageForStatus(int? status) => switch (status) {
    401 => 'Your session expired. Please sign in again.',
    403 => 'You do not have access to this event.',
    404 => 'Not found.',
    final int code when code >= 500 =>
      'BiletFlow is having trouble. Try again shortly.',
    _ => 'Request failed (HTTP $status).',
  };

  final String message;
  final int? statusCode;
  final Object? cause;

  /// True when the request never reached the backend (no network, or it timed
  /// out), as opposed to the backend answering with an error.
  final bool isOffline;

  /// True when the backend rejected our credentials -- the auth layer uses
  /// this to force a sign-out.
  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => 'ApiException($statusCode): $message';
}
