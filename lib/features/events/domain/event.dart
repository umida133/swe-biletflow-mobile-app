import 'package:flutter/foundation.dart';

enum EventPhase { active, upcoming, completed, cancelled }

/// An event whose tickets this device is allowed to verify.
@immutable
class Event {
  const Event({
    required this.id,
    required this.name,
    required this.venue,
    required this.startsAt,
    required this.ticketsIssued,
    required this.ticketsCheckedIn,
    this.phase = EventPhase.active,
    this.address = '',
    this.timezone = 'Asia/Almaty',
    this.canCheckIn = true,
    this.canUndo = true,
  });

  /// Parses `GET /me/assigned-events` items.
  factory Event.fromJson(Map<String, dynamic> json) => Event(
    id: json['id'] as String,
    name: (json['title'] ?? json['name']) as String,
    venue: (json['location_name'] ?? json['venue']) as String? ?? '',
    address: (json['location_address'] ?? json['address']) as String? ?? '',
    startsAt: DateTime.parse(json['starts_at'] as String),
    timezone: json['timezone'] as String? ?? 'Asia/Almaty',
    ticketsIssued: json['tickets_issued'] as int? ?? 0,
    ticketsCheckedIn:
        (json['checked_in'] ?? json['tickets_checked_in']) as int? ?? 0,
    canCheckIn: json['can_check_in'] as bool? ?? true,
    canUndo: json['can_undo'] as bool? ?? true,
    phase: EventPhase.values.firstWhere(
      (p) => p.name == (json['lifecycle'] ?? json['phase']),
      orElse: () => EventPhase.upcoming,
    ),
  );

  final String id;
  final String name;
  final String venue;
  final DateTime startsAt;
  final int ticketsIssued;
  final int ticketsCheckedIn;
  final EventPhase phase;
  final String address;
  final String timezone;

  /// Scanning is open now (server decides: published and not ended).
  final bool canCheckIn;

  /// This user may reverse check-ins for the event.
  final bool canUndo;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Event && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
