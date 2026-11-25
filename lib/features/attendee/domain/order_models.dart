import 'package:flutter/foundation.dart';

import 'package:biletflow/features/attendee/domain/json_util.dart';

@immutable
class OrderItem {
  const OrderItem({
    required this.id,
    required this.ticketTypeId,
    required this.ticketTypeName,
    required this.unitPriceMinor,
    required this.section,
    required this.rowLabel,
    required this.seatNumber,
    required this.attendeeName,
    required this.attendeeEmail,
    required this.ticketId,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
    id: json['id'] as String,
    ticketTypeId: json['ticket_type_id'] as String? ?? '',
    ticketTypeName: json['ticket_type_name'] as String? ?? '',
    unitPriceMinor: json['unit_price_minor'] as int? ?? 0,
    section: json['section'] as String?,
    rowLabel: json['row_label'] as String?,
    seatNumber: json['seat_number'] as String?,
    attendeeName: json['attendee_name'] as String?,
    attendeeEmail: json['attendee_email'] as String?,
    ticketId: json['ticket_id'] as String?,
  );

  final String id;
  final String ticketTypeId;
  final String ticketTypeName;
  final int unitPriceMinor;
  final String? section;
  final String? rowLabel;
  final String? seatNumber;
  final String? attendeeName;
  final String? attendeeEmail;
  final String? ticketId;

  String? get seatLabel => seatNumber == null
      ? null
      : [?section, ?rowLabel, seatNumber!].join(' · ');
}

@immutable
class Order {
  const Order({
    required this.id,
    required this.eventId,
    required this.eventTitle,
    required this.status,
    required this.currency,
    required this.subtotalMinor,
    required this.discountMinor,
    required this.feesMinor,
    required this.totalMinor,
    required this.promoCode,
    required this.reservedUntil,
    required this.paidAt,
    required this.createdAt,
    required this.items,
  });

  factory Order.fromJson(Map<String, dynamic> json) => Order(
    id: json['id'] as String,
    eventId: json['event_id'] as String? ?? '',
    eventTitle: json['event_title'] as String? ?? '',
    status: json['status'] as String? ?? 'pending',
    currency: json['currency'] as String? ?? 'KZT',
    subtotalMinor: json['subtotal_minor'] as int? ?? 0,
    discountMinor: json['discount_minor'] as int? ?? 0,
    feesMinor: json['fees_minor'] as int? ?? 0,
    totalMinor: json['total_minor'] as int? ?? 0,
    promoCode: json['promo_code'] as String?,
    reservedUntil: parseInstantOrNull(json['reserved_until']),
    paidAt: parseInstantOrNull(json['paid_at']),
    createdAt: parseInstant(json['created_at'] as String),
    items: [
      for (final i in (json['items'] as List<dynamic>? ?? const []))
        OrderItem.fromJson(i as Map<String, dynamic>),
    ],
  );

  final String id;
  final String eventId;
  final String eventTitle;

  /// `pending`, `paid`, `cancelled`, `refunded` or `expired`.
  final String status;
  final String currency;
  final int subtotalMinor;
  final int discountMinor;
  final int feesMinor;
  final int totalMinor;
  final String? promoCode;
  final DateTime? reservedUntil;
  final DateTime? paidAt;
  final DateTime createdAt;
  final List<OrderItem> items;

  bool get isFree => totalMinor == 0;
  bool get isPending => status == 'pending';
  bool get isPaid => status == 'paid';

  /// Short human number, the first block of the id.
  String get number => id.split('-').first.toUpperCase();
}

/// Result of `POST /orders/{id}/pay`.
@immutable
class PaymentResult {
  const PaymentResult({
    required this.status,
    required this.failureReason,
    required this.isSimulated,
  });

  factory PaymentResult.fromJson(Map<String, dynamic> json) => PaymentResult(
    status: json['status'] as String? ?? '',
    failureReason: json['failure_reason'] as String?,
    isSimulated: json['is_simulated'] as bool? ?? true,
  );

  final String status;
  final String? failureReason;
  final bool isSimulated;

  bool get succeeded => status == 'succeeded' || status == 'paid';
}

/// One attendee row of a new order.
@immutable
class AttendeeInput {
  const AttendeeInput({required this.fullName, required this.email});

  final String fullName;
  final String email;

  Map<String, dynamic> toJson() => {'full_name': fullName, 'email': email};
}
