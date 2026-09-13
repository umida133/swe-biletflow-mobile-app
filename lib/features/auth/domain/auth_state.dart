import 'package:flutter/foundation.dart';

import 'package:biletflow/features/auth/domain/app_user.dart';

/// Coarse session state. The router keys its redirects off this.
enum AuthStatus {
  /// Still restoring a persisted token -- show the splash, redirect nowhere.
  unknown,
  unauthenticated,
  authenticated,
}

@immutable
class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.errorMessage,
    this.isSubmitting = false,
  });

  const AuthState.unknown() : this(status: AuthStatus.unknown);

  const AuthState.signedOut({String? errorMessage})
    : this(status: AuthStatus.unauthenticated, errorMessage: errorMessage);

  const AuthState.signedIn(AppUser user)
    : this(status: AuthStatus.authenticated, user: user);

  final AuthStatus status;
  final AppUser? user;
  final String? errorMessage;
  final bool isSubmitting;

  bool get isAuthenticated => status == AuthStatus.authenticated;

  AuthState copyWith({
    AuthStatus? status,
    AppUser? user,
    String? errorMessage,
    bool? isSubmitting,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isSubmitting: isSubmitting ?? this.isSubmitting,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthState &&
          other.status == status &&
          other.user == user &&
          other.errorMessage == errorMessage &&
          other.isSubmitting == isSubmitting;

  @override
  int get hashCode => Object.hash(status, user, errorMessage, isSubmitting);
}
