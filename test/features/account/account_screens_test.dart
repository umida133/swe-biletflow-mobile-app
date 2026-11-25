import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/account/presentation/account_screen.dart';
import 'package:biletflow/features/account/presentation/auth/register_screen.dart';
import 'package:biletflow/features/account/presentation/auth/verify_email_screen.dart';
import 'package:biletflow/features/account/presentation/notifications_providers.dart';
import 'package:biletflow/features/account/presentation/notifications_screen.dart';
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

void main() {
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
