import 'package:flutter/foundation.dart';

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
  });

  factory ScanResult.fromJson(String code, Map<String, dynamic> json) {
    return ScanResult(
      code: code,
      outcome: ScanOutcome.values.firstWhere(
        (o) => o.name == json['outcome'],
        orElse: () => ScanOutcome.failed,
      ),
      message: json['message'] as String? ?? '',
      holderName: json['holder_name'] as String?,
      ticketType: json['ticket_type'] as String?,
      checkedInAt: json['checked_in_at'] == null
          ? null
          : DateTime.parse(json['checked_in_at'] as String),
      seat: json['seat'] as String?,
    );
  }

  final String code;
  final ScanOutcome outcome;
  final String message;
  final String? holderName;
  final String? ticketType;
  final DateTime? checkedInAt;
  final String? seat;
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
