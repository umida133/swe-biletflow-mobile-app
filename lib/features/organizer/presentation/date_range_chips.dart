import 'package:flutter/material.dart';

import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/organizer/domain/date_range_filter.dart';

/// "All time / Last 7 days / Last 30 days / Custom range" chips. The ranges
/// are computed in [timezone] (the event's zone).
class DateRangeChips extends StatelessWidget {
  const DateRangeChips({
    required this.value,
    required this.timezone,
    required this.onChanged,
    super.key,
  });

  final DateRangeFilter value;
  final String timezone;
  final ValueChanged<DateRangeFilter> onChanged;

  Future<void> _pickCustom(BuildContext context) async {
    final now = DateTime.now();
    final from = value.from;
    final to = value.to;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5, 12, 31),
      initialDateRange: value.preset == RangePreset.custom
          ? DateTimeRange(
              start: DateUtils.dateOnly(inZone(from!, timezone)),
              end: DateUtils.dateOnly(inZone(to!, timezone)),
            )
          : null,
    );
    if (picked == null) return;
    onChanged(
      DateRangeFilter.custom(
        startDay: picked.start,
        endDay: picked.end,
        timezone: timezone,
      ),
    );
  }

  void _select(RangePreset preset) => onChanged(
    preset == RangePreset.all
        ? const DateRangeFilter()
        : DateRangeFilter.lastDays(
            preset,
            timezone: timezone,
            now: DateTime.now(),
          ),
  );

  @override
  Widget build(BuildContext context) {
    final customLabel = value.preset == RangePreset.custom
        ? '${formatDate(value.from!, timezone)} – ${formatDate(value.to!, timezone)}'
        : context.tr('Custom range');
    Widget chip(String label, RangePreset preset, VoidCallback onTap) =>
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(label),
            selected: value.preset == preset,
            onSelected: (_) => onTap(),
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip(
            context.tr('All time'),
            RangePreset.all,
            () => _select(RangePreset.all),
          ),
          chip(
            context.tr('Last 7 days'),
            RangePreset.last7,
            () => _select(RangePreset.last7),
          ),
          chip(
            context.tr('Last 30 days'),
            RangePreset.last30,
            () => _select(RangePreset.last30),
          ),
          chip(customLabel, RangePreset.custom, () => _pickCustom(context)),
        ],
      ),
    );
  }
}
