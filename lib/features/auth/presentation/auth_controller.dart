import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/logging/app_logger.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/storage/token_storage.dart';
import 'package:biletflow/features/auth/data/auth_repository.dart';
import 'package:biletflow/features/auth/domain/auth_state.dart';

const _logger = AppLogger('auth');

/// Owns the session. Everything that needs to know whether someone is signed
/// in -- including the router's redirect -- reads this provider.
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    // Kick off token restore without blocking the first frame; the router
    // parks on the splash screen while status is `unknown`.
    unawaited(_restoreSession());
    return const AuthState.unknown();
  }

  Future<void> _restoreSession() async {
    final storage = ref.read(tokenStorageProvider);
    try {
      final token = await storage.readAccessToken();
      if (token == null || token.isEmpty) {
        state = const AuthState.signedOut();
        return;
      }
      final user = await ref.read(authRepositoryProvider).currentUser(token);
      state = AuthState.signedIn(user);
    } on ApiException catch (error) {
      _logger.warn('Session restore failed: ${error.message}');
      await storage.clear();
      state = const AuthState.signedOut();
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    if (state.isSubmitting) {
      return;
    }
    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      final session = await ref
          .read(authRepositoryProvider)
          .signIn(email: email.trim(), password: password);
      await ref
          .read(tokenStorageProvider)
          .writeAccessToken(session.accessToken);
      state = AuthState.signedIn(session.user);
    } on ApiException catch (error) {
      state = AuthState.signedOut(errorMessage: error.message);
    }
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    await ref.read(tokenStorageProvider).clear();
    state = const AuthState.signedOut();
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
