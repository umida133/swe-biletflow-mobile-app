import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/features/attendees/data/attendee_repository.dart';
import 'package:biletflow/features/attendees/domain/attendee.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';

/// Shortest query worth sending; one letter matches almost everyone.
const int minAttendeeQueryLength = 2;

/// Search results for the manual attendee lookup, scoped to the selected
/// event.
///
/// Data is an empty list until a query of at least
/// [minAttendeeQueryLength] characters has been searched.
class AttendeeSearchController extends Notifier<AsyncValue<List<Attendee>>> {
  /// Bumped on every search so a slow response for an old query can never
  /// overwrite the results for what the user has typed since.
  int _generation = 0;

  @override
  AsyncValue<List<Attendee>> build() {
    ref.watch(selectedEventProvider);
    return const AsyncValue<List<Attendee>>.data(<Attendee>[]);
  }

  Future<void> search(String rawQuery) async {
    final query = rawQuery.trim();
    final eventId = ref.read(selectedEventProvider)?.id;
    final generation = ++_generation;

    if (eventId == null || query.length < minAttendeeQueryLength) {
      state = const AsyncValue<List<Attendee>>.data(<Attendee>[]);
      return;
    }

    state = const AsyncValue<List<Attendee>>.loading();
    final result = await AsyncValue.guard(
      () => ref
          .read(attendeeRepositoryProvider)
          .search(eventId: eventId, query: query),
    );
    if (generation == _generation) {
      state = result;
    }
  }
}

final attendeeSearchControllerProvider =
    NotifierProvider<AttendeeSearchController, AsyncValue<List<Attendee>>>(
      AttendeeSearchController.new,
    );
