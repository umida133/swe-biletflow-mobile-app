import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/account/presentation/auth/forgot_password_screen.dart';
import 'package:biletflow/features/account/presentation/auth/register_screen.dart';
import 'package:biletflow/features/account/presentation/auth/reset_password_screen.dart';
import 'package:biletflow/features/account/presentation/auth/verify_email_screen.dart';
import 'package:biletflow/features/account/presentation/new_support_case_screen.dart';
import 'package:biletflow/features/account/presentation/notifications_screen.dart';
import 'package:biletflow/features/account/presentation/support_case_screen.dart';
import 'package:biletflow/features/account/presentation/support_list_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_disputes_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_events_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_orders_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_payments_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_promo_activity_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_reported_events_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_reports_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_settings_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_users_screen.dart';
import 'package:biletflow/features/attendee/domain/checkout_draft.dart';
import 'package:biletflow/features/attendee/presentation/checkout_screen.dart';
import 'package:biletflow/features/attendee/presentation/my_orders_screen.dart';
import 'package:biletflow/features/attendee/presentation/order_detail_screen.dart';
import 'package:biletflow/features/attendee/presentation/public_event_screen.dart';
import 'package:biletflow/features/attendee/presentation/ticket_detail_screen.dart';
import 'package:biletflow/features/auth/domain/auth_state.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/features/auth/presentation/login_screen.dart';
import 'package:biletflow/features/events/presentation/event_selection_screen.dart';
import 'package:biletflow/features/events/presentation/event_workspace.dart';
import 'package:biletflow/features/organizer/presentation/event_form_screen.dart';
import 'package:biletflow/features/organizer/presentation/organizer_event_screen.dart';
import 'package:biletflow/features/organizer/presentation/ticket_types_screen.dart';
import 'package:biletflow/features/organizer_ops/presentation/campaigns_screen.dart';
import 'package:biletflow/features/organizer_ops/presentation/event_attendees_screen.dart';
import 'package:biletflow/features/organizer_ops/presentation/event_orders_screen.dart';
import 'package:biletflow/features/organizer_ops/presentation/event_staff_screen.dart';
import 'package:biletflow/features/organizer_ops/presentation/event_timeline_screen.dart';
import 'package:biletflow/features/organizer_ops/presentation/organizer_profile_screen.dart';
import 'package:biletflow/features/organizer_ops/presentation/paid_sales_screen.dart';
import 'package:biletflow/features/shell/home_shell.dart';
import 'package:biletflow/shared/screens/route_error_screen.dart';
import 'package:biletflow/shared/screens/splash_screen.dart';

/// Screens a signed-out visitor may open (account creation and recovery).
const _publicPaths = {
  AppRoutes.login,
  AppRoutes.register,
  AppRoutes.forgotPassword,
  AppRoutes.resetPassword,
  AppRoutes.verifyEmail,
};

