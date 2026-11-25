import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/logging/app_logger.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/storage/token_storage.dart';
import 'package:biletflow/features/auth/data/auth_repository.dart';
import 'package:biletflow/features/auth/domain/app_user.dart';
import 'package:biletflow/features/auth/domain/auth_state.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/check_in/data/demo_admission_store.dart';
import 'package:biletflow/features/check_in/data/door_repository.dart';
import 'package:biletflow/features/scanner/presentation/scanner_controller.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';

const _logger = AppLogger('auth');

/// Owns the session. Everything that needs to know whether someone is signed
/// in -- including the router's redirect -- reads this provider.
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    // The refresh token stopped working: the session is over.
    ref.listen<int>(sessionExpiredProvider, (_, _) => _expire());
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
      _applyLocale(user);
    } on ApiException catch (error) {
      _logger.warn('Session restore failed: ${error.message}');
      // Only a rejected token ends the session. With no signal (or a server
      // error) the tokens stay, so the next launch can still restore them.
      if (error.isUnauthorized) {
        try {
          await storage.clear();
        } on Object {
          /* Recovery can still show sign-in if storage is unavailable. */
        }
      }
      if (!ref.mounted) return;
      state = error.isUnauthorized
          ? const AuthState.signedOut()
          : AuthState.signedOut(errorMessage: error.message);
    } on Object {
      if (!ref.mounted) return;
      state = const AuthState.signedOut(
        errorMessage: 'Unable to restore the session. Please sign in again.',
      );
    }
  }

  Future<void> _expire() async {
    if (!ref.mounted || !state.isAuthenticated) return;
    try {
      await ref.read(tokenStorageProvider).clear();
    } on Object {
      /* Signing out in memory is enough if storage fails. */
    }
    if (!ref.mounted) return;
    ref.read(selectedEventProvider.notifier).clear();
    ref.invalidate(admissionStoreProvider);
    ref.invalidate(scannerControllerProvider);
    ref.invalidate(doorRefreshProvider);
    state = const AuthState.signedOut(
      errorMessage: 'Your session expired. Please sign in again.',
    );
  }

  /// Uses the language saved on the account (ru / kk / en).
  void _applyLocale(AppUser user) {
    if (const {'en', 'ru', 'kk'}.contains(user.locale)) {
      ref.read(localeProvider.notifier).set(user.locale);
    }
  }

  /// Re-reads the profile after the user edits it.
  void updateUser(AppUser user) {
    if (state.isAuthenticated) state = AuthState.signedIn(user);
  }

  Future<void> signIn({required String email, required String password}) async {
    if (state.isSubmitting) {
      return;
    }
    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      // Never let a leftover token from an earlier session leak into sign-in.
      await ref.read(tokenStorageProvider).clear();
      final session = await ref
          .read(authRepositoryProvider)
          .signIn(email: email.trim(), password: password);
      if (!ref.mounted) return;
      final storage = ref.read(tokenStorageProvider);
      await storage.writeAccessToken(session.accessToken);
      final refresh = session.refreshToken;
      if (refresh != null) await storage.writeRefreshToken(refresh);
      if (!ref.mounted) return;
      state = AuthState.signedIn(session.user);
      _applyLocale(session.user);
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
      final storage = ref.read(tokenStorageProvider);
      final refresh = await storage.readRefreshToken();
      try {
        await ref.read(authRepositoryProvider).signOut(refreshToken: refresh);
      } on ApiException {
        /* Revoking server-side is best effort; local sign-out still happens. */
      }
      await storage.clear();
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
