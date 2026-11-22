import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/events/domain/event.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';
import 'package:biletflow/features/scanner/data/ticket_repository.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';
import 'package:biletflow/features/scanner/presentation/scanner_controller.dart';

import '../../test_env.dart';

void main() {
  setUp(loadTestEnv);

  final event = Event(
    id: 'evt-001',
    name: 'Autumn Indie Night',
    venue: 'Hall A',
    startsAt: DateTime(2026, 9, 13, 20),
    ticketsIssued: 100,
    ticketsCheckedIn: 0,
  );

  ProviderContainer makeContainer({bool withSelectedEvent = true}) {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    if (withSelectedEvent) {
      container.read(selectedEventProvider.notifier).select(event);
    }
    return container;
  }

  test('starts idle', () {
    final container = makeContainer();
    expect(container.read(scannerControllerProvider), isA<ScanIdle>());
  });

  test('admits a well-formed code', () async {
    final container = makeContainer();

    await container.read(scannerControllerProvider.notifier).submit('TCK-1001');

    final state = container.read(scannerControllerProvider);
    expect(state, isA<ScanCompleted>());
    expect((state as ScanCompleted).result.outcome, ScanOutcome.admitted);
    expect(state.result.outcome.allowsEntry, isTrue);
  });

  test('flags an already-used ticket', () async {
    final container = makeContainer();

    await container.read(scannerControllerProvider.notifier).submit('TCK-USED');

    final state = container.read(scannerControllerProvider) as ScanCompleted;
    expect(state.result.outcome, ScanOutcome.alreadyUsed);
    expect(state.result.outcome.allowsEntry, isFalse);
  });

  test('rejects a code that is too short', () async {
    final container = makeContainer();

    await container.read(scannerControllerProvider.notifier).submit('ABC');

    final state = container.read(scannerControllerProvider) as ScanCompleted;
    expect(state.result.outcome, ScanOutcome.invalid);
  });

  test('ignores a repeat detection of the same code', () async {
    final container = makeContainer();
    final controller = container.read(scannerControllerProvider.notifier);

    await controller.submit('TCK-1001');
    await controller.submit('TCK-USED'); // different code, is processed
    await controller.submit('TCK-1001'); // duplicate, must be ignored

    final state = container.read(scannerControllerProvider) as ScanCompleted;
    expect(state.result.code, 'TCK-USED');
  });

  test('force re-verifies a code already seen this session', () async {
    final container = makeContainer();
    final controller = container.read(scannerControllerProvider.notifier);

    await controller.submit('TCK-1001');
    controller.reset();
    await controller.submit('TCK-1001', force: true);

    final state = container.read(scannerControllerProvider) as ScanCompleted;
    expect(state.result.code, 'TCK-1001');
  });

  test('a failed check does not block retrying the same code', () async {
    final repository = _FlakyTicketRepository();
    final container = ProviderContainer(
      overrides: [ticketRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    container.read(selectedEventProvider.notifier).select(event);
    final controller = container.read(scannerControllerProvider.notifier);

    await controller.submit('TCK-1001');
    var state = container.read(scannerControllerProvider) as ScanCompleted;
    expect(state.result.outcome, ScanOutcome.failed);

    // Same code re-detected by the camera (no force) once the network is back.
    await controller.submit('TCK-1001');
    state = container.read(scannerControllerProvider) as ScanCompleted;
    expect(state.result.outcome, ScanOutcome.admitted);
    expect(repository.calls, 2);
  });

  test('ignores submissions when no event is selected', () async {
    final container = makeContainer(withSelectedEvent: false);

    await container.read(scannerControllerProvider.notifier).submit('TCK-1001');

    expect(container.read(scannerControllerProvider), isA<ScanIdle>());
  });

  test(
    'late response cannot overwrite a session after switching away and back',
    () async {
      final repository = _DeferredTicketRepository();
      final container = ProviderContainer(
        overrides: [ticketRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      final selection = container.read(selectedEventProvider.notifier);
      selection.select(event);
      final controller = container.read(scannerControllerProvider.notifier);
      final pending = controller.submit('BF-1001');
      selection.clear();
      expect(container.read(scannerControllerProvider), isA<ScanIdle>());
      selection.select(event);
      expect(container.read(scannerControllerProvider), isA<ScanIdle>());
      repository.result.complete(
        const ScanResult(
          code: 'BF-1001',
          outcome: ScanOutcome.admitted,
          message: 'Admitted',
        ),
      );
      await pending;
      expect(container.read(scannerControllerProvider), isA<ScanIdle>());
    },
  );

  test('switching events clears the scan history', () async {
    final container = makeContainer();
    final otherEvent = Event(
      id: 'evt-002',
      name: 'Tech Summit',
      venue: 'Main Auditorium',
      startsAt: DateTime(2026, 9, 14, 9),
      ticketsIssued: 10,
      ticketsCheckedIn: 0,
    );

    await container.read(scannerControllerProvider.notifier).submit('TCK-1001');
    container.read(selectedEventProvider.notifier).select(otherEvent);

    // Rebuilding for the new event resets state and forgets the seen code.
    expect(container.read(scannerControllerProvider), isA<ScanIdle>());

    await container.read(scannerControllerProvider.notifier).submit('TCK-1001');
    final state = container.read(scannerControllerProvider) as ScanCompleted;
    expect(state.result.code, 'TCK-1001');
  });

  test(
    'a check that never reached the backend reports no connection',
    () async {
      final container = ProviderContainer(
        overrides: [
          ticketRepositoryProvider.overrideWithValue(
            _OfflineTicketRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(selectedEventProvider.notifier).select(event);

      await container
          .read(scannerControllerProvider.notifier)
          .submit('TCK-1001');

      final state = container.read(scannerControllerProvider) as ScanCompleted;
      expect(state.result.outcome, ScanOutcome.offline);
      expect(state.result.outcome.allowsEntry, isFalse);
      expect(state.result.message, startsWith('No internet connection'));
    },
  );
}

class _OfflineTicketRepository implements TicketRepository {
  @override
  Future<ScanResult> verify({
    required String eventId,
    required String code,
  }) async {
    throw const ApiException('Could not reach BiletFlow.', isOffline: true);
  }
}

class _DeferredTicketRepository implements TicketRepository {
  final result = Completer<ScanResult>();
  @override
  Future<ScanResult> verify({required String eventId, required String code}) =>
      result.future;
}

class _FlakyTicketRepository implements TicketRepository {
  int calls = 0;

  @override
  Future<ScanResult> verify({
    required String eventId,
    required String code,
  }) async {
    calls++;
    if (calls == 1) {
      throw const ApiException('Could not reach BiletFlow.');
    }
    return ScanResult(
      code: code,
      outcome: ScanOutcome.admitted,
      message: 'Admitted.',
    );
  }
}
