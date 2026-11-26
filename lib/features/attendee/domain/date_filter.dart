import 'package:biletflow/core/format/formatters.dart';

/// Quick date filters of the Discover screen (same set as the web app).
enum DateFilter { any, today, week, month }

/// The `[from, to)` UTC instants of [filter], computed on the calendar of
/// [timezone] (Asia/Almaty by default). `null` for [DateFilter.any].
({DateTime from, DateTime to})? dateRangeFor(
  DateFilter filter,
  DateTime now, [
  String? timezone,
]) {
  if (filter == DateFilter.any) return null;
  final wall = inZone(now, timezone);
  final today = DateTime.utc(wall.year, wall.month, wall.day);
  final (DateTime start, DateTime end) = switch (filter) {
    DateFilter.today => (
      today,
      DateTime.utc(wall.year, wall.month, wall.day + 1),
    ),
    DateFilter.week => (
      DateTime.utc(wall.year, wall.month, wall.day - (wall.weekday - 1)),
      DateTime.utc(wall.year, wall.month, wall.day - (wall.weekday - 1) + 7),
    ),
    _ => (
      DateTime.utc(wall.year, wall.month),
      DateTime.utc(wall.year, wall.month + 1),
    ),
  };
  return (from: wallToUtc(start, timezone), to: wallToUtc(end, timezone));
}
