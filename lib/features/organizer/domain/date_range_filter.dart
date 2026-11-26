import 'package:biletflow/core/format/formatters.dart';

enum RangePreset { all, last7, last30, custom }

/// A date window computed in an event's timezone and sent to the backend as
/// UTC `date_from` / `date_to`. Open ends are `null`.
class DateRangeFilter {
  const DateRangeFilter({this.preset = RangePreset.all, this.from, this.to});

  /// "Last 7 days" / "Last 30 days": from the start of the day (in
  /// [timezone]) that many days back, open-ended towards now.
  factory DateRangeFilter.lastDays(
    RangePreset preset, {
    required String timezone,
    required DateTime now,
  }) {
    assert(preset == RangePreset.last7 || preset == RangePreset.last30);
    final days = preset == RangePreset.last7 ? 7 : 30;
    final today = inZone(now, timezone);
    final start = DateTime.utc(today.year, today.month, today.day - (days - 1));
    return DateRangeFilter(preset: preset, from: wallToUtc(start, timezone));
  }

  /// Whole days [startDay]..[endDay] inclusive, read as wall dates in
  /// [timezone] (only year/month/day are used).
  factory DateRangeFilter.custom({
    required DateTime startDay,
    required DateTime endDay,
    required String timezone,
  }) {
    final start = DateTime.utc(startDay.year, startDay.month, startDay.day);
    final nextDay = DateTime.utc(endDay.year, endDay.month, endDay.day + 1);
    return DateRangeFilter(
      preset: RangePreset.custom,
      from: wallToUtc(start, timezone),
      to: wallToUtc(nextDay, timezone).subtract(const Duration(seconds: 1)),
    );
  }

  final RangePreset preset;
  final DateTime? from;
  final DateTime? to;

  /// `date_from` / `date_to` query entries (null when open).
  Map<String, Object?> get queryParams => {
    'date_from': from == null ? null : isoUtc(from!),
    'date_to': to == null ? null : isoUtc(to!),
  };

  @override
  bool operator ==(Object other) =>
      other is DateRangeFilter &&
      other.preset == preset &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(preset, from, to);
}
