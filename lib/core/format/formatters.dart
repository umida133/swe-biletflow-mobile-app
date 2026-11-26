/// Display formatting shared by every feature. The server stores UTC; events
/// carry an IANA timezone that the web app displays times in.
library;

import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _tzReady = false;

tz.Location _location(String? timezone) {
  if (!_tzReady) {
    tzdata.initializeTimeZones();
    _tzReady = true;
  }
  // The database does not list plain "UTC".
  if (timezone == 'UTC' || timezone == 'Etc/UTC') return tz.UTC;
  try {
    return tz.getLocation(timezone ?? defaultEventZone);
  } on Object {
    return tz.getLocation(defaultEventZone);
  }
}

/// Zone used when an event carries none (same default as the web app).
const defaultEventZone = 'Asia/Almaty';

String _two(int n) => n.toString().padLeft(2, '0');

/// The wall-clock time of [instant] in the IANA [timezone] (daylight saving
/// included), carried in a UTC [DateTime]. Unknown zones fall back to Almaty.
DateTime inZone(DateTime instant, [String? timezone]) {
  final local = tz.TZDateTime.from(instant.toUtc(), _location(timezone));
  return DateTime.utc(
    local.year,
    local.month,
    local.day,
    local.hour,
    local.minute,
    local.second,
  );
}

/// The reverse of [inZone]: wall-clock fields typed in [timezone] to the real
/// instant (UTC).
DateTime wallToUtc(DateTime wall, [String? timezone]) => tz.TZDateTime(
  _location(timezone),
  wall.year,
  wall.month,
  wall.day,
  wall.hour,
  wall.minute,
).toUtc();

String formatDate(DateTime instant, [String? timezone]) {
  final d = inZone(instant, timezone);
  return '${_two(d.day)}.${_two(d.month)}.${d.year}';
}

String formatTime(DateTime instant, [String? timezone]) {
  final d = inZone(instant, timezone);
  return '${_two(d.hour)}:${_two(d.minute)}';
}

String formatDateTime(DateTime instant, [String? timezone]) =>
    '${formatDate(instant, timezone)} · ${formatTime(instant, timezone)}';

/// `ISO 8601` for request bodies.
String isoUtc(DateTime d) => d.toUtc().toIso8601String();

/// Money arrives as an integer in minor units (tiyn); 0 reads as "Free".
String formatMoney(int minor, {String currency = 'KZT', String free = 'Free'}) {
  if (minor == 0) return free;
  final whole = minor ~/ 100;
  final cents = minor % 100;
  final digits = whole.abs().toString();
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(' ');
    grouped.write(digits[i]);
  }
  final symbol = currency == 'KZT' ? '₸' : currency;
  return '${minor < 0 ? '-' : ''}$grouped${cents == 0 ? '' : ',${_two(cents)}'} $symbol';
}

/// Parses a user-typed amount in tenge ("10 000" / "1500,50") to minor units.
/// Returns null for anything but digits with at most two decimals.
int? parseMoneyToMinor(String input) {
  final cleaned = input.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.');
  if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(cleaned)) return null;
  final parts = cleaned.split('.');
  final cents = parts.length == 1 ? 0 : int.parse(parts[1].padRight(2, '0'));
  return int.parse(parts[0]) * 100 + cents;
}

/// "Almaty Jazz Night" -> "AJ" for avatars.
String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}
