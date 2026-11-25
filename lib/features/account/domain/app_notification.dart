import 'package:flutter/foundation.dart';

/// One in-app notification (`GET /me/notifications`).
@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.payload,
    required this.createdAt,
    this.readAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'] as String,
        type: json['type'] as String? ?? '',
        payload: Map<String, dynamic>.from(
          json['payload'] as Map? ?? const <String, dynamic>{},
        ),
        createdAt: DateTime.parse(json['created_at'] as String),
        readAt: json['read_at'] == null
            ? null
            : DateTime.parse(json['read_at'] as String),
      );

  final String id;
  final String type;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  String? _text(String key) {
    final value = payload[key];
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }

  /// Rendered email subject, e.g. "New reply: Refund question".
  String get title => _text('subject') ?? type.replaceAll('_', ' ');

  /// Short preview line when the notification carries one.
  String? get body => _text('preview');

  String? get caseId => _text('case_id');

  String? get orderId => _text('order_id');

  AppNotification markedRead(DateTime at) => AppNotification(
    id: id,
    type: type,
    payload: payload,
    createdAt: createdAt,
    readAt: readAt ?? at,
  );
}
