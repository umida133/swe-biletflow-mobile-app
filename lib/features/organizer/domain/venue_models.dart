/// Predefined halls for assigned seating (`/venues`).
library;

List<T> _list<T>(Object? json, T Function(Map<String, dynamic>) parse) => [
  for (final e in (json as List<dynamic>? ?? const []))
    parse(e as Map<String, dynamic>),
];

class PriceCategoryCount {
  const PriceCategoryCount({required this.name, required this.seats});

  factory PriceCategoryCount.fromJson(Map<String, dynamic> json) =>
      PriceCategoryCount(
        name: json['name'] as String? ?? '',
        seats: json['seats'] as int? ?? 0,
      );

  final String name;
  final int seats;
}

class VenueSummary {
  const VenueSummary({
    required this.id,
    required this.name,
    required this.address,
    required this.city,
    required this.sections,
    required this.seatsTotal,
    required this.accessibleSeats,
    required this.priceCategories,
  });

  factory VenueSummary.fromJson(Map<String, dynamic> json) => VenueSummary(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    address: json['address'] as String?,
    city: json['city'] as String?,
    sections: json['sections'] as int? ?? 0,
    seatsTotal: json['seats_total'] as int? ?? 0,
    accessibleSeats: json['accessible_seats'] as int? ?? 0,
    priceCategories: _list(
      json['price_categories'],
      PriceCategoryCount.fromJson,
    ),
  );

  final String id;
  final String name;
  final String? address;
  final String? city;
  final int sections;
  final int seatsTotal;
  final int accessibleSeats;
  final List<PriceCategoryCount> priceCategories;

  /// Street address and city, without repeating a city the address names.
  String get fullAddress {
    final street = address ?? '';
    final town = city ?? '';
    if (town.isEmpty || street.contains(town)) return street;
    return street.isEmpty ? town : '$street, $town';
  }
}

class VenueSeat {
  const VenueSeat({
    required this.number,
    required this.priceCategory,
    required this.isAccessible,
  });

  factory VenueSeat.fromJson(Map<String, dynamic> json) => VenueSeat(
    number: json['seat_number'] as String? ?? '',
    priceCategory: json['price_category'] as String?,
    isAccessible: json['is_accessible'] as bool? ?? false,
  );

  final String number;
  final String? priceCategory;
  final bool isAccessible;
}

class VenueRow {
  const VenueRow({required this.label, required this.seats});

  factory VenueRow.fromJson(Map<String, dynamic> json) => VenueRow(
    label: json['label'] as String? ?? '',
    seats: _list(json['seats'], VenueSeat.fromJson),
  );

  final String label;
  final List<VenueSeat> seats;
}

class VenueSection {
  const VenueSection({required this.name, required this.rows});

  factory VenueSection.fromJson(Map<String, dynamic> json) => VenueSection(
    name: json['name'] as String? ?? '',
    rows: _list(json['rows'], VenueRow.fromJson),
  );

  final String name;
  final List<VenueRow> rows;

  int get seatCount => rows.fold(0, (sum, r) => sum + r.seats.length);
}

/// `GET /venues/{id}`: the summary plus the seat layout.
class VenueDetail {
  const VenueDetail({required this.summary, required this.layout});

  factory VenueDetail.fromJson(Map<String, dynamic> json) => VenueDetail(
    summary: VenueSummary.fromJson(json),
    layout: _list(json['layout'], VenueSection.fromJson),
  );

  final VenueSummary summary;
  final List<VenueSection> layout;
}
