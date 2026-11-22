import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/app.dart';
import 'package:biletflow/core/router/app_router.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/core/storage/token_storage.dart';
import 'package:biletflow/features/attendees/presentation/attendee_search_screen.dart';
import 'package:biletflow/features/events/domain/event.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';
import 'package:biletflow/features/scanner/data/ticket_repository.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';
import 'package:biletflow/features/scanner/presentation/scanner_controller.dart';
import 'package:biletflow/features/scanner/presentation/scanner_screen.dart';

import '../../test_env.dart';

void main() {
  setUp(loadTestEnv);

  testWidgets('picking an attendee checks in their ticket and returns to '
      'the scanner', (tester) async {
    final container = ProviderContainer(
      overrides: [
        ticketRepositoryProvider.overrideWithValue(
          _AdmittingTicketRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(selectedEventProvider.notifier)
        .select(
          Event(
            id: 'evt-001',
            name: 'Autumn Indie Night',
            venue: 'Hall A',
            startsAt: DateTime(2026, 9, 13, 20),
            ticketsIssued: 100,
            ticketsCheckedIn: 0,
          ),
        );

    final router = GoRouter(
      initialLocation: AppRoutes.attendeeSearchFor('evt-001'),
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.scannerFor('evt-001'),
          builder: (context, state) => const Text('scanner'),
        ),
        GoRoute(
          path: AppRoutes.attendeeSearchFor('evt-001'),
          builder: (context, state) =>
              const AttendeeSearchScreen(eventId: 'evt-001'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    expect(find.textContaining('Type at least'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'madina');
    await tester.pump(); // search starts
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300)); // stub delay
    expect(find.text('Madina Serikova'), findsOneWidget);

    await tester.tap(find.text('Madina Serikova'));
    await tester.pumpAndSettle();

    expect(find.text('scanner'), findsOneWidget);
    final state = container.read(scannerControllerProvider);
    expect(state, isA<ScanVerifying>());
    expect((state as ScanVerifying).code, 'TCK-1005');

    // Let verification finish so no timer outlives the test.
    await tester.pump(const Duration(milliseconds: 450));
    expect(
      (container.read(
        scannerControllerProvider,
      ) as ScanCompleted).result.outcome,
      ScanOutcome.admitted,
    );
  });

  testWidgets('the search route does not keep the scanner and camera mounted', (
    tester,
  ) async {
    final storage = InMemoryTokenStorage();
    await storage.writeAccessToken('persisted-token');
    final container = ProviderContainer(
      overrides: [tokenStorageProvider.overrideWithValue(storage)],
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

    container.read(routerProvider).go(AppRoutes.attendeeSearchFor('evt-001'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(AttendeeSearchScreen), findsOneWidget);
    expect(find.byType(ScannerScreen, skipOffstage: false), findsNothing);
  });
}

class _AdmittingTicketRepository implements TicketRepository {
  @override
  Future<ScanResult> verify({
    required String eventId,
    required String code,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    return ScanResult(
      code: code,
      outcome: ScanOutcome.admitted,
      message: 'Admitted.',
    );
  }
}
