import 'package:flutter/foundation.dart';

import 'package:biletflow/features/attendee/domain/json_util.dart';

@immutable
class Seat {
  const Seat({
    required this.id,
    required this.number,
    required this.priceCategory,
    required this.isAccessible,
    required this.status,
  });

  factory Seat.fromJson(Map<String, dynamic> json) => Seat(
    id: json['id'] as String,
    number: json['seat_number'] as String? ?? '',
    priceCategory: json['price_category'] as String?,
    isAccessible: json['is_accessible'] as bool? ?? false,
    status: json['status'] as String? ?? 'available',
  );

  final String id;
  final String number;
  final String? priceCategory;
  final bool isAccessible;

  /// `available`, `held`, `mine` or `sold`.
  final String status;

  bool get isFree => status == 'available' || status == 'mine';
}

@immutable
class SeatRow {
  const SeatRow({required this.id, required this.label, required this.seats});

  factory SeatRow.fromJson(Map<String, dynamic> json) => SeatRow(
    id: json['id'] as String,
    label: json['label'] as String? ?? '',
    seats: [
      for (final s in (json['seats'] as List<dynamic>? ?? const []))
        Seat.fromJson(s as Map<String, dynamic>),
    ],
  );

  final String id;
  final String label;
  final List<Seat> seats;
}

@immutable
class SeatSection {
  const SeatSection({required this.id, required this.name, required this.rows});

  factory SeatSection.fromJson(Map<String, dynamic> json) => SeatSection(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    rows: [
      for (final r in (json['rows'] as List<dynamic>? ?? const []))
        SeatRow.fromJson(r as Map<String, dynamic>),
    ],
  );

  final String id;
  final String name;
  final List<SeatRow> rows;
}

@immutable
class SeatMap {
  const SeatMap({required this.venueName, required this.sections});

  factory SeatMap.fromJson(Map<String, dynamic> json) => SeatMap(
    venueName: json['venue_name'] as String? ?? '',
    sections: [
      for (final s in (json['sections'] as List<dynamic>? ?? const []))
        SeatSection.fromJson(s as Map<String, dynamic>),
    ],
  );

  final String venueName;
  final List<SeatSection> sections;
}

/// A seat chosen on the map, with the labels needed to show it.
@immutable
class SeatChoice {
  const SeatChoice({
    required this.seatId,
    required this.section,
    required this.row,
    required this.seat,
  });

  final String seatId;
  final String section;
  final String row;
  final String seat;

  String get label => '$section · $row · $seat';
}

@immutable
class SeatHold {
  const SeatHold({
    required this.id,
    required this.seatId,
    required this.expiresAt,
  });

  factory SeatHold.fromJson(Map<String, dynamic> json) => SeatHold(
    id: json['id'] as String,
    seatId: json['seat_id'] as String,
    expiresAt: parseInstant(json['expires_at'] as String),
  );

  final String id;
  final String seatId;
  final DateTime expiresAt;
}
