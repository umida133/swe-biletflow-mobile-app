/// Models for the organizer event lifecycle (events, analytics, ticket types).
library;

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);

/// Card in the organizer's event list (`EventSummary`).
class OrganizerEventSummary {
  const OrganizerEventSummary({
    required this.id,
    required this.title,
    required this.category,
    required this.locationName,
    required this.startsAt,
    required this.endsAt,
    required this.timezone,
    required this.status,
    required this.lifecycle,
    required this.visibility,
    required this.minPriceMinor,
    required this.currency,
    this.coverImageUrl,
    this.capacity = 0,
    this.sold = 0,
  });

  factory OrganizerEventSummary.fromJson(Map<String, dynamic> json) =>
      OrganizerEventSummary(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        category: json['category'] as String?,
        locationName: json['location_name'] as String?,
        startsAt: DateTime.parse(json['starts_at'] as String),
        endsAt: DateTime.parse(json['ends_at'] as String),
        timezone: json['timezone'] as String? ?? 'Asia/Almaty',
        status: json['status'] as String? ?? 'draft',
        lifecycle: json['lifecycle'] as String? ?? 'upcoming',
        visibility: json['visibility'] as String? ?? 'public',
        minPriceMinor: json['min_price_minor'] as int?,
        currency: json['currency'] as String? ?? 'KZT',
        coverImageUrl: json['cover_image_url'] as String?,
        capacity: json['capacity'] as int? ?? 0,
        sold: json['sold'] as int? ?? 0,
      );

  final String id;
  final String title;
  final String? category;
  final String? locationName;
  final DateTime startsAt;
  final DateTime endsAt;
  final String timezone;
  final String status;
  final String lifecycle;
  final String visibility;
  final int? minPriceMinor;
  final String currency;
  final String? coverImageUrl;
  final int capacity;
  final int sold;
}

/// Full event (`EventRead`).
class OrganizerEvent {
  const OrganizerEvent({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.locationName,
    required this.locationAddress,
    required this.startsAt,
    required this.endsAt,
    required this.timezone,
    required this.visibility,
    required this.capacity,
    required this.seatingMode,
    required this.status,
    required this.lifecycle,
    required this.paidSalesActive,
    required this.registrationOpensAt,
    required this.registrationClosesAt,
    required this.publishedAt,
    required this.cancelledAt,
    required this.isSuspended,
    required this.organizerName,
    this.coverImageUrl,
    this.refundPolicy,
    this.venueId,
  });

  factory OrganizerEvent.fromJson(Map<String, dynamic> json) => OrganizerEvent(
    id: json['id'] as String,
    title: json['title'] as String? ?? '',
    description: json['description'] as String?,
    category: json['category'] as String?,
    locationName: json['location_name'] as String?,
    locationAddress: json['location_address'] as String?,
    startsAt: DateTime.parse(json['starts_at'] as String),
    endsAt: DateTime.parse(json['ends_at'] as String),
    timezone: json['timezone'] as String? ?? 'Asia/Almaty',
    visibility: json['visibility'] as String? ?? 'public',
    capacity: json['capacity'] as int? ?? 0,
    seatingMode: json['seating_mode'] as String? ?? 'general_admission',
    status: json['status'] as String? ?? 'draft',
    lifecycle: json['lifecycle'] as String? ?? 'upcoming',
    paidSalesActive: json['paid_sales_active'] as bool? ?? false,
    registrationOpensAt: _date(json['registration_opens_at']),
    registrationClosesAt: _date(json['registration_closes_at']),
    publishedAt: _date(json['published_at']),
    cancelledAt: _date(json['cancelled_at']),
    isSuspended: json['is_suspended'] as bool? ?? false,
    organizerName:
        (json['organizer'] as Map<String, dynamic>?)?['display_name']
            as String?,
    coverImageUrl: json['cover_image_url'] as String?,
    refundPolicy: json['refund_policy'] as String?,
    venueId: json['venue_id'] as String?,
  );

  final String id;
  final String title;
  final String? description;
  final String? category;
  final String? locationName;
  final String? locationAddress;
  final DateTime startsAt;
  final DateTime endsAt;
  final String timezone;
  final String visibility;
  final int capacity;
  final String seatingMode;
  final String status;
  final String lifecycle;
  final bool paidSalesActive;
  final DateTime? registrationOpensAt;
  final DateTime? registrationClosesAt;
  final DateTime? publishedAt;
  final DateTime? cancelledAt;
  final bool isSuspended;
  final String? organizerName;
  final String? coverImageUrl;
  final String? refundPolicy;

  /// The hall of an assigned-seating event.
  final String? venueId;

  bool get isDraft => status == 'draft';
  bool get isPublished => status == 'published';
  bool get isCancelled => status == 'cancelled';
  bool get isAssigned => seatingMode == 'assigned';
}

