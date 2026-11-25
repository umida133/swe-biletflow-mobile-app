import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/app.dart';
import 'package:biletflow/core/storage/token_storage.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

import '../test_env.dart';

/// Walks the whole skeleton: splash -> login -> event selection, and proves
/// the router's redirect guard is what does the navigating.
void main() {
  setUp(loadTestEnv);

  Future<void> pumpApp(WidgetTester tester, TokenStorage storage) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [tokenStorageProvider.overrideWithValue(storage)],
        child: const BiletFlowApp(),
      ),
    );
  }

  testWidgets('signed-out start lands on login via the splash', (tester) async {
    await pumpApp(tester, InMemoryTokenStorage());

    // Auth status is still `unknown`, so the guard parks us on the splash.
    expect(find.text('BiletFlow'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.widgetWithText(AppBar, 'Sign in'), findsOneWidget);
  });

  testWidgets('signing in redirects to event selection and loads events', (
    tester,
  ) async {
    await pumpApp(tester, InMemoryTokenStorage());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'staff@biletflow.test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'secret',
    );
    await tester.ensureVisible(find.widgetWithText(GradientButton, 'Sign in'));
    await tester.tap(find.widgetWithText(GradientButton, 'Sign in'));

    await tester.pump(); // submit starts
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700)); // stub auth delay
    await tester.pump(); // router redirect

    expect(find.widgetWithText(AppBar, 'Select event'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600)); // events load
    expect(find.text('Autumn Indie Night'), findsOneWidget);
    expect(find.text('Signed in as staff@biletflow.test'), findsOneWidget);
  });

  testWidgets('a persisted token skips login entirely', (tester) async {
    final storage = InMemoryTokenStorage();
    await storage.writeAccessToken('persisted-token');

    await pumpApp(tester, storage);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.widgetWithText(AppBar, 'Select event'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Sign in'), findsNothing);

    // Let the event list finish loading so no timer outlives the test.
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('signing out sends the user back to login', (tester) async {
    final storage = InMemoryTokenStorage();
    await storage.writeAccessToken('persisted-token');

    await pumpApp(tester, storage);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.byTooltip('Sign out'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();

    expect(find.widgetWithText(AppBar, 'Sign in'), findsOneWidget);
  });
}
