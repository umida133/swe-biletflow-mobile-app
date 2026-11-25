import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/features/organizer/data/organizer_events_repository.dart';
import 'package:biletflow/features/organizer/data/ticket_types_repository.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';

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

final eventAnalyticsProvider = FutureProvider.autoDispose
    .family<EventAnalytics, String>(
      (ref, id) => ref.watch(organizerEventsRepositoryProvider).analytics(id),
    );

final ticketTypesProvider = FutureProvider.autoDispose
    .family<List<OrganizerTicketType>, String>(
      (ref, id) => ref.watch(ticketTypesRepositoryProvider).list(id),
    );