/// The event fields an organizer can change; also the create payload.
class EventDraft {
  const EventDraft({
    required this.title,
    required this.description,
    required this.category,
    required this.locationName,
    required this.locationAddress,
    required this.startsAt,
    required this.endsAt,
    required this.timezone,
    required this.visibility,
    required this.capacity,
    required this.seatingMode,
    this.registrationOpensAt,
    this.registrationClosesAt,
    this.refundPolicy,
    this.venueId,
  });

  final String title;
  final String? description;
  final String? category;
  final String? locationName;
  final String? locationAddress;
  final DateTime startsAt;
  final DateTime endsAt;
  final String timezone;
  final String visibility;
  final int capacity;
  final String seatingMode;
  final DateTime? registrationOpensAt;
  final DateTime? registrationClosesAt;
  final String? refundPolicy;
  final String? venueId;
}

class RevenueBlock {
  const RevenueBlock({
    required this.currency,
    required this.grossMinor,
    required this.discountsMinor,
    required this.refundsMinor,
    required this.netMinor,
    this.isSimulated = true,
  });

  factory RevenueBlock.fromJson(Map<String, dynamic>? json) => RevenueBlock(
    currency: json?['currency'] as String? ?? 'KZT',
    grossMinor: json?['gross_minor'] as int? ?? 0,
    discountsMinor: json?['discounts_minor'] as int? ?? 0,
    refundsMinor: json?['refunds_minor'] as int? ?? 0,
    netMinor: json?['net_minor'] as int? ?? 0,
    isSimulated: json?['is_simulated'] as bool? ?? true,
  );

  final String currency;
  final int grossMinor;
  final int discountsMinor;
  final int refundsMinor;
  final int netMinor;

  /// Payments are demo money; the backend always flags it.
  final bool isSimulated;
}

/// `GET /organizers/me/analytics/summary`.
class OrganizerSummary {
  const OrganizerSummary({
    required this.eventsTotal,
    required this.eventsUpcoming,
    required this.ticketsSold,
    required this.revenue,
  });

  factory OrganizerSummary.fromJson(Map<String, dynamic> json) =>
      OrganizerSummary(
        eventsTotal: json['events_total'] as int? ?? 0,
        eventsUpcoming: json['events_upcoming'] as int? ?? 0,
        ticketsSold: json['tickets_sold'] as int? ?? 0,
        revenue: RevenueBlock.fromJson(
          json['revenue'] as Map<String, dynamic>?,
        ),
      );

  final int eventsTotal;
  final int eventsUpcoming;
  final int ticketsSold;
  final RevenueBlock revenue;
}

class TicketTypeBreakdown {
  const TicketTypeBreakdown({
    required this.ticketTypeId,
    required this.name,
    required this.sold,
    required this.revenueMinor,
    required this.refunded,
    required this.checkedIn,
  });

  factory TicketTypeBreakdown.fromJson(Map<String, dynamic> json) =>
      TicketTypeBreakdown(
        ticketTypeId: json['ticket_type_id'] as String,
        name: json['name'] as String? ?? '',
        sold: json['sold'] as int? ?? 0,
        revenueMinor: json['revenue_minor'] as int? ?? 0,
        refunded: json['refunded'] as int? ?? 0,
        checkedIn: json['checked_in'] as int? ?? 0,
      );

  final String ticketTypeId;
  final String name;
  final int sold;
  final int revenueMinor;
  final int refunded;
  final int checkedIn;
}

/// One bar of the sales-over-time series (bucket start in the event zone).
class SalesPoint {
  const SalesPoint({
    required this.bucketStart,
    required this.tickets,
    required this.revenueMinor,
  });

  factory SalesPoint.fromJson(Map<String, dynamic> json) => SalesPoint(
    bucketStart: DateTime.parse(json['bucket_start'] as String),
    tickets: json['tickets'] as int? ?? 0,
    revenueMinor: json['revenue_minor'] as int? ?? 0,
  );

  final DateTime bucketStart;
  final int tickets;
  final int revenueMinor;
}

class CampaignBreakdown {
  const CampaignBreakdown({
    required this.campaignId,
    required this.name,
    required this.code,
    required this.redemptions,
    required this.discountMinor,
    required this.revenueMinor,
  });

  factory CampaignBreakdown.fromJson(Map<String, dynamic> json) =>
      CampaignBreakdown(
        campaignId: json['campaign_id'] as String,
        name: json['name'] as String? ?? '',
        code: json['code'] as String? ?? '',
        redemptions: json['redemptions'] as int? ?? 0,
        discountMinor: json['discount_minor'] as int? ?? 0,
        revenueMinor: json['revenue_minor'] as int? ?? 0,
      );

  final String campaignId;
  final String name;
  final String code;
  final int redemptions;
  final int discountMinor;
  final int revenueMinor;
}

/// `GET /events/{id}/analytics`.
class EventAnalytics {
  const EventAnalytics({
    required this.capacity,
    required this.sold,
    required this.reserved,
    required this.remaining,
    required this.soldPercent,
    required this.revenue,
    required this.salesOverTime,
    required this.byTicketType,
    required this.byCampaign,
    required this.issued,
    required this.checkedIn,
    required this.checkedInPercent,
    required this.noShowPercent,
  });

