DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// A user as seen by a platform admin (`AdminUserRead`).
class AdminUser {
  const AdminUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.status,
    required this.roles,
    required this.emailVerified,
    required this.suspendedReason,
    required this.createdAt,
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
    id: json['id'] as String,
    email: json['email'] as String? ?? '',
    fullName: json['full_name'] as String? ?? '',
    status: json['status'] as String? ?? 'active',
    roles: [for (final r in json['roles'] as List<dynamic>? ?? []) '$r'],
    emailVerified: json['email_verified'] as bool? ?? false,
    suspendedReason: json['suspended_reason'] as String?,
    createdAt: _date(json['created_at']),
  );

  final String id;
  final String email;
  final String fullName;
  final String status;
  final List<String> roles;
  final bool emailVerified;
  final String? suspendedReason;
  final DateTime? createdAt;

  bool get isSuspended => status == 'suspended';
  bool get isAdmin => roles.contains('platform_admin');
}

/// An event as seen by a platform admin (`AdminEventRead`).
class AdminEvent {
  const AdminEvent({
    required this.id,
    required this.title,
    required this.organizerName,
    required this.status,
    required this.startsAt,
    required this.paidSalesActive,
    required this.suspendedAt,
    required this.suspendedReason,
  });

  factory AdminEvent.fromJson(Map<String, dynamic> json) => AdminEvent(
    id: json['id'] as String,
    title: json['title'] as String? ?? '',
    organizerName: json['organizer_name'] as String? ?? '',
    status: json['status'] as String? ?? 'draft',
    startsAt: _date(json['starts_at']),
    paidSalesActive: json['paid_sales_active'] as bool? ?? false,
    suspendedAt: _date(json['suspended_at']),
    suspendedReason: json['suspended_reason'] as String?,
  );

  final String id;
  final String title;
  final String organizerName;
  final String status;
  final DateTime? startsAt;
  final bool paidSalesActive;
  final DateTime? suspendedAt;
  final String? suspendedReason;

  bool get isSuspended => suspendedAt != null;
}

/// An order row (`OrderRead`), reduced to what the admin lists show.
class AdminOrder {
  const AdminOrder({
    required this.id,
    required this.eventTitle,
    required this.status,
    required this.currency,
    required this.subtotalMinor,
    required this.discountMinor,
    required this.feesMinor,
    required this.totalMinor,
    required this.promoCode,
    required this.ticketCount,
    required this.paidAt,
    required this.createdAt,
  });

  factory AdminOrder.fromJson(Map<String, dynamic> json) => AdminOrder(
    id: json['id'] as String,
    eventTitle: json['event_title'] as String? ?? '',
    status: json['status'] as String? ?? 'pending',
    currency: json['currency'] as String? ?? 'KZT',
    subtotalMinor: json['subtotal_minor'] as int? ?? 0,
    discountMinor: json['discount_minor'] as int? ?? 0,
    feesMinor: json['fees_minor'] as int? ?? 0,
    totalMinor: json['total_minor'] as int? ?? 0,
    promoCode: json['promo_code'] as String?,
    ticketCount: (json['items'] as List<dynamic>? ?? const []).length,
    paidAt: _date(json['paid_at']),
    createdAt: _date(json['created_at']),
  );

  final String id;
  final String eventTitle;
  final String status;
  final String currency;
  final int subtotalMinor;
  final int discountMinor;
  final int feesMinor;
  final int totalMinor;
  final String? promoCode;
  final int ticketCount;
  final DateTime? paidAt;
  final DateTime? createdAt;
}

/// A payment row (`PaymentRead`). Every payment is simulated for now.
class AdminPayment {
  const AdminPayment({
    required this.id,
    required this.orderId,
    required this.eventId,
    required this.purpose,
    required this.amountMinor,
    required this.currency,
    required this.status,
    required this.providerRef,
    required this.failureReason,
    required this.isSimulated,
    required this.createdAt,
    required this.completedAt,
  });

  factory AdminPayment.fromJson(Map<String, dynamic> json) => AdminPayment(
    id: json['id'] as String,
    orderId: json['order_id'] as String?,
    eventId: json['event_id'] as String?,
    purpose: json['purpose'] as String? ?? 'ticket_purchase',
    amountMinor: json['amount_minor'] as int? ?? 0,
    currency: json['currency'] as String? ?? 'KZT',
    status: json['status'] as String? ?? 'initiated',
    providerRef: json['provider_ref'] as String?,
    failureReason: json['failure_reason'] as String?,
    isSimulated: json['is_simulated'] as bool? ?? true,
    createdAt: _date(json['created_at']),
    completedAt: _date(json['completed_at']),
  );

  final String id;
  final String? orderId;
  final String? eventId;
  final String purpose;
  final int amountMinor;
  final String currency;
  final String status;
  final String? providerRef;
  final String? failureReason;
  final bool isSimulated;
  final DateTime? createdAt;
  final DateTime? completedAt;
}

/// `PlatformSettingsRead`.
class PlatformSettings {
  const PlatformSettings({
    required this.activationFeeMinor,
    required this.currency,
  });

  factory PlatformSettings.fromJson(Map<String, dynamic> json) =>
      PlatformSettings(
        activationFeeMinor: json['activation_fee_minor'] as int? ?? 0,
        currency: json['currency'] as String? ?? 'KZT',
      );

  final int activationFeeMinor;
  final String currency;
}
