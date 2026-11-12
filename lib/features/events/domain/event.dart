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
  });

  factory Event.fromJson(Map<String, dynamic> json) => Event(
    id: json['id'] as String,
    name: json['name'] as String,
    venue: json['venue'] as String? ?? '',
    startsAt: DateTime.parse(json['starts_at'] as String),
    ticketsIssued: json['tickets_issued'] as int? ?? 0,
    ticketsCheckedIn: json['tickets_checked_in'] as int? ?? 0,
    address: json['address'] as String? ?? '',
    phase: EventPhase.values.firstWhere(
      (p) => p.name == json['phase'],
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

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Event && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
