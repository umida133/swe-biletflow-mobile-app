import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/check_in/domain/admission_ticket.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';

class AdmissionData {
  const AdmissionData({
    required this.tickets,
    this.activity = const [],
    this.connectionAvailable = true,
  });
  final List<AdmissionTicket> tickets;
  final List<CheckInActivity> activity;
  // An explicit demo scenario, never a claim about real network connectivity.
  final bool connectionAvailable;
}

/// Session-only simulation. Never validates signatures or admits real tickets.
/// All demo mutations are synchronous, so camera and manual actions share one
/// atomic decision within this process. The server must provide real atomicity.
class DemoAdmissionStore extends Notifier<AdmissionData> {
  String actor = 'Demo event admin';
  @override
  AdmissionData build() {
    final now = DateTime.now();
    return AdmissionData(
      tickets: List.unmodifiable([
        for (final eventId in ['evt-001', 'evt-002', 'evt-003', 'evt-004']) ...[
          AdmissionTicket(
            id: '$eventId:BF-1001',
            eventId: eventId,
            name: 'Aigerim Sadykova',
            email: 'aigerim@example.com',
            type: 'General',
            seat: 'A / 3 / 12',
          ),
          AdmissionTicket(
            id: '$eventId:BF-1002',
            eventId: eventId,
            name: 'Daniyar Nurlanov',
            email: 'daniyar@example.com',
            type: 'VIP',
          ),
          AdmissionTicket(
            id: '$eventId:BF-1003',
            eventId: eventId,
            name: 'Alina Petrova',
            email: 'alina@example.com',
            type: 'General',
            checkedInAt: now.subtract(const Duration(minutes: 18)),
          ),
          AdmissionTicket(
            id: '$eventId:BF-1004',
            eventId: eventId,
            name: 'Timur Omarov',
            email: 'timur@example.com',
            type: 'General',
            status: AdmissionStatus.cancelled,
          ),
          AdmissionTicket(
            id: '$eventId:BF-1005',
            eventId: eventId,
            name: 'Madina Kassym',
            email: 'madina@example.com',
            type: 'VIP',
            status: AdmissionStatus.refunded,
          ),
        ],
      ]),
    );
  }

  List<AdmissionTicket> forEvent(String eventId) =>
      state.tickets.where((t) => t.eventId == eventId).toList(growable: false);
  void simulateConnection({required bool available}) => state = AdmissionData(
    tickets: state.tickets,
    activity: state.activity,
    connectionAvailable: available,
  );
  bool canUndo(String eventId) => eventId == 'evt-001';
  bool canCheckIn(String eventId) =>
      eventId == 'evt-001' || eventId == 'evt-002';

  ScanResult verify({
    required String eventId,
    required String code,
    String? actor,
  }) {
    if (!ref.mounted) throw const ApiException('Verification unavailable');
    final normalized = code.trim().toUpperCase();
    ScanResult result(
      ScanOutcome outcome,
      String message, [
      AdmissionTicket? ticket,
    ]) => ScanResult(
      code: code,
      outcome: outcome,
      message: message,
      holderName: ticket?.name,
      ticketType: ticket?.type,
      checkedInAt: ticket?.checkedInAt,
      seat: ticket?.seat,
    );
    if (!state.connectionAvailable) {
      throw const ApiException(
        'Connection unavailable. No check-in was recorded. Retry when connected.',
      );
    }
    if (!canCheckIn(eventId)) {
      return result(ScanOutcome.failed, 'Event is unavailable for check-in.');
    }
    // Only explicit fixture codes can ever grant demo entry. In particular no
    // URL (including any promotional link) is interpreted as an admission QR.
    final isFixtureId = RegExp(
      r'^evt-00[1-4]:BF-100[1-5]$',
      caseSensitive: false,
    ).hasMatch(code);
    if (!isFixtureId && (Uri.tryParse(code)?.hasScheme ?? false)) {
      return result(
        ScanOutcome.campaign,
        'Promotional links are not admission tickets.',
      );
    }
    if (normalized.startsWith('PROMO') || normalized.startsWith('CAMPAIGN')) {
      return result(
        ScanOutcome.campaign,
        'Campaign QR codes cannot grant entry.',
      );
    }
    if (normalized == 'TCK-OTHER') {
      return result(
        ScanOutcome.wrongEvent,
        'This ticket belongs to another event.',
      );
    }
    final alias = switch (normalized) {
      'TCK-1001' => 'BF-1001',
      'TCK-USED' => 'BF-1003',
      'TCK-CANCELLED' => 'BF-1004',
      'TCK-REFUNDED' => 'BF-1005',
      _ => normalized,
    };
    final id = alias.contains(':') ? alias : '$eventId:$alias';
    final matches = state.tickets.where(
      (t) => t.id.toUpperCase() == id.toUpperCase(),
    );
    if (matches.isEmpty) {
      return result(
        ScanOutcome.invalid,
        'Ticket not found. Ask the attendee to check their ticket.',
      );
    }
    final ticket = matches.first;
    if (ticket.eventId != eventId) {
      return result(
        ScanOutcome.wrongEvent,
        'This ticket belongs to another event.',
      );
    }
    if (ticket.status == AdmissionStatus.cancelled) {
      return result(
        ScanOutcome.cancelled,
        'This ticket has been cancelled. Do not admit.',
        ticket,
      );
    }
    if (ticket.status == AdmissionStatus.refunded) {
      return result(
        ScanOutcome.refunded,
        'This ticket has been refunded. Do not admit.',
        ticket,
      );
    }
    if (ticket.checkedIn) {
      return result(
        ScanOutcome.alreadyUsed,
        'Already checked in. Do not admit again.',
        ticket,
      );
    }
    final updated = ticket.withCheckIn(DateTime.now());
    _record(updated, actor: actor ?? this.actor, reversed: false);
    return result(ScanOutcome.admitted, 'Demo check-in recorded.', updated);
  }

  void undo({
    required String eventId,
    required String ticketId,
    required String actor,
  }) {
    if (!state.connectionAvailable) {
      throw const ApiException(
        'Connection unavailable. No changes were recorded.',
      );
    }
    if (!canUndo(eventId)) {
      throw const ApiException(
        'You do not have permission to reverse check-ins for this event.',
      );
    }
    final tickets = state.tickets.where(
      (t) => t.eventId == eventId && t.id == ticketId,
    );
    if (tickets.isEmpty) {
      throw const ApiException('Ticket not found for this event.');
    }
    final ticket = tickets.first;
    if (!ticket.checkedIn) {
      throw const ApiException('This ticket is not checked in.');
    }
    _record(ticket.withCheckIn(null), actor: actor, reversed: true);
  }

  void _record(
    AdmissionTicket ticket, {
    required String actor,
    required bool reversed,
  }) {
    state = AdmissionData(
      connectionAvailable: state.connectionAvailable,
      tickets: List.unmodifiable(
        state.tickets.map((t) => t.id == ticket.id ? ticket : t),
      ),
      activity: List.unmodifiable([
        CheckInActivity(
          eventId: ticket.eventId,
          ticketId: ticket.id,
          name: ticket.name,
          actor: actor,
          at: DateTime.now(),
          reversed: reversed,
        ),
        ...state.activity,
      ]),
    );
  }
}

final admissionStoreProvider =
    NotifierProvider<DemoAdmissionStore, AdmissionData>(DemoAdmissionStore.new);
