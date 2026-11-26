import 'package:flutter/foundation.dart';

/// `SupportCategory` of the backend.
enum SupportCategory {
  ticketDelivery('ticket_delivery', 'Ticket delivery'),
  payment('payment', 'Payment'),
  refund('refund', 'Refund'),
  seating('seating', 'Seating'),
  eventInfo('event_info', 'Event information'),
  checkin('checkin', 'Check-in'),
  account('account', 'Account'),
  technical('technical', 'Technical problem');

  const SupportCategory(this.api, this.label);

  final String api;
  final String label;

  static SupportCategory parse(String? raw) => SupportCategory.values
      .firstWhere((c) => c.api == raw, orElse: () => SupportCategory.technical);
}

/// `SupportStatus` of the backend.
enum SupportStatus {
  open('open', 'Open'),
  inProgress('in_progress', 'In progress'),
  waitingCustomer('waiting_customer', 'Waiting for customer'),
  resolved('resolved', 'Resolved');

  const SupportStatus(this.api, this.label);

  final String api;
  final String label;

  static SupportStatus parse(String? raw) => SupportStatus.values.firstWhere(
    (s) => s.api == raw,
    orElse: () => SupportStatus.open,
  );
}

DateTime? _date(Object? raw) =>
    raw == null ? null : DateTime.parse(raw as String);

@immutable
class SupportMessage {
  const SupportMessage({
    required this.id,
    required this.senderUserId,
    required this.senderName,
    required this.body,
    required this.sentAt,
  });

  factory SupportMessage.fromJson(Map<String, dynamic> json) => SupportMessage(
    id: json['id'] as String,
    senderUserId: json['sender_user_id'] as String,
    senderName: json['sender_name'] as String? ?? '',
    body: json['body'] as String? ?? '',
    sentAt: DateTime.parse(json['sent_at'] as String),
  );

  final String id;
  final String senderUserId;
  final String senderName;
  final String body;
  final DateTime sentAt;
}

@immutable
class SupportCase {
  const SupportCase({
    required this.id,
    required this.openedByUserId,
    required this.kind,
    required this.category,
    required this.subject,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.requesterName,
    this.requesterEmail,
    this.eventTitle,
    this.eventId,
    this.orderId,
    this.ticketId,
    this.assignedToUserId,
    this.resolvedAt,
    this.messages = const [],
  });

  factory SupportCase.fromJson(Map<String, dynamic> json) => SupportCase(
    id: json['id'] as String,
    openedByUserId: json['opened_by_user_id'] as String,
    kind: json['kind'] as String? ?? 'attendee',
    category: SupportCategory.parse(json['category'] as String?),
    subject: json['subject'] as String? ?? '',
    status: SupportStatus.parse(json['status'] as String?),
    requesterName: json['requester_name'] as String?,
    requesterEmail: json['requester_email'] as String?,
    eventTitle: json['event_title'] as String?,
    eventId: json['event_id'] as String?,
    orderId: json['order_id'] as String?,
    ticketId: json['ticket_id'] as String?,
    assignedToUserId: json['assigned_to_user_id'] as String?,
    createdAt: DateTime.parse(json['created_at'] as String),
    updatedAt: DateTime.parse(json['updated_at'] as String),
    resolvedAt: _date(json['resolved_at']),
    messages: [
      for (final m in (json['messages'] as List<dynamic>? ?? const []))
        SupportMessage.fromJson(m as Map<String, dynamic>),
    ],
  );

  final String id;
  final String openedByUserId;
  final String kind;
  final SupportCategory category;
  final String subject;
  final SupportStatus status;
  final String? requesterName;
  final String? requesterEmail;
  final String? eventTitle;
  final String? eventId;
  final String? orderId;
  final String? ticketId;
  final String? assignedToUserId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? resolvedAt;
  final List<SupportMessage> messages;

  bool get isResolved => status == SupportStatus.resolved;

  /// "Name · email" of the person who opened the case, when known.
  String? get requesterLine {
    final parts = [?requesterName, ?requesterEmail];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  SupportCase copyWith({
    SupportStatus? status,
    List<SupportMessage>? messages,
    DateTime? updatedAt,
  }) => SupportCase(
    id: id,
    openedByUserId: openedByUserId,
    kind: kind,
    category: category,
    subject: subject,
    status: status ?? this.status,
    requesterName: requesterName,
    requesterEmail: requesterEmail,
    eventTitle: eventTitle,
    eventId: eventId,
    orderId: orderId,
    ticketId: ticketId,
    assignedToUserId: assignedToUserId,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    resolvedAt: resolvedAt,
    messages: messages ?? this.messages,
  );
}
