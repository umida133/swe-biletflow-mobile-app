import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/app.dart';
import 'package:biletflow/core/router/app_router.dart';
import 'package:biletflow/features/attendee/data/catalog_repository.dart';
import 'package:biletflow/features/attendee/data/orders_repository.dart';
import 'package:biletflow/features/attendee/data/seating_repository.dart';
import 'package:biletflow/features/attendee/data/tickets_repository.dart';
import 'package:biletflow/core/storage/token_storage.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';

import '../test_env.dart';
import 'network/fake_http_adapter.dart';

void main() {
  setUp(loadTestEnv);

  Future<ProviderContainer> open(
    WidgetTester tester, {
    required bool signedIn,
  }) async {
    final storage = InMemoryTokenStorage();
    if (signedIn) await storage.writeAccessToken('demo:a%40b.kz');
    // Destination pages talk to a backend that answers 404 to everything.
    final dio = fakeDio(
      FakeHttpAdapter((_) => FakeHttpAdapter.json({}, statusCode: 404)),
    );
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(storage),
        catalogRepositoryProvider.overrideWithValue(CatalogRepository(dio)),
        ordersRepositoryProvider.overrideWithValue(OrdersRepository(dio)),
        ticketsRepositoryProvider.overrideWithValue(TicketsRepository(dio)),
        seatingRepositoryProvider.overrideWithValue(SeatingRepository(dio)),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const BiletFlowApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    return container;
  }

  /// Lets demo-mode timers finish so none outlives the test.
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  String where(ProviderContainer c) =>
      c.read(routerProvider).routeInformationProvider.value.uri.toString();

  testWidgets('a web link opens the matching in-app page when signed in', (
    tester,
  ) async {
    final c = await open(tester, signedIn: true);
    c.read(routerProvider).go('/events/abc?c=C1.token');
    await tester.pump(const Duration(milliseconds: 100));
    expect(where(c), '/home/events/abc?c=C1.token');
    await settle(tester);
  });

  testWidgets('an email link survives sign-in', (tester) async {
    final c = await open(tester, signedIn: false);
    expect(where(c), '/login');
    c.read(routerProvider).go('/orders/o1');
    await tester.pump(const Duration(milliseconds: 100));
    expect(where(c), '/login');

    // Demo sign-in waits on a timer: advance fake time instead of awaiting it.
    unawaited(
      c
          .read(authControllerProvider.notifier)
          .signIn(email: 'a@b.kz', password: 'secret'),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 100));
    expect(where(c), '/home/orders/o1');
    await settle(tester);
  });

  testWidgets('account recovery links open while signed out', (tester) async {
    final c = await open(tester, signedIn: false);
    c.read(routerProvider).go('/verify-email?token=abc');
    await tester.pump(const Duration(milliseconds: 100));
    expect(where(c), '/verify-email?token=abc');
    await settle(tester);
  });
}
