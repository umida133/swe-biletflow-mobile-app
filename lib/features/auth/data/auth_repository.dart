import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/auth/domain/app_user.dart';

/// Result of a successful credential exchange.
class AuthSession {
  const AuthSession({
    required this.user,
    required this.accessToken,
    this.refreshToken,
  });

  final AppUser user;
  final String accessToken;
  final String? refreshToken;
}

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

/// Account operations. [DemoAuthRepository] runs offline for demos; the live
/// one talks to `/api/v1/auth/*` and `/api/v1/me`.
abstract interface class AuthRepository {
  factory AuthRepository(Dio dio, {bool useStubData = true}) =>
      useStubData ? const DemoAuthRepository() : LiveAuthRepository(dio);

  Future<AuthSession> signIn({required String email, required String password});

  /// Resolves the user that owns a persisted token.
  Future<AppUser> currentUser(String accessToken);

  Future<void> signOut({String? refreshToken});

  Future<AppUser> register({
    required String email,
    required String password,
    required String fullName,
    required bool organizer,
    String locale = 'en',
  });

  Future<void> verifyEmail(String token);

  Future<void> resendVerification(String email);

  Future<void> requestPasswordReset(String email);

  Future<void> confirmPasswordReset({
    required String token,
    required String newPassword,
  });

  Future<AppUser> updateProfile({String? fullName, String? locale});
}

class LiveAuthRepository implements AuthRepository {
  const LiveAuthRepository(this._dio);

  final Dio _dio;

  @override
  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async {
    final tokens = await _dio.postMap(
      '/auth/login',
      body: {'email': email, 'password': password},
    );
    final access = tokens['access_token'] as String;
    // The login reply has no user: fetch it with the fresh token.
    final me = await guardApi(
      () => _dio.get<Map<String, dynamic>>(
        '/me',
        options: Options(headers: {'Authorization': 'Bearer $access'}),
      ),
    );
    return AuthSession(
      user: AppUser.fromJson(me.data!),
      accessToken: access,
      refreshToken: tokens['refresh_token'] as String?,
    );
  }

  @override
  Future<AppUser> currentUser(String accessToken) async =>
      AppUser.fromJson(await _dio.getMap('/me'));

  @override
  Future<void> signOut({String? refreshToken}) async {
    if (refreshToken == null || refreshToken.isEmpty) return;
    await _dio.postVoid('/auth/logout', body: {'refresh_token': refreshToken});
  }

  @override
  Future<AppUser> register({
    required String email,
    required String password,
    required String fullName,
    required bool organizer,
    String locale = 'en',
  }) async => AppUser.fromJson(
    await _dio.postMap(
      '/auth/register',
      body: {
        'email': email,
        'password': password,
        'full_name': fullName,
        'locale': locale,
        'role': organizer ? 'organizer' : 'attendee',
      },
    ),
  );

  @override
  Future<void> verifyEmail(String token) =>
      _dio.postVoid('/auth/verify-email', body: {'token': token});

  @override
  Future<void> resendVerification(String email) =>
      _dio.postVoid('/auth/verify-email/resend', body: {'email': email});

  @override
  Future<void> requestPasswordReset(String email) =>
      _dio.postVoid('/auth/password-reset/request', body: {'email': email});

  @override
  Future<void> confirmPasswordReset({
    required String token,
    required String newPassword,
  }) => _dio.postVoid(
    '/auth/password-reset/confirm',
    body: {'token': token, 'new_password': newPassword},
  );

  @override
  Future<AppUser> updateProfile({String? fullName, String? locale}) async =>
      AppUser.fromJson(
        await _dio.patchMap(
          '/me',
          body: withoutNulls({'full_name': fullName, 'locale': locale}),
        ),
      );
}

/// Offline demo accounts: any valid email and a 4+ character password.
class DemoAuthRepository implements AuthRepository {
  const DemoAuthRepository();

  static AppUser _user(String email) => AppUser(
    id: 'stub-user',
    email: email,
    name: email.split('@').first,
    roles: const {AppRole.attendee},
  );

  @override
  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!_emailPattern.hasMatch(email)) {
      throw const ApiException('Enter a valid email address.');
    }
    if (password.length < 4) {
      throw const ApiException('Password must be at least 4 characters.');
    }
    return AuthSession(
      user: _user(email),
      // Demo identity only, never an authorization credential or password.
      accessToken: 'demo:${Uri.encodeComponent(email)}',
    );
  }

  @override
  Future<AppUser> currentUser(String accessToken) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (accessToken.startsWith('demo:')) {
      final email = Uri.decodeComponent(accessToken.substring(5));
      if (!_emailPattern.hasMatch(email)) {
        throw const ApiException('Enter a valid email address.');
      }
      return _user(email);
    }
    return _user('staff@biletflow.example.com');
  }

  @override
  Future<void> signOut({String? refreshToken}) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }

  Never _needsBackend() => throw const ApiException(
    'This needs the live backend. Set USE_STUB_DATA=false in .env.',
  );

  @override
  Future<AppUser> register({
    required String email,
    required String password,
    required String fullName,
    required bool organizer,
    String locale = 'en',
  }) async => _needsBackend();

  @override
  Future<void> verifyEmail(String token) async => _needsBackend();

  @override
  Future<void> resendVerification(String email) async => _needsBackend();

  @override
  Future<void> requestPasswordReset(String email) async => _needsBackend();

  @override
  Future<void> confirmPasswordReset({
    required String token,
    required String newPassword,
  }) async => _needsBackend();

  @override
  Future<AppUser> updateProfile({String? fullName, String? locale}) async =>
      _needsBackend();
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(apiClientProvider),
    useStubData: Env.useStubData,
  );
});
