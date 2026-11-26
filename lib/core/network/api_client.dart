import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/logging/app_logger.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/storage/token_storage.dart';

const _logger = AppLogger('api');

/// Raised on this signal when the refresh token no longer works, so the auth
/// layer can sign the user out. Listened to by the auth controller.
final sessionExpiredProvider = NotifierProvider<SessionExpiredSignal, int>(
  SessionExpiredSignal.new,
);

class SessionExpiredSignal extends Notifier<int> {
  @override
  int build() => 0;

  void fire() => state++;
}

/// The app-wide configured [Dio] instance.
///
/// Feature repositories depend on this provider rather than constructing their
/// own client, so base URL, auth header, token refresh and error mapping stay
/// in one place.
final apiClientProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiRoot,
      connectTimeout: Env.connectTimeout,
      receiveTimeout: Env.receiveTimeout,
      headers: <String, String>{
        'Accept': 'application/json',
        if (Env.apiKey.isNotEmpty) 'X-Api-Key': Env.apiKey,
      },
    ),
  );

  final tokenStorage = ref.watch(tokenStorageProvider);
  Future<_Refresh>? refreshing;

  /// Swaps the refresh token for a new pair. Concurrent 401s share one call,
  /// because the backend revokes the old refresh token on use. A network blip
  /// or server error is [_Refresh.unreachable], never "session over".
  Future<_Refresh> refresh() => refreshing ??= () async {
    try {
      final refreshToken = await tokenStorage.readRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        return _Refresh.rejected;
      }
      final bare = Dio(BaseOptions(baseUrl: Env.apiRoot));
      final response = await bare.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: <String, String>{'refresh_token': refreshToken},
      );
      final body = response.data!;
      await tokenStorage.writeAccessToken(body['access_token'] as String);
      await tokenStorage.writeRefreshToken(body['refresh_token'] as String);
      return _Refresh.renewed;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      return status == 400 || status == 401 || status == 403
          ? _Refresh.rejected
          : _Refresh.unreachable;
    } on Object {
      return _Refresh.unreachable;
    } finally {
      refreshing = null;
    }
  }();

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await tokenStorage.readAccessToken();
        // An explicit header (sign-in's first /me call) wins over storage.
        if (token != null &&
            token.isNotEmpty &&
            options.headers['Authorization'] == null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        if (Env.enableHttpLogging) {
          _logger.debug('--> ${options.method} ${options.uri}');
        }
        handler.next(options);
      },
      onResponse: (response, handler) {
        if (Env.enableHttpLogging) {
          _logger.debug(
            '<-- ${response.statusCode} ${response.requestOptions.uri}',
          );
        }
        handler.next(response);
      },
      onError: (error, handler) async {
        if (Env.enableHttpLogging) {
          _logger.warn(
            '<-- ERROR ${error.response?.statusCode} '
            '${error.requestOptions.uri}: ${error.message}',
          );
        }
        final request = error.requestOptions;
        final isAuthCall = request.path.startsWith('/auth/');
        final hadToken = request.headers['Authorization'] != null;
        if (error.response?.statusCode == 401 &&
            hadToken &&
            !isAuthCall &&
            request.extra['retried'] != true) {
          // Another request may already have renewed the tokens.
          final current = await tokenStorage.readAccessToken();
          final stale = request.headers['Authorization'] != 'Bearer $current';
          final outcome = stale ? _Refresh.renewed : await refresh();
          if (outcome == _Refresh.renewed) {
            try {
              request.extra['retried'] = true;
              // A sent multipart body (file upload) cannot be reused.
              final data = request.data;
              if (data is FormData) request.data = data.clone();
              request.headers['Authorization'] =
                  'Bearer ${await tokenStorage.readAccessToken()}';
              final retry = await dio.fetch<dynamic>(request);
              return handler.resolve(retry);
            } on DioException catch (retryError) {
              return handler.reject(_wrap(retryError));
            }
          }
          if (outcome == _Refresh.rejected) {
            // The refresh token is dead: the session is over.
            if (ref.mounted) ref.read(sessionExpiredProvider.notifier).fire();
          } else {
            // Could not reach the server to renew: keep the session.
            return handler.reject(
              DioException.connectionError(
                requestOptions: request,
                reason: 'Could not renew the session',
              ),
            );
          }
        }
        // Re-wrap so repositories only ever catch ApiException.
        handler.reject(_wrap(error));
      },
    ),
  );

  ref.onDispose(dio.close);
  return dio;
});

enum _Refresh { renewed, rejected, unreachable }

DioException _wrap(DioException error) => DioException(
  requestOptions: error.requestOptions,
  response: error.response,
  type: error.type,
  error: ApiException.fromDio(error),
);
