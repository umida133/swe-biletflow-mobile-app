import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/attendees/presentation/attendee_search_screen.dart';
import 'package:biletflow/features/auth/domain/auth_state.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/features/events/presentation/event_selection_screen.dart';
import 'package:biletflow/features/auth/presentation/login_screen.dart';
import 'package:biletflow/features/events/presentation/event_workspace.dart';
import 'package:biletflow/shared/screens/route_error_screen.dart';
import 'package:biletflow/shared/screens/splash_screen.dart';

/// The app's single [GoRouter].
///
/// Auth is enforced here rather than in each screen: [redirect] is the only
/// place that decides who may see what, and it re-runs whenever
/// [AuthStatus] changes via [refreshListenable].
final routerProvider = Provider<GoRouter>((ref) {
  // GoRouter wants a Listenable; bridge Riverpod's auth status onto one.
  final refreshSignal = ValueNotifier<AuthStatus>(AuthStatus.unknown);
  ref.listen<AuthStatus>(
    authControllerProvider.select((state) => state.status),
    (previous, next) => refreshSignal.value = next,
    fireImmediately: true,
  );
  ref.onDispose(refreshSignal.dispose);

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshSignal,
    debugLogDiagnostics: kDebugMode,
    errorBuilder: (context, state) =>
        RouteErrorScreen(location: state.uri.toString()),
    redirect: (context, state) {
      final status = ref.read(authControllerProvider).status;
      final location = state.matchedLocation;

      return switch (status) {
        // Still restoring the token: hold everyone on the splash screen.
        AuthStatus.unknown =>
          location == AppRoutes.splash ? null : AppRoutes.splash,

        // Signed out: the login screen is the only reachable route.
        AuthStatus.unauthenticated =>
          location == AppRoutes.login ? null : AppRoutes.login,

        // Signed in: bounce away from splash/login, otherwise allow.
        AuthStatus.authenticated =>
          location == AppRoutes.login || location == AppRoutes.splash
              ? AppRoutes.events
              : null,
      };
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.splash,
        name: AppRoutes.splashName,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: AppRoutes.loginName,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.events,
        name: AppRoutes.eventsName,
        builder: (context, state) => const EventSelectionScreen(),
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.scannerPath,
            name: AppRoutes.scannerName,
            builder: (context, state) =>
                EventWorkspace(eventId: state.pathParameters['eventId'] ?? ''),
          ),
          GoRoute(
            path: AppRoutes.attendeeSearchPath,
            name: AppRoutes.attendeeSearchName,
            builder: (context, state) => AttendeeSearchScreen(
              eventId: state.pathParameters['eventId'] ?? '',
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/attendee-search',
        name: 'attendee-search',
        redirect: (_, _) => AppRoutes.events,
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