String _query(GoRouterState s) => s.uri.hasQuery ? '?${s.uri.query}' : '';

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

  GoRoute simple(String path, Widget Function(GoRouterState) build) =>
      GoRoute(path: path, builder: (context, state) => build(state));

  String id(GoRouterState s) => s.pathParameters['id'] ?? '';

  // A deep link opened before the user was signed in: shown after sign-in.
  String? pendingLink;

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshSignal,
    debugLogDiagnostics: kDebugMode,
    errorBuilder: (context, state) =>
        RouteErrorScreen(location: state.uri.toString()),
    redirect: (context, state) {
      final status = ref.read(authControllerProvider).status;
      final location = state.matchedLocation;

      switch (status) {
        // Still restoring the token: hold everyone on the splash screen, but
        // remember where a link wanted to go.
        case AuthStatus.unknown:
          if (location == AppRoutes.splash) return null;
          pendingLink ??= state.uri.toString();
          return AppRoutes.splash;

        // Signed out: only sign-in and account recovery are reachable.
        case AuthStatus.unauthenticated:
          if (_publicPaths.contains(location)) return null;
          if (location != AppRoutes.splash) {
            pendingLink ??= state.uri.toString();
          }
          return AppRoutes.login;

        // Signed in: bounce away from splash/sign-in, to the pending link if
        // there is one.
        case AuthStatus.authenticated:
          if (location == AppRoutes.login ||
              location == AppRoutes.splash ||
              location == AppRoutes.register) {
            final target = pendingLink ?? AppRoutes.home;
            pendingLink = null;
            return target;
          }
          return null;
      }
    },
    routes: <RouteBase>[
      simple(AppRoutes.splash, (_) => const SplashScreen()),
      simple(AppRoutes.login, (_) => const LoginScreen()),
      simple(AppRoutes.register, (_) => const RegisterScreen()),
      simple(AppRoutes.forgotPassword, (_) => const ForgotPasswordScreen()),
      simple(
        AppRoutes.resetPassword,
        (s) => ResetPasswordScreen(token: s.uri.queryParameters['token']),
      ),
      simple(
        AppRoutes.verifyEmail,
        (s) => VerifyEmailScreen(token: s.uri.queryParameters['token']),
      ),

      // Home: the tabbed shell. Every other page is nested under it, so a
      // page opened by URL or reload still has Home beneath it (Back works).
      // Demo mode is the door-staff flow only.
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => Env.useStubData
            ? const EventSelectionScreen()
            : HomeShell(initialTab: state.uri.queryParameters['tab']),
        routes: <RouteBase>[
          // Attendee.
          simple('orders', (_) => const MyOrdersScreen()),
          GoRoute(
            path: 'events/:id',
            builder: (context, state) => PublicEventScreen(
              eventId: id(state),
              campaignToken: state.uri.queryParameters['c'],
            ),
            routes: [
              GoRoute(
                path: 'checkout',
                builder: (context, state) => CheckoutScreen(
                  eventId: id(state),
                  draft: state.extra is CheckoutDraft
                      ? state.extra! as CheckoutDraft
                      : null,
                ),
              ),
            ],
          ),
          simple('tickets/:id', (s) => TicketDetailScreen(ticketId: id(s))),
          simple('orders/:id', (s) => OrderDetailScreen(orderId: id(s))),

          // Account, support, notifications.
          simple('notifications', (_) => const NotificationsScreen()),
          simple('support', (_) => const SupportListScreen()),
          simple(
            'support/new',
            (s) => NewSupportCaseScreen(
              eventId: s.uri.queryParameters['event'],
              orderId: s.uri.queryParameters['order'],
              ticketId: s.uri.queryParameters['ticket'],
              kind: s.uri.queryParameters['kind'],
              about: s.uri.queryParameters['about'],
            ),
          ),
          simple('support/:id', (s) => SupportCaseScreen(caseId: id(s))),

          // Door staff.
          simple(
            'checkin/:eventId',
            (s) => EventWorkspace(eventId: s.pathParameters['eventId'] ?? ''),
          ),

          // Organizer.
          simple('organizer/events/new', (_) => const EventFormScreen()),
          simple('organizer/profile', (_) => const OrganizerProfileScreen()),
          GoRoute(
            path: 'organizer/events/:id',
            builder: (context, state) =>
                OrganizerEventScreen(eventId: id(state)),
            routes: [
              GoRoute(
                path: 'edit',
                builder: (context, state) =>
                    EventFormScreen(eventId: id(state)),
              ),
              GoRoute(
                path: 'tickets',
                builder: (context, state) =>
                    TicketTypesScreen(eventId: id(state)),
              ),
              GoRoute(
                path: 'orders',
                builder: (context, state) =>
                    EventOrdersScreen(eventId: id(state)),
              ),
              GoRoute(
                path: 'attendees',
                builder: (context, state) =>
                    EventAttendeesScreen(eventId: id(state)),
              ),
              GoRoute(
                path: 'staff',
                builder: (context, state) =>
                    EventStaffScreen(eventId: id(state)),
              ),
              GoRoute(
                path: 'campaigns',
                builder: (context, state) =>
                    CampaignsScreen(eventId: id(state)),
              ),
              GoRoute(
                path: 'timeline',
                builder: (context, state) =>
                    EventTimelineScreen(eventId: id(state)),
              ),
              GoRoute(
                path: 'paid-sales',
                builder: (context, state) =>
                    PaidSalesScreen(eventId: id(state)),
              ),
            ],
          ),

          // Platform admin.
          simple('admin/users', (_) => const AdminUsersScreen()),
          simple('admin/events', (_) => const AdminEventsScreen()),
          simple('admin/orders', (_) => const AdminOrdersScreen()),
          simple('admin/payments', (_) => const AdminPaymentsScreen()),
          simple('admin/activations', (_) => const AdminActivationsScreen()),
          simple('admin/settings', (_) => const AdminSettingsScreen()),
          simple('admin/reports', (_) => const AdminReportsScreen()),
          simple(
            'admin/reported-events',
            (_) => const AdminReportedEventsScreen(),
          ),
          simple('admin/disputes', (_) => const AdminDisputesScreen()),
          simple(
            'admin/promo-activity',
            (_) => const AdminPromoActivityScreen(),
          ),
        ],
      ),
      // Web-style links (emails, campaign QR codes) open the matching page
      // inside the app, with Home underneath.
      GoRoute(
        path: '/events/:id',
        redirect: (context, state) =>
            '${AppRoutes.event(id(state))}${_query(state)}',
      ),
      GoRoute(
        path: '/orders/:id',
        redirect: (context, state) => AppRoutes.order(id(state)),
      ),
      GoRoute(
        path: '/tickets/:id',
        redirect: (context, state) => AppRoutes.ticket(id(state)),
      ),
      GoRoute(
        path: '/support/:id',
        redirect: (context, state) => AppRoutes.supportCase(id(state)),
      ),
      // Tab roots are aliases for the shell.
      for (final tab in [
        AppRoutes.discover,
        AppRoutes.tickets,
        AppRoutes.account,
        AppRoutes.organizer,
        AppRoutes.admin,
      ])
        GoRoute(
          path: tab,
          redirect: (context, state) =>
              '${AppRoutes.home}?tab=${tab.substring(1)}',
        ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
