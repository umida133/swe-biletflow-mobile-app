import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/auth/domain/app_user.dart';

/// Result of a successful credential exchange.
class AuthSession {
  const AuthSession({required this.user, required this.accessToken});

  final AppUser user;
  final String accessToken;
}

class AuthRepository {
  const AuthRepository(this._dio);

  // Wired and ready; becomes used the moment the stubbed methods below
  // are swapped for their real requests.
  // ignore: unused_field
  final Dio _dio;

  /// Exchanges credentials for a session token.
  ///
  /// TODO(team): swap the stub below for the real call once POST /auth/login
  /// is live. The Dio wiring, header injection and error mapping are already
  /// in place -- only the commented block needs uncommenting.
  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async {
    // try {
    //   final response = await _dio.post<Map<String, dynamic>>(
    //     '/auth/login',
    //     data: <String, String>{'email': email, 'password': password},
    //   );
    //   final body = response.data!;
    //   return AuthSession(
    //     user: AppUser.fromJson(body['user'] as Map<String, dynamic>),
    //     accessToken: body['access_token'] as String,
    //   );
    // } on DioException catch (error) {
    //   throw error.error is ApiException
    //       ? error.error! as ApiException
    //       : ApiException.fromDio(error);
    // }

    await Future<void>.delayed(const Duration(milliseconds: 600));

    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      throw const ApiException('Enter a valid email address.');
    }
    if (password.length < 4) {
      throw const ApiException('Password must be at least 4 characters.');
    }

    return AuthSession(
      user: AppUser(
        id: 'stub-user',
        email: email,
        name: email.split('@').first,
      ),
      // Demo identity only, never an authorization credential or password.
      accessToken: 'demo:${Uri.encodeComponent(email)}',
    );
  }

  /// Resolves the user that owns a persisted token, so a returning user skips
  /// the login screen.
  Future<AppUser> currentUser(String accessToken) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (accessToken.startsWith('demo:')) {
      final email = Uri.decodeComponent(accessToken.substring(5));
      if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
        throw const ApiException('Enter a valid email address.');
      }
      return AppUser(
        id: 'stub-user',
        email: email,
        name: email.split('@').first,
      );
    }
    return const AppUser(
      id: 'stub-user',
      email: 'staff@biletflow.example.com',
      name: 'staff',
    );
  }

  Future<void> signOut() async {
    // TODO(team): POST /auth/logout to revoke the token server-side.
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(apiClientProvider));
});
