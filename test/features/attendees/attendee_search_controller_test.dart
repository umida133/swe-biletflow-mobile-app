import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/attendees/data/attendee_repository.dart';
import 'package:biletflow/features/attendees/domain/attendee.dart';
import 'package:biletflow/features/attendees/presentation/attendee_search_controller.dart';
import 'package:biletflow/features/events/domain/event.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';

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

  ProviderContainer makeContainer({
    bool withSelectedEvent = true,
    List<Override> overrides = const <Override>[],
  }) {
    final container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
    if (withSelectedEvent) {
      container.read(selectedEventProvider.notifier).select(event);
    }
    return container;
  }

  List<String> names(ProviderContainer container) => container
      .read(attendeeSearchControllerProvider)
      .requireValue
      .map((a) => a.name)
      .toList();

  test('starts with no results', () {
    final container = makeContainer();
    expect(names(container), isEmpty);
  });

  test('finds attendees by name, ignoring case', () async {
    final container = makeContainer();

    await container
        .read(attendeeSearchControllerProvider.notifier)
        .search('timur');

    expect(names(container), <String>['Timur Bekov']);
  });

  test('finds attendees by ticket code', () async {
    final container = makeContainer();

    await container
        .read(attendeeSearchControllerProvider.notifier)
        .search('1005');

    expect(names(container), <String>['Madina Serikova']);
  });

  test('does not search queries shorter than the minimum', () async {
    final container = makeContainer();

    await container.read(attendeeSearchControllerProvider.notifier).search('a');

    expect(container.read(attendeeSearchControllerProvider).isLoading, isFalse);
    expect(names(container), isEmpty);
  });

  test('ignores searches when no event is selected', () async {
    final container = makeContainer(withSelectedEvent: false);

    await container
        .read(attendeeSearchControllerProvider.notifier)
        .search('timur');

    expect(names(container), isEmpty);
  });

  test('a slow older search never overwrites a newer one', () async {
    final repository = _ControlledAttendeeRepository();
    final container = makeContainer(
      overrides: <Override>[
        attendeeRepositoryProvider.overrideWithValue(repository),
      ],
    );
    final controller = container.read(
      attendeeSearchControllerProvider.notifier,
    );

    final older = controller.search('ti');
    final newer = controller.search('tim');

    repository.complete('tim', const <Attendee>[_timur]);
    await newer;
    repository.complete('ti', const <Attendee>[_timur, _dina]);
    await older;

    expect(names(container), <String>['Timur Bekov']);
  });
}

const _timur = Attendee(
  ticketCode: 'TCK-1002',
  name: 'Timur Bekov',
  ticketType: 'VIP',
);
const _dina = Attendee(
  ticketCode: 'TCK-2001',
  name: 'Dina Timurovna',
  ticketType: 'VIP',
);

/// Lets a test decide when, and in which order, each search answers.
class _ControlledAttendeeRepository implements AttendeeRepository {
  final Map<String, Completer<List<Attendee>>> _pending =
      <String, Completer<List<Attendee>>>{};

  @override
  bool get useStubData => false;

  @override
  Future<List<Attendee>> search({
    required String eventId,
    required String query,
  }) {
    return (_pending[query] = Completer<List<Attendee>>()).future;
  }

  void complete(String query, List<Attendee> attendees) =>
      _pending[query]!.complete(attendees);
}
