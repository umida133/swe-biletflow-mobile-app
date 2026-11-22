import 'package:flutter/foundation.dart';

/// A ticket holder for one event, as returned by attendee search.
@immutable
class Attendee {
  const Attendee({
    required this.ticketCode,
    required this.name,
    required this.ticketType,
    this.checkedIn = false,
  });

  factory Attendee.fromJson(Map<String, dynamic> json) {
    return Attendee(
      ticketCode: json['ticket_code'] as String,
      name: json['name'] as String,
      ticketType: json['ticket_type'] as String? ?? '',
      checkedIn: json['checked_in'] as bool? ?? false,
    );
  }

  final String ticketCode;
  final String name;
  final String ticketType;
  final bool checkedIn;
}
