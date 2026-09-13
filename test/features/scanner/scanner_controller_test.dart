import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/events/domain/event.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';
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

  test('ignores submissions when no event is selected', () async {
    final container = makeContainer(withSelectedEvent: false);

    await container.read(scannerControllerProvider.notifier).submit('TCK-1001');

    expect(container.read(scannerControllerProvider), isA<ScanIdle>());
  });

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
}
