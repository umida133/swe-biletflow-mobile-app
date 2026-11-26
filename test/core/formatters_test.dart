import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/format/formatters.dart';

void main() {
  test('Almaty is UTC+5 and unknown zones fall back to it', () {
    final noon = DateTime.utc(2026, 12, 9, 13);
    expect(inZone(noon, 'Asia/Almaty').hour, 18);
    expect(inZone(noon, 'Not/AZone').hour, 18);
    expect(inZone(noon).hour, 18);
  });

  test('plain UTC is not shifted to the default zone', () {
    expect(inZone(DateTime.utc(2026, 12, 9, 13), 'UTC').hour, 13);
    expect(wallToUtc(DateTime.utc(2026, 12, 9, 13), 'UTC').hour, 13);
  });

  test('zones with daylight saving follow the calendar', () {
    expect(inZone(DateTime.utc(2026, 1, 15, 12), 'Europe/London').hour, 12);
    expect(inZone(DateTime.utc(2026, 7, 15, 12), 'Europe/London').hour, 13);
    expect(inZone(DateTime.utc(2026, 1, 15, 12), 'America/New_York').hour, 7);
    expect(inZone(DateTime.utc(2026, 7, 15, 12), 'America/New_York').hour, 8);
  });

  test('wallToUtc is the inverse of inZone, also across DST', () {
    for (final zone in ['Asia/Almaty', 'Europe/London', 'America/New_York']) {
      for (final month in [1, 7]) {
        final instant = DateTime.utc(2026, month, 15, 12, 30);
        expect(wallToUtc(inZone(instant, zone), zone), instant, reason: zone);
      }
    }
  });

  test('formatDateTime shows the event zone', () {
    final instant = DateTime.utc(2026, 12, 9, 13);
    expect(formatDateTime(instant, 'Asia/Almaty'), '09.12.2026 · 18:00');
  });

  test('money formats minor units and parses typed amounts strictly', () {
    expect(formatMoney(0), 'Free');
    expect(formatMoney(1000000), '10 000 ₸');
    expect(formatMoney(150050), '1 500,50 ₸');
    expect(parseMoneyToMinor('10 000'), 1000000);
    expect(parseMoneyToMinor('1500,5'), 150050);
    expect(parseMoneyToMinor('0'), 0);
    for (final bad in ['', 'abc', 'Infinity', 'NaN', '1e9', '-5', '1.999']) {
      expect(parseMoneyToMinor(bad), isNull, reason: bad);
    }
  });
}
