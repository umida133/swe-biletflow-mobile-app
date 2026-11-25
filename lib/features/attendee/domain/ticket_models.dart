import 'package:flutter/foundation.dart';

import 'package:biletflow/features/attendee/domain/json_util.dart';

@immutable
class TicketEvent {
  const TicketEvent({
    required this.id,
    required this.title,
    required this.startsAt,
    required this.endsAt,
    required this.timezone,
    required this.locationName,
    required this.locationAddress,
  });

  factory TicketEvent.fromJson(Map<String, dynamic> json) => TicketEvent(
    id: json['id'] as String,
    title: json['title'] as String? ?? '',
    startsAt: parseInstant(json['starts_at'] as String),
    endsAt: parseInstantOrNull(json['ends_at']),
    timezone: json['timezone'] as String? ?? 'Asia/Almaty',
    locationName: json['location_name'] as String?,
    locationAddress: json['location_address'] as String?,
  );

  final String id;
  final String title;
  final DateTime startsAt;
  final DateTime? endsAt;
  final String timezone;
  final String? locationName;
  final String? locationAddress;
}

@immutable
class Ticket {
  const Ticket({
    required this.id,
    required this.ticketCode,
    required this.qrPayload,
    required this.status,
    required this.issuedAt,
    required this.checkedInAt,
    required this.ticketTypeName,
    required this.attendeeName,
    required this.attendeeEmail,
    required this.section,
    required this.rowLabel,
    required this.seatNumber,
    required this.orderId,
    required this.event,
  });

  factory Ticket.fromJson(Map<String, dynamic> json) => Ticket(
    id: json['id'] as String,
    ticketCode: json['ticket_code'] as String? ?? '',
    qrPayload: json['qr_payload'] as String? ?? '',
    status: json['status'] as String? ?? 'valid',
    issuedAt: parseInstant(json['issued_at'] as String),
    checkedInAt: parseInstantOrNull(json['checked_in_at']),
    ticketTypeName: json['ticket_type_name'] as String? ?? '',
    attendeeName: json['attendee_name'] as String? ?? '',
    attendeeEmail: json['attendee_email'] as String? ?? '',
    section: json['section'] as String?,
    rowLabel: json['row_label'] as String?,
    seatNumber: json['seat_number'] as String?,
    orderId: json['order_id'] as String? ?? '',
    event: TicketEvent.fromJson(json['event'] as Map<String, dynamic>),
  );

  final String id;
  final String ticketCode;
  final String qrPayload;

  /// `valid`, `checked_in`, `cancelled` or `refunded`.
  final String status;
  final DateTime issuedAt;
  final DateTime? checkedInAt;
  final String ticketTypeName;
  final String attendeeName;
  final String attendeeEmail;
  final String? section;
  final String? rowLabel;
  final String? seatNumber;
  final String orderId;
  final TicketEvent event;

  bool get isValid => status == 'valid';

  /// Withdrawn tickets cannot enter: their QR is dimmed.
  bool get isWithdrawn => status == 'cancelled' || status == 'refunded';

  /// "Section, row X, seat N" with the words passed through [tr].
  String? seatLabel(String Function(String) tr) => seatNumber == null
      ? null
      : [
          ?section,
          if (rowLabel != null) '${tr('row')} $rowLabel',
          '${tr('seat')} $seatNumber',
        ].join(', ');
}
