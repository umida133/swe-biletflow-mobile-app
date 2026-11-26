import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/features/organizer/data/organizer_events_repository.dart';
import 'package:biletflow/features/organizer/data/ticket_types_repository.dart';
import 'package:biletflow/features/organizer/domain/analytics_query.dart';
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