  factory EventAnalytics.fromJson(Map<String, dynamic> json) {
    final cap = json['capacity'] as Map<String, dynamic>? ?? const {};
    final att = json['attendance'] as Map<String, dynamic>? ?? const {};
    return EventAnalytics(
      capacity: cap['capacity'] as int? ?? 0,
      sold: cap['sold'] as int? ?? 0,
      reserved: cap['reserved'] as int? ?? 0,
      remaining: cap['remaining'] as int? ?? 0,
      soldPercent: (cap['sold_percent'] as num?)?.toDouble() ?? 0,
      revenue: RevenueBlock.fromJson(json['revenue'] as Map<String, dynamic>?),
      salesOverTime: [
        for (final p in (json['sales_over_time'] as List<dynamic>? ?? const []))
          SalesPoint.fromJson(p as Map<String, dynamic>),
      ],
      byTicketType: [
        for (final t in (json['by_ticket_type'] as List<dynamic>? ?? const []))
          TicketTypeBreakdown.fromJson(t as Map<String, dynamic>),
      ],
      byCampaign: [
        for (final c in (json['by_campaign'] as List<dynamic>? ?? const []))
          CampaignBreakdown.fromJson(c as Map<String, dynamic>),
      ],
      issued: att['issued'] as int? ?? 0,
      checkedIn: att['checked_in'] as int? ?? 0,
      checkedInPercent: (att['checked_in_percent'] as num?)?.toDouble() ?? 0,
      noShowPercent: (att['no_show_percent'] as num?)?.toDouble(),
    );
  }

  final int capacity;
  final int sold;
  final int reserved;
  final int remaining;
  final double soldPercent;
  final RevenueBlock revenue;
  final List<SalesPoint> salesOverTime;
  final List<TicketTypeBreakdown> byTicketType;
  final List<CampaignBreakdown> byCampaign;
  final int issued;
  final int checkedIn;
  final double checkedInPercent;

  /// `null` until the event has ended.
  final double? noShowPercent;
}

/// Organizer view of a ticket type (`TicketTypeRead` with counters).
class OrganizerTicketType {
  const OrganizerTicketType({
    required this.id,
    required this.eventId,
    required this.name,
    required this.description,
    required this.kind,
    required this.priceMinor,
    required this.currency,
    required this.quantityTotal,
    required this.quantityAvailable,
    required this.maxPerOrder,
    required this.salesStartAt,
    required this.salesEndAt,
    required this.isHidden,
    required this.onSale,
    required this.sellable,
    required this.sold,
    required this.reserved,
    required this.refunded,
    required this.checkedIn,
  });

  factory OrganizerTicketType.fromJson(Map<String, dynamic> json) =>
      OrganizerTicketType(
        id: json['id'] as String,
        eventId: json['event_id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        description: json['description'] as String?,
        kind: json['kind'] as String? ?? 'free',
        priceMinor: json['price_minor'] as int? ?? 0,
        currency: json['currency'] as String? ?? 'KZT',
        quantityTotal: json['quantity_total'] as int? ?? 0,
        quantityAvailable: json['quantity_available'] as int? ?? 0,
        maxPerOrder: json['max_per_order'] as int? ?? 10,
        salesStartAt: _date(json['sales_start_at']),
        salesEndAt: _date(json['sales_end_at']),
        isHidden: json['is_hidden'] as bool? ?? false,
        onSale: json['on_sale'] as bool? ?? false,
        sellable: json['sellable'] as bool? ?? true,
        sold: json['quantity_sold'] as int? ?? 0,
        reserved: json['quantity_reserved'] as int? ?? 0,
        refunded: json['quantity_refunded'] as int? ?? 0,
        checkedIn: json['quantity_checked_in'] as int? ?? 0,
      );

  final String id;
  final String eventId;
  final String name;
  final String? description;
  final String kind;
  final int priceMinor;
  final String currency;
  final int quantityTotal;
  final int quantityAvailable;
  final int maxPerOrder;
  final DateTime? salesStartAt;
  final DateTime? salesEndAt;
  final bool isHidden;
  final bool onSale;
  final bool sellable;
  final int sold;
  final int reserved;
  final int refunded;
  final int checkedIn;

  bool get isPaid => kind == 'paid';
}

/// Values the ticket type form submits.
class TicketTypeDraft {
  const TicketTypeDraft({
    required this.name,
    required this.description,
    required this.kind,
    required this.priceMinor,
    required this.quantityTotal,
    required this.maxPerOrder,
    required this.salesStartAt,
    required this.salesEndAt,
    required this.isHidden,
  });

  final String name;
  final String? description;
  final String kind;
  final int priceMinor;
  final int quantityTotal;
  final int maxPerOrder;
  final DateTime? salesStartAt;
  final DateTime? salesEndAt;
  final bool isHidden;
}
