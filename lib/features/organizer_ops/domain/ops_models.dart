/// Models of the organizer operations area (orders, attendees, staff,
/// campaigns, timeline, paid-sales activation, organizer profile).
library;

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

/// The little we need about an event: its title and display timezone.
class EventBrief {
  const EventBrief({required this.id, required this.title, this.timezone});

  factory EventBrief.fromJson(Map<String, dynamic> json) => EventBrief(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    timezone: json['timezone'] as String?,
  );

  final String id;
  final String title;
  final String? timezone;
}

/// A ticket type of the event, used by attendee filters and campaign scopes.
class TicketTypeOption {
  const TicketTypeOption({
    required this.id,
    required this.name,
    this.priceMinor = 0,
  });

  factory TicketTypeOption.fromJson(Map<String, dynamic> json) =>
      TicketTypeOption(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        priceMinor: json['price_minor'] as int? ?? 0,
      );

  final String id;
  final String name;
  final int priceMinor;
}

class OrderItem {
  const OrderItem({
    required this.id,
    required this.ticketTypeName,
    required this.unitPriceMinor,
    this.section,
    this.rowLabel,
    this.seatNumber,
    this.attendeeName,
    this.attendeeEmail,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
    id: json['id'] as String? ?? '',
    ticketTypeName: json['ticket_type_name'] as String? ?? '',
    unitPriceMinor: json['unit_price_minor'] as int? ?? 0,
    section: json['section'] as String?,
    rowLabel: json['row_label'] as String?,
    seatNumber: json['seat_number'] as String?,
    attendeeName: json['attendee_name'] as String?,
    attendeeEmail: json['attendee_email'] as String?,
  );

  final String id;
  final String ticketTypeName;
  final int unitPriceMinor;
  final String? section;
  final String? rowLabel;
  final String? seatNumber;
  final String? attendeeName;
  final String? attendeeEmail;

  String? seatLabel(String Function(String) tr) =>
      _seatText(tr, section, rowLabel, seatNumber);
}

/// "Sec A · Row 3 · Seat 7" with the words passed through [tr], or null when
/// there is nothing to show (general admission).
String? _seatText(
  String Function(String) tr,
  String? section,
  String? row,
  String? seat,
) {
  final parts = <String>[
    if (section != null) '${tr('Sec')} $section',
    if (row != null) '${tr('Row')} $row',
    if (seat != null) '${tr('Seat')} $seat',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

class EventOrder {
  const EventOrder({
    required this.id,
    required this.status,
    required this.currency,
    required this.subtotalMinor,
    required this.discountMinor,
    required this.feesMinor,
    required this.totalMinor,
    required this.createdAt,
    required this.items,
    this.promoCode,
    this.paidAt,
    this.buyerUserId = '',
    this.buyerName,
    this.buyerEmail,
  });

  factory EventOrder.fromJson(Map<String, dynamic> json) => EventOrder(
    id: json['id'] as String,
    status: json['status'] as String? ?? 'pending',
    currency: json['currency'] as String? ?? 'KZT',
    subtotalMinor: json['subtotal_minor'] as int? ?? 0,
    discountMinor: json['discount_minor'] as int? ?? 0,
    feesMinor: json['fees_minor'] as int? ?? 0,
    totalMinor: json['total_minor'] as int? ?? 0,
    promoCode: json['promo_code'] as String?,
    paidAt: _date(json['paid_at']),
    createdAt:
        _date(json['created_at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    buyerUserId: json['buyer_user_id'] as String? ?? '',
    buyerName: json['buyer_name'] as String?,
    buyerEmail: json['buyer_email'] as String?,
    items: [
      for (final i in (json['items'] as List<dynamic>? ?? const []))
        OrderItem.fromJson(i as Map<String, dynamic>),
    ],
  );

  final String id;
  final String status;
  final String currency;
  final int subtotalMinor;
  final int discountMinor;
  final int feesMinor;
  final int totalMinor;
  final String? promoCode;
  final DateTime? paidAt;
  final DateTime createdAt;
  final String buyerUserId;
  final String? buyerName;
  final String? buyerEmail;
  final List<OrderItem> items;

  /// Short human reference, e.g. `#A1B2C3D4`.
  String get number =>
      '#${id.replaceAll('-', '').substring(0, 8).toUpperCase()}';

  /// The buyer's name or email; older payloads without them fall back to the
  /// first attendee.
  String? get buyerLabel {
    for (final value in [buyerName, buyerEmail]) {
      if (value != null && value.isNotEmpty) return value;
    }
    for (final i in items) {
      final name = i.attendeeName ?? i.attendeeEmail;
      if (name != null && name.isNotEmpty) return name;
    }
    return null;
  }

  bool get isPaid => status == 'paid';

  /// Only paid orders can be refunded (free ones are cancelled instead).
  bool get refundable => isPaid;
  bool get isFree => totalMinor == 0;
}

class AttendeeRow {
  const AttendeeRow({
    required this.ticketId,
    required this.ticketCode,
    required this.name,
    required this.email,
    required this.ticketTypeName,
    required this.status,
    this.section,
    this.rowLabel,
    this.seatNumber,
    this.checkedInAt,
  });

  factory AttendeeRow.fromJson(Map<String, dynamic> json) => AttendeeRow(
    ticketId: json['ticket_id'] as String? ?? '',
    ticketCode: json['ticket_code'] as String? ?? '',
    name: json['attendee_name'] as String? ?? '',
    email: json['attendee_email'] as String? ?? '',
    ticketTypeName: json['ticket_type_name'] as String? ?? '',
    status: json['ticket_status'] as String? ?? 'valid',
    section: json['section'] as String?,
    rowLabel: json['row_label'] as String?,
    seatNumber: json['seat_number'] as String?,
    checkedInAt: _date(json['checked_in_at']),
  );

  final String ticketId;
  final String ticketCode;
  final String name;
  final String email;
  final String ticketTypeName;
  final String status;
  final String? section;
  final String? rowLabel;
  final String? seatNumber;
  final DateTime? checkedInAt;

  String? seatLabel(String Function(String) tr) =>
      _seatText(tr, section, rowLabel, seatNumber);
}

class StaffMember {
  const StaffMember({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.role,
    this.assignedAt,
  });

  factory StaffMember.fromJson(Map<String, dynamic> json) => StaffMember(
    userId: json['user_id'] as String,
    fullName: json['full_name'] as String? ?? '',
    email: json['email'] as String? ?? '',
    role: json['role'] as String? ?? 'event_admin',
    assignedAt: _date(json['assigned_at']),
  );

  final String userId;
  final String fullName;
  final String email;
  final String role;
  final DateTime? assignedAt;
}

class Campaign {
  const Campaign({
    required this.id,
    required this.name,
    required this.discountType,
    required this.discountValue,
    required this.status,
    required this.code,
    required this.qrLink,
    required this.ticketTypeIds,
    this.startsAt,
    this.endsAt,
    this.maxRedemptions,
    this.redemptionCount = 0,
    this.remaining,
  });

  factory Campaign.fromJson(Map<String, dynamic> json) => Campaign(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    discountType: json['discount_type'] as String? ?? 'percent',
    discountValue: json['discount_value'] as int? ?? 0,
    status: json['status'] as String? ?? 'active',
    code: json['code'] as String? ?? '',
    qrLink: json['qr_link'] as String? ?? '',
    startsAt: _date(json['starts_at']),
    endsAt: _date(json['ends_at']),
    maxRedemptions: json['max_redemptions'] as int?,
    redemptionCount: json['redemption_count'] as int? ?? 0,
    remaining: json['remaining'] as int?,
    ticketTypeIds: [
      for (final id in (json['ticket_type_ids'] as List<dynamic>? ?? const []))
        id as String,
    ],
  );

  final String id;
  final String name;
  final String discountType;
  final int discountValue;
  final String status;
  final String code;
  final String qrLink;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final int? maxRedemptions;
  final int redemptionCount;
  final int? remaining;
  final List<String> ticketTypeIds;

  bool get isActive => status == 'active';
  bool get isPercent => discountType == 'percent';
}

/// Body for creating or editing a campaign.
class CampaignDraft {
  const CampaignDraft({
    required this.name,
    required this.discountType,
    required this.discountValue,
    this.code,
    this.startsAt,
    this.endsAt,
    this.maxRedemptions,
    this.ticketTypeIds = const [],
  });

  final String name;
  final String discountType;
  final int discountValue;
  final String? code;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final int? maxRedemptions;
  final List<String> ticketTypeIds;
}

class TimelineEntry {
  const TimelineEntry({
    required this.id,
    required this.occurredAt,
    required this.actionType,
    required this.description,
    this.actorName,
  });

  factory TimelineEntry.fromJson(Map<String, dynamic> json) => TimelineEntry(
    id: json['id'] as String? ?? '',
    occurredAt:
        _date(json['occurred_at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    actionType: json['action_type'] as String? ?? '',
    description: json['description'] as String? ?? '',
    actorName: json['actor_name'] as String?,
  );

  final String id;
  final DateTime occurredAt;
  final String actionType;
  final String description;
  final String? actorName;
}

class ActivationPayment {
  const ActivationPayment({
    required this.status,
    required this.amountMinor,
    required this.currency,
    required this.isSimulated,
    this.failureReason,
    this.completedAt,
  });

  factory ActivationPayment.fromJson(Map<String, dynamic> json) =>
      ActivationPayment(
        status: json['status'] as String? ?? 'initiated',
        amountMinor: json['amount_minor'] as int? ?? 0,
        currency: json['currency'] as String? ?? 'KZT',
        isSimulated: json['is_simulated'] as bool? ?? true,
        failureReason: json['failure_reason'] as String?,
        completedAt: _date(json['completed_at']),
      );

  final String status;
  final int amountMinor;
  final String currency;
  final bool isSimulated;
  final String? failureReason;
  final DateTime? completedAt;
}

class ActivationChecklist {
  const ActivationChecklist({
    required this.profileComplete,
    required this.verified,
    required this.payoutAccountConnected,
    this.termsAccepted = false,
    this.termsVersion = '',
    this.termsUrl = '',
  });

  factory ActivationChecklist.fromJson(Map<String, dynamic> json) =>
      ActivationChecklist(
        profileComplete: json['profile_complete'] as bool? ?? false,
        verified: json['verified'] as bool? ?? false,
        payoutAccountConnected:
            json['payout_account_connected'] as bool? ?? false,
        termsAccepted: json['terms_accepted'] as bool? ?? false,
        termsVersion: json['terms_version'] as String? ?? '',
        termsUrl: json['terms_url'] as String? ?? '',
      );

  final bool profileComplete;
  final bool verified;
  final bool payoutAccountConnected;

  /// The current paid-event terms were accepted (SRS §3.2 step 5).
  final bool termsAccepted;
  final String termsVersion;
  final String termsUrl;

  bool get ready =>
      profileComplete && verified && payoutAccountConnected && termsAccepted;
}

class ActivationStatus {
  const ActivationStatus({
    required this.paidSalesActive,
    required this.feeMinor,
    required this.currency,
    required this.checklist,
    this.payment,
  });

  factory ActivationStatus.fromJson(Map<String, dynamic> json) =>
      ActivationStatus(
        paidSalesActive: json['paid_sales_active'] as bool? ?? false,
        feeMinor: json['fee_minor'] as int? ?? 0,
        currency: json['currency'] as String? ?? 'KZT',
        checklist: ActivationChecklist.fromJson(json),
        payment: json['activation_payment'] is Map<String, dynamic>
            ? ActivationPayment.fromJson(
                json['activation_payment'] as Map<String, dynamic>,
              )
            : null,
      );

  final bool paidSalesActive;
  final int feeMinor;
  final String currency;
  final ActivationChecklist checklist;
  final ActivationPayment? payment;
}

class OrganizerProfile {
  const OrganizerProfile({
    required this.id,
    required this.displayName,
    required this.verificationStatus,
    this.contactEmail,
    this.contactPhone,
  });

  factory OrganizerProfile.fromJson(Map<String, dynamic> json) =>
      OrganizerProfile(
        id: json['id'] as String,
        displayName: json['display_name'] as String? ?? '',
        contactEmail: json['contact_email'] as String?,
        contactPhone: json['contact_phone'] as String?,
        verificationStatus:
            json['verification_status'] as String? ?? 'unverified',
      );

  final String id;
  final String displayName;
  final String? contactEmail;
  final String? contactPhone;
  final String verificationStatus;

  bool get isVerified => verificationStatus == 'verified';
}

class PayoutAccount {
  const PayoutAccount({
    required this.id,
    required this.providerRef,
    required this.currency,
    required this.status,
  });

  factory PayoutAccount.fromJson(Map<String, dynamic> json) => PayoutAccount(
    id: json['id'] as String,
    providerRef: json['provider_ref'] as String? ?? '',
    currency: json['currency'] as String? ?? 'KZT',
    status: json['status'] as String? ?? 'pending',
  );

  final String id;
  final String providerRef;
  final String currency;
  final String status;
}
