import 'package:flutter/foundation.dart';

import 'package:biletflow/core/network/api_exception.dart';

/// The verdict the backend returns for a scanned ticket code.
enum ScanOutcome {
  /// Ticket is genuine, for this event, and had not been used yet.
  admitted,

  /// Genuine ticket, but it was already checked in.
  alreadyUsed,

  /// Code does not correspond to any ticket.
  invalid,

  /// Genuine ticket, but issued for a different event.
  wrongEvent,
  cancelled,
  refunded,
  campaign,

  /// The device could not reach the backend (no network, or timed out).
  offline,

  /// Verification could not be completed (server error, unexpected reply).
  failed;

  bool get allowsEntry => this == ScanOutcome.admitted;
}

@immutable
class ScanResult {
  const ScanResult({
    required this.code,
    required this.outcome,
    required this.message,
    this.holderName,
    this.ticketType,
    this.checkedInAt,
    this.seat,
    this.ticketId,
  });

  /// Builds a verdict from the backend's check-in `result` code and optional
  /// `ticket` object (`POST /checkin`).
  factory ScanResult.fromCheckIn(
    String code, {
    required String result,
    required String message,
    Map<String, dynamic>? ticket,
  }) {
    final seat = [
      for (final part in [
        ticket?['section'],
        ticket?['row_label'],
        ticket?['seat_number'],
      ])
        if (part is String && part.isNotEmpty) part,
    ].join(' / ');
    final checkedIn = ticket?['checked_in_at'] as String?;
    return ScanResult(
      code: code,
      outcome: switch (result) {
        'valid' => ScanOutcome.admitted,
        'already_checked_in' => ScanOutcome.alreadyUsed,
        'invalid_qr' => ScanOutcome.invalid,
        'wrong_event' => ScanOutcome.wrongEvent,
        'cancelled' => ScanOutcome.cancelled,
        'refunded' => ScanOutcome.refunded,
        'campaign_qr_not_admission' => ScanOutcome.campaign,
        _ => ScanOutcome.failed,
      },
      message: message,
      holderName: ticket?['attendee_name'] as String?,
      ticketType: ticket?['ticket_type_name'] as String?,
      checkedInAt: checkedIn == null ? null : DateTime.parse(checkedIn),
      seat: seat.isEmpty ? null : seat,
      ticketId: ticket?['ticket_id'] as String?,
    );
  }

  /// The verdict hidden in a 409/422 check-in error, or null when [failure] is
  /// not a verdict (no network, 403, 5xx...). A closed check-in window is
  /// reported as an incomplete check, never as a ticket problem.
  static ScanResult? fromRejection(String code, ApiException failure) {
    if (failure.code == 'check_in_closed') {
      return ScanResult(
        code: code,
        outcome: ScanOutcome.failed,
        message: 'Check-in is not open for this event.',
      );
    }
    final details = failure.details;
    final result = details is Map ? details['result'] as String? : failure.code;
    if (result == null || !verdictCodes.contains(result)) return null;
    return ScanResult.fromCheckIn(
      code,
      result: result,
      message: failure.message,
      ticket: details is Map
          ? details['ticket'] as Map<String, dynamic>?
          : null,
    );
  }

  /// Backend `result` codes that are verdicts (not failures).
  static const verdictCodes = {
    'valid',
    'already_checked_in',
    'invalid_qr',
    'wrong_event',
    'cancelled',
    'refunded',
    'campaign_qr_not_admission',
  };

  final String code;
  final ScanOutcome outcome;
  final String message;
  final String? holderName;
  final String? ticketType;
  final DateTime? checkedInAt;
  final String? seat;

  /// Backend ticket id, used to reverse a mistaken check-in.
  final String? ticketId;
}

/// UI-facing state of the scanner screen.
sealed class ScanState {
  const ScanState();
}

class ScanIdle extends ScanState {
  const ScanIdle();
}

class ScanVerifying extends ScanState {
  const ScanVerifying(this.code);

  final String code;
}

class ScanCompleted extends ScanState {
  const ScanCompleted(this.result);

  final ScanResult result;
}
