import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/storage/token_storage.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/features/events/domain/event.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';

import '../../test_env.dart';

void main() {
  setUp(loadTestEnv);

  test('loads the assigned events', () async {
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'staff@biletflow.test', password: 'secret');

    final events = await container.read(eventsControllerProvider.future);

    expect(events, isNotEmpty);
    expect(events.first.name, 'Autumn Indie Night');
  });

  test('nobody signed in means no events', () async {
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
      ],
    );
    addTearDown(container.dispose);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(await container.read(eventsControllerProvider.future), isEmpty);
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
