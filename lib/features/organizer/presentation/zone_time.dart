import 'package:flutter/material.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';

/// Zones offered in the event form (same list as the web app).
const eventTimeZones = <String>[
  'Asia/Almaty',
  'Asia/Tashkent',
  'Asia/Bishkek',
  'Europe/Moscow',
  'Europe/Istanbul',
  'Asia/Dubai',
];

const defaultTimeZone = 'Asia/Almaty';

/// Wall-clock fields typed by the user in [timezone] -> the real instant (UTC).
DateTime wallToInstant(DateTime wall, String timezone) =>
    wallToUtc(wall, timezone);

/// The instant as wall-clock fields (carried in a UTC [DateTime]) in [timezone].
DateTime instantToWall(DateTime instant, String timezone) =>
    inZone(instant, timezone);

/// Shows wall-clock fields as they are, without any zone conversion.
String formatWall(DateTime wall) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(wall.day)}.${two(wall.month)}.${wall.year} · ${two(wall.hour)}:${two(wall.minute)}';
}

/// A tappable field that picks a date then a time; the value is wall-clock.
class DateTimeField extends StatelessWidget {
  const DateTimeField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.optional = false,
    this.errorText,
    this.firstDate,
    super.key,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool optional;
  final String? errorText;
  final DateTime? firstDate;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    var first = DateUtils.dateOnly(firstDate ?? DateTime(now.year - 1));
    var last = DateUtils.dateOnly(DateTime(now.year + 6));
    final current = value;
    // An existing value always stays selectable; an empty field starts at the
    // nearest allowed day.
    if (current != null) {
      if (current.isBefore(first)) first = DateUtils.dateOnly(current);
      if (current.isAfter(last)) last = DateUtils.dateOnly(current);
    }
    final initial = current ?? now;
    final initialDate = DateUtils.dateOnly(
      initial.isBefore(first)
          ? first
          : initial.isAfter(last)
          ? last
          : initial,
    );
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: first,
      lastDate: last,
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return;
    onChanged(
      DateTime.utc(date.year, date.month, date.day, time.hour, time.minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = value;
    final text = v == null ? context.tr('Not set') : formatWall(v);
    return InkWell(
      borderRadius: BorderRadius.circular(Brand.radiusSm),
      onTap: () => _pick(context),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: context.tr(label),
          errorText: errorText == null ? null : context.tr(errorText!),
          suffixIcon: optional && v != null
              ? IconButton(
                  tooltip: context.tr('Clear'),
                  icon: const Icon(Icons.close),
                  onPressed: () => onChanged(null),
                )
              : const Icon(Icons.event_outlined),
        ),
        child: Text(
          text,
          style: TextStyle(color: v == null ? Brand.muted : Brand.ink),
        ),
      ),
    );
  }
}
