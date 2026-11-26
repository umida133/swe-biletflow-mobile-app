import 'package:flutter/foundation.dart';

import 'package:biletflow/features/attendee/domain/json_util.dart';

/// One card of the public catalog (`GET /events`).
@immutable
class EventSummary {
  const EventSummary({
    required this.id,
    required this.title,
    required this.category,
    required this.locationName,
    required this.startsAt,
    required this.endsAt,
    required this.timezone,
    required this.status,
    required this.lifecycle,
    required this.minPriceMinor,
    required this.currency,
    this.coverImageUrl,
  });

  factory EventSummary.fromJson(Map<String, dynamic> json) => EventSummary(
    id: json['id'] as String,
    title: json['title'] as String? ?? '',
    category: json['category'] as String?,
    locationName: json['location_name'] as String?,
    startsAt: parseInstant(json['starts_at'] as String),
    endsAt: parseInstantOrNull(json['ends_at']),
    timezone: json['timezone'] as String? ?? 'Asia/Almaty',
    status: json['status'] as String? ?? 'published',
    lifecycle: json['lifecycle'] as String? ?? 'upcoming',
    minPriceMinor: json['min_price_minor'] as int?,
    currency: json['currency'] as String? ?? 'KZT',
    coverImageUrl: json['cover_image_url'] as String?,
  );

  final String id;
  final String title;
  final String? category;
  final String? locationName;
  final DateTime startsAt;
  final DateTime? endsAt;
  final String timezone;
  final String status;
  final String lifecycle;

  /// Cheapest ticket in minor units; null when no tickets exist yet.
  final int? minPriceMinor;
  final String currency;
  final String? coverImageUrl;

  bool get isCancelled => status == 'cancelled' || lifecycle == 'cancelled';
}

@immutable
class CalendarLinks {
  const CalendarLinks({this.ics, this.google, this.outlook});

  factory CalendarLinks.fromJson(Map<String, dynamic> json) => CalendarLinks(
    ics: json['ics'] as String?,
    google: json['google'] as String?,
    outlook: json['outlook'] as String?,
  );

  final String? ics;
  final String? google;
  final String? outlook;

  bool get isEmpty => ics == null && google == null && outlook == null;
}

/// Full public event (`GET /events/{id}`).
@immutable
class EventDetail {
  const EventDetail({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.organizerName,
    required this.locationName,
    required this.locationAddress,
    required this.startsAt,
    required this.endsAt,
    required this.timezone,
    required this.capacity,
    required this.seatingMode,
    required this.status,
    required this.lifecycle,
    required this.paidSalesActive,
    required this.isSuspended,
    required this.registrationOpensAt,
    required this.registrationClosesAt,
    required this.calendarLinks,
    this.coverImageUrl,
    this.refundPolicy,
  });

  factory EventDetail.fromJson(Map<String, dynamic> json) => EventDetail(
    id: json['id'] as String,
    title: json['title'] as String? ?? '',
    description: json['description'] as String?,
    category: json['category'] as String?,
    organizerName:
        (json['organizer'] as Map<String, dynamic>?)?['display_name']
            as String?,
    locationName: json['location_name'] as String?,
    locationAddress: json['location_address'] as String?,
    startsAt: parseInstant(json['starts_at'] as String),
    endsAt: parseInstantOrNull(json['ends_at']),
    timezone: json['timezone'] as String? ?? 'Asia/Almaty',
    capacity: json['capacity'] as int?,
    seatingMode: json['seating_mode'] as String? ?? 'general_admission',
    status: json['status'] as String? ?? 'published',
    lifecycle: json['lifecycle'] as String? ?? 'upcoming',
    paidSalesActive: json['paid_sales_active'] as bool? ?? false,
    isSuspended: json['is_suspended'] as bool? ?? false,
    registrationOpensAt: parseInstantOrNull(json['registration_opens_at']),
    registrationClosesAt: parseInstantOrNull(json['registration_closes_at']),
    calendarLinks: CalendarLinks.fromJson(
      json['calendar_links'] as Map<String, dynamic>? ?? const {},
    ),
    coverImageUrl: json['cover_image_url'] as String?,
    refundPolicy: json['refund_policy'] as String?,
  );

