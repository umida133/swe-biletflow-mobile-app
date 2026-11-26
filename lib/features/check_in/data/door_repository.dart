import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/features/check_in/data/demo_admission_store.dart';
import 'package:biletflow/features/check_in/domain/admission_ticket.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';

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

  /// Manual check-in from the attendee list: `POST /checkin/by-ticket`. Same
  /// verdicts as scanning. A closed window comes back as a failed result;
  /// no network or a 403 throws [ApiException].
  Future<ScanResult> checkInByTicket(String eventId, String ticketId) async {
    try {
      final body = await _dio.postMap(
        '/checkin/by-ticket',
        body: {
          'event_id': eventId,
          'ticket_id': ticketId,
          'device_info': 'BiletFlow mobile',
        },
      );
      return ScanResult.fromCheckIn(
        ticketId,
        result: body['result'] as String? ?? 'valid',
        message: body['message'] as String? ?? '',
        ticket: body['ticket'] as Map<String, dynamic>?,
      );
    } on ApiException catch (failure) {
      final verdict = ScanResult.fromRejection(ticketId, failure);
      if (verdict == null) rethrow;
      return verdict;
    }
  }

  /// `GET /events/{id}/check-ins`: newest first, check-ins and undos with the
  /// staff member who did them.
  Future<List<CheckInActivity>> feed(String eventId) async => [
    for (final row in await _dio.getList(
      '/events/$eventId/check-ins',
      query: {'limit': 200},
    ))
      CheckInActivity(
        eventId: eventId,
        ticketId: '',
        name: row['attendee_name'] as String? ?? '',
        actor: row['actor_name'] as String? ?? '',
        at: DateTime.parse(row['at'] as String),
        reversed: row['action'] == 'reverse',
      ),
  ];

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

final _liveFeedProvider = FutureProvider.autoDispose
    .family<List<CheckInActivity>, String>((ref, eventId) {
      ref.watch(doorRefreshProvider);
      return ref.watch(liveDoorRepositoryProvider).feed(eventId);
    });

/// Recent check-ins and undos with the staff member, newest first: the demo
/// store's record, or the backend feed.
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
      return ref.watch(_liveFeedProvider(eventId));
    });

/// Mutations on door data, hiding whether the demo store or the API is behind.
class DoorActions {
  const DoorActions(this._ref);

  final Ref _ref;

  /// Manual check-in from the attendee list (QR unreadable). Returns the
  /// verdict; the caller reports it.
  Future<ScanResult> checkIn(AdmissionTicket ticket) async {
    if (Env.useStubData) {
      return _ref
          .read(admissionStoreProvider.notifier)
          .verify(eventId: ticket.eventId, code: ticket.id);
    }
    final result = await _ref
        .read(liveDoorRepositoryProvider)
        .checkInByTicket(ticket.eventId, ticket.id);
    _ref.read(doorRefreshProvider.notifier).bump();
    return result;
  }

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
