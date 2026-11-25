import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/features/check_in/data/demo_admission_store.dart';
import 'package:biletflow/features/check_in/domain/admission_ticket.dart';

/// Door-staff numbers for one event.
class DoorStats {
  const DoorStats({
    required this.issued,
    required this.checkedIn,
    this.byType = const [],
  });

  factory DoorStats.fromJson(Map<String, dynamic> json) => DoorStats(
    issued: json['issued'] as int? ?? 0,
    checkedIn: json['checked_in'] as int? ?? 0,
    byType: [
      for (final t in (json['by_ticket_type'] as List<dynamic>? ?? const []))
        DoorTypeStats(
          name: (t as Map<String, dynamic>)['name'] as String? ?? '',
          issued: t['issued'] as int? ?? 0,
          checkedIn: t['checked_in'] as int? ?? 0,
        ),
    ],
  );

  final int issued;
  final int checkedIn;
  final List<DoorTypeStats> byType;

  int get remaining => issued - checkedIn;
  int get percent => issued == 0 ? 0 : (checkedIn / issued * 100).round();
}

class DoorTypeStats {
  const DoorTypeStats({
    required this.name,
    required this.issued,
    required this.checkedIn,
  });

  final String name;
  final int issued;
  final int checkedIn;
}

/// Live door data from the backend: attendee list, totals, undo.
class LiveDoorRepository {
  const LiveDoorRepository(this._dio);

  final Dio _dio;

  static AdmissionTicket _ticket(String eventId, Map<String, dynamic> row) {
    final seat = [
      for (final part in [row['section'], row['row_label'], row['seat_number']])
        if (part is String && part.isNotEmpty) part,
    ].join(' / ');
    final status = row['ticket_status'] as String? ?? 'valid';
    final checkedAt = row['checked_in_at'] as String?;
    return AdmissionTicket(
      id: row['ticket_id'] as String,
      eventId: eventId,
      code: row['ticket_code'] as String?,
      name: row['attendee_name'] as String? ?? '',
      email: row['attendee_email'] as String? ?? '',
      type: row['ticket_type_name'] as String? ?? '',
      seat: seat.isEmpty ? null : seat,
      status: switch (status) {
        'cancelled' => AdmissionStatus.cancelled,
        'refunded' => AdmissionStatus.refunded,
        _ => AdmissionStatus.valid,
      },
      checkedInAt: checkedAt == null ? null : DateTime.parse(checkedAt),
    );
  }

  /// `GET /events/{id}/attendees`, every page (the door list is searched
  /// locally, so it needs the whole set).
  Future<List<AdmissionTicket>> attendees(String eventId) async {
    final all = <AdmissionTicket>[];
    var offset = 0;
    while (true) {
      final page = await _dio.getPage(
        '/events/$eventId/attendees',
        (json) => _ticket(eventId, json),
        query: {'limit': 100, 'offset': offset},
      );
      all.addAll(page.items);
      if (!page.hasMore || page.items.isEmpty) return all;
      offset += page.items.length;
    }
  }

  /// `GET /events/{id}/checkin-stats`.
  Future<DoorStats> stats(String eventId) async =>
      DoorStats.fromJson(await _dio.getMap('/events/$eventId/checkin-stats'));

  /// `POST /checkin/{ticket_id}/reverse`.
  Future<void> reverse(String ticketId) =>
      _dio.postVoid('/checkin/$ticketId/reverse');
}

final liveDoorRepositoryProvider = Provider<LiveDoorRepository>(
  (ref) => LiveDoorRepository(ref.watch(apiClientProvider)),
);

/// Bumped after every check-in or undo so lists and totals reload.
class DoorRefresh extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final doorRefreshProvider = NotifierProvider<DoorRefresh, int>(DoorRefresh.new);

final _liveAttendeesProvider = FutureProvider.autoDispose
    .family<List<AdmissionTicket>, String>((ref, eventId) {
      ref.watch(doorRefreshProvider);
      return ref.watch(liveDoorRepositoryProvider).attendees(eventId);
    });

final _liveStatsProvider = FutureProvider.autoDispose.family<DoorStats, String>((
  ref,
  eventId,
) {
  ref.watch(doorRefreshProvider);
  // Totals stay fresh while the event screen is open (other devices scan too).
  final timer = Timer(const Duration(seconds: 20), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return ref.watch(liveDoorRepositoryProvider).stats(eventId);
});

/// Everyone holding a ticket for [eventId], from the demo store or the API.
final admissionTicketsProvider = Provider.autoDispose
    .family<AsyncValue<List<AdmissionTicket>>, String>((ref, eventId) {
      if (Env.useStubData) {
        final data = ref.watch(admissionStoreProvider);
        return AsyncData(
          data.tickets.where((t) => t.eventId == eventId).toList(),
        );
      }
      return ref.watch(_liveAttendeesProvider(eventId));
    });

/// Issued / checked-in totals for [eventId].
final doorStatsProvider = Provider.autoDispose
    .family<AsyncValue<DoorStats>, String>((ref, eventId) {
      if (Env.useStubData) {
        final tickets = ref
            .watch(admissionStoreProvider)
            .tickets
            .where((t) => t.eventId == eventId);
        final active = tickets.where((t) => t.status == AdmissionStatus.valid);
        return AsyncData(
          DoorStats(
            issued: active.length,
            checkedIn: active.where((t) => t.checkedIn).length,
          ),
        );
      }
      return ref.watch(_liveStatsProvider(eventId));
    });

/// Recent check-ins. The demo store records who did what; the backend has no
/// activity feed for door staff yet, so live data is derived from the
/// attendee list (check-in time, no actor, no reversals).
final doorActivityProvider = Provider.autoDispose
    .family<AsyncValue<List<CheckInActivity>>, String>((ref, eventId) {
      if (Env.useStubData) {
        return AsyncData(
          ref
              .watch(admissionStoreProvider)
              .activity
              .where((a) => a.eventId == eventId)
              .toList(),
        );
      }
      return ref
          .watch(_liveAttendeesProvider(eventId))
          .whenData(
            (tickets) => [
              for (final t in tickets)
                if (t.checkedInAt != null)
                  CheckInActivity(
                    eventId: eventId,
                    ticketId: t.displayCode,
                    name: t.name,
                    actor: '',
                    at: t.checkedInAt!,
                    reversed: false,
                  ),
            ]..sort((a, b) => b.at.compareTo(a.at)),
          );
    });

/// Mutations on door data, hiding whether the demo store or the API is behind.
class DoorActions {
  const DoorActions(this._ref);

  final Ref _ref;

  /// The backend has no check-in-by-ticket-id call yet (the attendee list does
  /// not expose signed QR payloads), so manual check-in only exists in demo.
  bool get manualCheckInAvailable => Env.useStubData;

  Future<void> undo(AdmissionTicket ticket) async {
    if (Env.useStubData) {
      final store = _ref.read(admissionStoreProvider.notifier);
      final user = _ref.read(authControllerProvider).user;
      store.undo(
        eventId: ticket.eventId,
        ticketId: ticket.id,
        actor: user?.email ?? store.actor,
      );
      return;
    }
    await _ref.read(liveDoorRepositoryProvider).reverse(ticket.id);
    _ref.read(doorRefreshProvider.notifier).bump();
  }
}

final doorActionsProvider = Provider<DoorActions>(DoorActions.new);
