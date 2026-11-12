import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/logging/app_logger.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/storage/token_storage.dart';
import 'package:biletflow/features/auth/data/auth_repository.dart';
import 'package:biletflow/features/auth/domain/auth_state.dart';
import 'package:biletflow/features/check_in/data/demo_admission_store.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';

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
      if (!ref.mounted) return;
      if (token == null || token.isEmpty) {
        state = const AuthState.signedOut();
        return;
      }
      final user = await ref.read(authRepositoryProvider).currentUser(token);
      if (!ref.mounted) return;
      ref.read(admissionStoreProvider.notifier).actor = user.email;
      state = AuthState.signedIn(user);
    } on ApiException catch (error) {
      _logger.warn('Session restore failed: ${error.message}');
      try {
        await storage.clear();
      } on Object {
        /* Recovery can still show sign-in if storage is unavailable. */
      }
      if (!ref.mounted) return;
      state = const AuthState.signedOut();
    } on Object {
      if (!ref.mounted) return;
      state = const AuthState.signedOut(
        errorMessage: 'Unable to restore the session. Please sign in again.',
      );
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
      if (!ref.mounted) return;
      await ref
          .read(tokenStorageProvider)
          .writeAccessToken(session.accessToken);
      if (!ref.mounted) return;
      state = AuthState.signedIn(session.user);
      ref.read(admissionStoreProvider.notifier).actor = session.user.email;
    } on ApiException catch (error) {
      if (!ref.mounted) return;
      state = AuthState.signedOut(errorMessage: error.message);
    } on Object {
      if (!ref.mounted) return;
      state = const AuthState.signedOut(
        errorMessage: 'Unable to save the session. Please try again.',
      );
    }
  }

  Future<void> signOut() async {
    if (state.isSubmitting) return;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      await ref.read(authRepositoryProvider).signOut();
      await ref.read(tokenStorageProvider).clear();
    } on Object {
      if (!ref.mounted) return;
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Unable to clear the session. Please try again.',
      );
      return;
    }
    if (!ref.mounted) return;
    ref.read(selectedEventProvider.notifier).clear();
    ref.invalidate(admissionStoreProvider);
    state = const AuthState.signedOut();
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
