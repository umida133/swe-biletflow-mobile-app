import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/account/presentation/account_screen.dart';
import 'package:biletflow/features/account/presentation/auth/register_screen.dart';
import 'package:biletflow/features/account/presentation/auth/verify_email_screen.dart';
import 'package:biletflow/features/account/presentation/notifications_providers.dart';
import 'package:biletflow/features/account/presentation/notifications_screen.dart';
import 'package:biletflow/features/account/presentation/support_case_screen.dart';
import 'package:biletflow/features/account/presentation/support_list_screen.dart';
import 'package:biletflow/features/auth/domain/app_user.dart';
import 'package:biletflow/features/auth/domain/auth_state.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

import '../../core/network/fake_http_adapter.dart';

class _SignedIn extends AuthController {
  @override
  AuthState build() => const AuthState.signedIn(
    AppUser(
      id: 'u1',
      email: 'a@b.kz',
      name: 'Ada Lovelace',
      roles: {AppRole.attendee, AppRole.organizer},
      emailVerified: false,
    ),
  );
}

Widget _app(Widget child, List<Override> overrides) => ProviderScope(
  overrides: overrides,
  child: MaterialApp(home: child),
);

Map<String, Object?> _case(String openedBy) => {
  'id': 'c1',
  'opened_by_user_id': openedBy,
  'requester_name': 'Grace Hopper',
  'requester_email': 'grace@x.kz',
  'event_title': 'Jazz Night',
  'kind': 'attendee',
  'category': 'refund',
  'subject': 'Refund please',
  'status': 'open',
  'created_at': '2026-11-25T12:00:00Z',
  'updated_at': '2026-11-25T12:00:00Z',
  'messages': <Object>[],
};

void main() {
  testWidgets('tapping a notification opens its app_link page', (tester) async {
    final adapter = FakeHttpAdapter(
      (o) => FakeHttpAdapter.json({
        'items': [
          {
            'id': 'n1',
            'type': 'event_cancelled',
            'payload': {
              'subject': 'Event cancelled',
              'app_link': 'biletflow://app/me/orders',
            },
            'read_at': '2026-11-25T12:00:00Z',
            'created_at': '2026-11-25T12:00:00Z',
          },
        ],
        'total': 1,
        'limit': 20,
        'offset': 0,
      }),
    );
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const NotificationsScreen()),
        GoRoute(
          path: '/home/orders',
          builder: (_, _) => const Text('orders page'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(fakeDio(adapter))],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Event cancelled'));
    await tester.pumpAndSettle();
    expect(find.text('orders page'), findsOneWidget);
  });

  for (final (openedBy, shown) in const [('u2', true), ('u1', false)]) {
    testWidgets(
      'support list and detail ${shown ? 'show' : 'hide'} the requester',
      (tester) async {
        final adapter = FakeHttpAdapter(
          (o) => FakeHttpAdapter.json(
            o.path == '/support/cases'
                ? {
                    'items': [_case(openedBy)],
                    'total': 1,
                    'limit': 20,
                    'offset': 0,
                  }
                : _case(openedBy),
          ),
        );
        for (final screen in const [
          SupportListScreen(),
          SupportCaseScreen(caseId: 'c1'),
        ]) {
          await tester.pumpWidget(
            ProviderScope(
              key: UniqueKey(),
              overrides: [
                authControllerProvider.overrideWith(_SignedIn.new),
                apiClientProvider.overrideWithValue(fakeDio(adapter)),
              ],
              child: MaterialApp(home: screen),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Jazz Night'), findsOneWidget);
          expect(
            find.text('Requester: Grace Hopper · grace@x.kz'),
            shown ? findsOneWidget : findsNothing,
          );
        }
      },
    );
  }

  testWidgets('notifications highlight unread and mark read on tap', (
    tester,
  ) async {
    final adapter = FakeHttpAdapter(
      (o) => o.method == 'POST'
          ? FakeHttpAdapter.json({}, statusCode: 204)
          : FakeHttpAdapter.json({
              'items': [
                {
                  'id': 'n1',
                  'type': 'order_confirmation',
                  'channel': 'in_app',
                  'payload': {'subject': 'Order confirmed'},
                  'read_at': null,
                  'sent_at': null,
                  'created_at': '2026-11-25T12:00:00Z',
                },
              ],
              'total': 1,
              'limit': 20,
              'offset': 0,
            }),
    );
    await tester.pumpWidget(
      _app(const NotificationsScreen(), [
        apiClientProvider.overrideWithValue(fakeDio(adapter)),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Order confirmed'), findsOneWidget);
    expect(find.text('Mark all read'), findsOneWidget);
    await tester.tap(find.text('Order confirmed'));
    await tester.pumpAndSettle();
    expect(
      adapter.requests.any((r) => r.path == '/me/notifications/n1/read'),
      isTrue,
    );
    expect(find.text('Mark all read'), findsNothing);
  });

  test('unreadNotificationsProvider is 0 when the request fails', () async {
    final adapter = FakeHttpAdapter(
      (o) => FakeHttpAdapter.json({
        'error': {'message': 'x'},
      }, statusCode: 500),
    );
    final container = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(fakeDio(adapter))],
    );
    addTearDown(container.dispose);
    expect(await container.read(unreadNotificationsProvider.future), 0);
  });

  testWidgets('account screen shows profile, roles and shortcuts', (
    tester,
  ) async {
    final adapter = FakeHttpAdapter(
      (o) => FakeHttpAdapter.json({
        'items': <Object>[],
        'total': 0,
        'limit': 20,
        'offset': 0,
      }),
    );
    await tester.pumpWidget(
      _app(const AccountScreen(), [
        authControllerProvider.overrideWith(_SignedIn.new),
        apiClientProvider.overrideWithValue(fakeDio(adapter)),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ada Lovelace'), findsWidgets);
    expect(find.text('Not verified'), findsOneWidget);
    expect(find.text('Organizer'), findsOneWidget);
    expect(find.text('My orders'), findsOneWidget);
    expect(find.text('Organizer profile'), findsOneWidget);
  });

  testWidgets('register validates the 8 character password rule', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const RegisterScreen(), const []));
    await tester.enterText(find.byType(TextFormField).at(0), 'Ada');
    await tester.enterText(find.byType(TextFormField).at(1), 'ada@x.kz');
    await tester.enterText(find.byType(TextFormField).at(2), 'short');
    await tester.tap(find.byType(GradientButton));
    await tester.pump();
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
  });

  testWidgets('verify email requires a token and prefills the given one', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const VerifyEmailScreen(token: 'abc'), const []),
    );
    expect(find.text('abc'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '');
    await tester.tap(find.text('Verify email').last);
    await tester.pump();
    expect(find.text('Enter the token from the email.'), findsOneWidget);
  });
}
