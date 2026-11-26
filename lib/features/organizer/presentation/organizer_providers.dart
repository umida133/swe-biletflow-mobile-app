import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:biletflow/features/organizer/data/organizer_events_repository.dart';
import 'package:biletflow/features/organizer/data/ticket_types_repository.dart';
import 'package:biletflow/features/organizer/data/venues_repository.dart';
import 'package:biletflow/features/organizer/domain/analytics_query.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';
import 'package:biletflow/features/organizer/domain/venue_models.dart';

final organizerSummaryProvider = FutureProvider.autoDispose<OrganizerSummary>(
  (ref) => ref.watch(organizerEventsRepositoryProvider).summary(),
);

final organizerHasProfileProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(organizerEventsRepositoryProvider).hasProfile(),
);

final organizerEventProvider = FutureProvider.autoDispose
    .family<OrganizerEvent, String>(
      (ref, id) => ref.watch(organizerEventsRepositoryProvider).get(id),
    );

/// Keyed by event id and filters; invalidate the family to refresh all.
final eventAnalyticsProvider = FutureProvider.autoDispose
    .family<EventAnalytics, (String, AnalyticsQuery)>(
      (ref, key) => ref
          .watch(organizerEventsRepositoryProvider)
          .analytics(key.$1, query: key.$2),
    );

final ticketTypesProvider = FutureProvider.autoDispose
    .family<List<OrganizerTicketType>, String>(
      (ref, id) => ref.watch(ticketTypesRepositoryProvider).list(id),
    );

final venueProvider = FutureProvider.autoDispose.family<VenueDetail, String>(
  (ref, id) => ref.watch(venuesRepositoryProvider).get(id),
);

/// Lets the user choose a picture; null when they back out. Bytes only, so it
/// works on the web too.
final coverPickerProvider = Provider<Future<Uint8List?> Function()>(
  (ref) => () async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    return file == null ? null : await file.readAsBytes();
  },
);
