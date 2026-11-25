/// Parses an ISO-8601 instant; a value without offset is read as UTC.
DateTime parseInstant(String raw) {
  final hasZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(raw);
  return DateTime.parse(hasZone ? raw : '${raw}Z').toUtc();
}

DateTime? parseInstantOrNull(Object? raw) =>
    raw is String ? parseInstant(raw) : null;
