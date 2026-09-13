import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/logging/app_logger.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/storage/token_storage.dart';

const _logger = AppLogger('api');

/// The app-wide configured [Dio] instance.
///
/// Feature repositories depend on this provider rather than constructing their
/// own client, so base URL, auth header and error mapping stay in one place.
final apiClientProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: Env.connectTimeout,
      receiveTimeout: Env.receiveTimeout,
      headers: <String, String>{
        'Accept': 'application/json',
        'X-Api-Key': Env.apiKey,
      },
    ),
  );

  final tokenStorage = ref.watch(tokenStorageProvider);

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await tokenStorage.readAccessToken();
        if (token != null && token.isNotEmpty) {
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
      onError: (error, handler) {
        if (Env.enableHttpLogging) {
          _logger.warn(
            '<-- ERROR ${error.response?.statusCode} '
            '${error.requestOptions.uri}: ${error.message}',
          );
        }
        // Re-wrap so repositories only ever catch ApiException.
        handler.reject(
          DioException(
            requestOptions: error.requestOptions,
            response: error.response,
            type: error.type,
            error: ApiException.fromDio(error),
          ),
        );
      },
    ),
  );

  ref.onDispose(dio.close);
  return dio;
});
