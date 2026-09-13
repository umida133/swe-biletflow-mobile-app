import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/events/domain/event.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';

import '../../test_env.dart';

void main() {
  setUp(loadTestEnv);

  test('loads the assigned events', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(eventsControllerProvider).isLoading, isTrue);

    final events = await container.read(eventsControllerProvider.future);

    expect(events, isNotEmpty);
    expect(events.first.name, 'Autumn Indie Night');
  });

  test('selection starts empty and round-trips an event', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(selectedEventProvider), isNull);

    final event = Event(
      id: 'evt-001',
      name: 'Autumn Indie Night',
      venue: 'Hall A',
      startsAt: DateTime(2026, 9, 13, 20),
      ticketsIssued: 100,
      ticketsCheckedIn: 0,
    );
    container.read(selectedEventProvider.notifier).select(event);
    expect(container.read(selectedEventProvider)?.id, 'evt-001');

    container.read(selectedEventProvider.notifier).clear();
    expect(container.read(selectedEventProvider), isNull);
  });
}
