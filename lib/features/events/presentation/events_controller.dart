import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/features/events/data/event_repository.dart';
import 'package:biletflow/features/events/domain/event.dart';

/// Loads the list of events this staff member can scan for.
class EventsController extends AsyncNotifier<List<Event>> {
  @override
  Future<List<Event>> build() {
    return ref.read(eventRepositoryProvider).fetchAssignedEvents();
  }

  Future<void> refresh() async {
    state = const AsyncValue<List<Event>>.loading();
    state = await AsyncValue.guard(
      () => ref.read(eventRepositoryProvider).fetchAssignedEvents(),
    );
  }
}

final eventsControllerProvider =
    AsyncNotifierProvider<EventsController, List<Event>>(EventsController.new);

/// The event the scanner is currently pointed at.
///
/// Null until the user picks one on the Event Selection screen; the scanner
/// route also carries the id in its path so the screen is deep-linkable.
class SelectedEventController extends Notifier<Event?> {
  @override
  Event? build() => null;

  void select(Event event) => state = event;

  void clear() => state = null;
}

final selectedEventProvider = NotifierProvider<SelectedEventController, Event?>(
  SelectedEventController.new,
);