  final String id;
  final String title;
  final String? description;
  final String? category;
  final String? organizerName;
  final String? locationName;
  final String? locationAddress;
  final DateTime startsAt;
  final DateTime? endsAt;
  final String timezone;
  final int? capacity;
  final String seatingMode;
  final String status;
  final String lifecycle;
  final bool paidSalesActive;
  final bool isSuspended;
  final DateTime? registrationOpensAt;
  final DateTime? registrationClosesAt;
  final CalendarLinks calendarLinks;
  final String? coverImageUrl;

  /// Free text from the organizer; null or blank when there is none.
  final String? refundPolicy;

  bool get isAssignedSeating => seatingMode == 'assigned';
  bool get isCancelled => status == 'cancelled' || lifecycle == 'cancelled';
  bool get isCompleted => lifecycle == 'completed';

  /// Tickets can be bought only while the event is live and not suspended.
  bool get isOpenForSales => !isCancelled && !isCompleted && !isSuspended;

  /// Registration has a start in the future.
  bool registrationNotOpenYet(DateTime now) =>
      registrationOpensAt != null && registrationOpensAt!.isAfter(now);

  /// Registration had an end in the past.
  bool registrationClosed(DateTime now) =>
      registrationClosesAt != null && !registrationClosesAt!.isAfter(now);

  /// Inside the registration window (an unset bound is open-ended).
  bool isRegistrationOpen(DateTime now) =>
      !registrationNotOpenYet(now) && !registrationClosed(now);

  String get locationLine => [
    ?locationName,
    if (locationAddress != null && locationAddress!.isNotEmpty)
      locationAddress!,
  ].join(', ');
}

@immutable
class TicketType {
  const TicketType({
    required this.id,
    required this.name,
    required this.description,
    required this.isFree,
    required this.priceMinor,
    required this.currency,
    required this.quantityAvailable,
    required this.maxPerOrder,
    required this.salesStartAt,
    required this.salesEndAt,
    required this.onSale,
    required this.sellable,
  });

  factory TicketType.fromJson(Map<String, dynamic> json) => TicketType(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    description: json['description'] as String?,
    isFree: json['kind'] == 'free',
    priceMinor: json['price_minor'] as int? ?? 0,
    currency: json['currency'] as String? ?? 'KZT',
    quantityAvailable: json['quantity_available'] as int? ?? 0,
    maxPerOrder: json['max_per_order'] as int? ?? 1,
    salesStartAt: parseInstantOrNull(json['sales_start_at']),
    salesEndAt: parseInstantOrNull(json['sales_end_at']),
    onSale: json['on_sale'] as bool? ?? false,
    sellable: json['sellable'] as bool? ?? false,
  );

  final String id;
  final String name;
  final String? description;
  final bool isFree;
  final int priceMinor;
  final String currency;
  final int quantityAvailable;
  final int maxPerOrder;
  final DateTime? salesStartAt;
  final DateTime? salesEndAt;
  final bool onSale;
  final bool sellable;

  bool get soldOut => quantityAvailable <= 0;

  /// The most tickets of this type one order may hold right now.
  int get purchasableMax => (sellable && !soldOut)
      ? (maxPerOrder < quantityAvailable ? maxPerOrder : quantityAvailable)
      : 0;
}

/// Server answer of `POST /promo/validate`.
@immutable
class PromoQuote {
  const PromoQuote({
    required this.valid,
    required this.errorCode,
    required this.message,
    required this.subtotalMinor,
    required this.discountMinor,
    required this.totalMinor,
    required this.currency,
  });

  factory PromoQuote.fromJson(Map<String, dynamic> json) => PromoQuote(
    valid: json['valid'] as bool? ?? false,
    errorCode: json['error_code'] as String?,
    message: json['message'] as String?,
    subtotalMinor: json['subtotal_minor'] as int? ?? 0,
    discountMinor: json['discount_minor'] as int? ?? 0,
    totalMinor: json['total_minor'] as int? ?? 0,
    currency: json['currency'] as String? ?? 'KZT',
  );

  final bool valid;
  final String? errorCode;
  final String? message;
  final int subtotalMinor;
  final int discountMinor;
  final int totalMinor;
  final String currency;
}
