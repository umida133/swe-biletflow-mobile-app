import 'package:flutter/foundation.dart';

import 'package:biletflow/core/router/app_routes.dart';

final _linkId = RegExp(r'^[A-Za-z0-9-]+$');

/// Maps `biletflow://app/<web path>` to a route; null for any path the app has
/// no screen for.
String? _routeOfLink(String? link) {
  final uri = link == null ? null : Uri.tryParse(link);
  if (uri == null || uri.scheme != 'biletflow' || uri.host != 'app') {
    return null;
  }
  // Invalid percent-escapes only surface when the segments are decoded.
  final List<String> segments;
  try {
    segments = [
      for (final s in uri.pathSegments)
        if (s.isNotEmpty) s,
    ];
  } on FormatException {
    return null;
  }
  if (segments case ['me', 'orders']) return AppRoutes.orders;
  if (segments case [final page, final id]
      when id != 'new' && _linkId.hasMatch(id)) {
    return switch (page) {
      'events' =>
        '${AppRoutes.event(id)}${uri.hasQuery ? '?${uri.query}' : ''}',
      'orders' => AppRoutes.order(id),
      'tickets' => AppRoutes.ticket(id),
      'support' => AppRoutes.supportCase(id),
      _ => null,
    };
  }
  return null;
}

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

  /// The in-app location a tap opens: the page of the payload's `app_link`,
  /// else the support case or order it names. Null when there is none.
  String? get route {
    final linked = _routeOfLink(_text('app_link'));
    if (linked != null) return linked;
    final caseId = _text('case_id');
    if (caseId != null) return AppRoutes.supportCase(caseId);
    final orderId = _text('order_id');
    return orderId == null ? null : AppRoutes.order(orderId);
  }

  AppNotification markedRead(DateTime at) => AppNotification(
    id: id,
    type: type,
    payload: payload,
    createdAt: createdAt,
    readAt: readAt ?? at,
  );
}
