import 'package:flutter/material.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/attendee/domain/seat_models.dart';

/// Tap-to-select seat map: sections, rows and seat chips.
class SeatPicker extends StatelessWidget {
  const SeatPicker({
    required this.map,
    required this.selectedIds,
    required this.onToggle,
    super.key,
  });

  final SeatMap map;
  final Set<String> selectedIds;
  final void Function(SeatChoice choice) onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Brand.pale,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            context.tr('STAGE'),
            style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 2),
          ),
        ),
        for (final section in map.sections) ...[
          const SizedBox(height: 14),
          Text(section.name, style: theme.textTheme.titleMedium),
          for (final row in section.rows)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 44,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 9),
                      child: Text(
                        '${context.tr('Row')} ${row.label}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final seat in row.seats)
                          _SeatChip(
                            seat: seat,
                            selected: selectedIds.contains(seat.id),
                            onTap: () => onToggle(
                              SeatChoice(
                                seatId: seat.id,
                                section: section.name,
                                row: row.label,
                                seat: seat.number,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            _Legend(Colors.white, Brand.border, context.tr('Available')),
            _Legend(Brand.orange, Brand.orange, context.tr('Selected')),
            _Legend(
              const Color(0xFFF1D9A6),
              const Color(0xFFF1D9A6),
              context.tr('Held by someone checking out'),
            ),
            _Legend(Brand.border, Brand.border, context.tr('Sold')),
          ],
        ),
      ],
    );
  }
}

class _SeatChip extends StatelessWidget {
  const _SeatChip({
    required this.seat,
    required this.selected,
    required this.onTap,
  });

  final Seat seat;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final free = seat.isFree;
    final (bg, border, fg) = selected
        ? (Brand.orange, Brand.orange, Colors.white)
        : free
        ? (Colors.white, Brand.border, Brand.ink)
        : seat.status == 'held'
        ? (const Color(0xFFF1D9A6), const Color(0xFFF1D9A6), Brand.muted)
        : (Brand.border, Brand.border, Brand.muted);
    return Semantics(
      button: true,
      enabled: free,
      selected: selected,
      label:
          '${seat.number}${seat.isAccessible ? ', ${context.tr('Wheelchair accessible')}' : ''}',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: free ? onTap : null,
        child: Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(8),
          ),
          child: seat.isAccessible && !selected
              ? Icon(Icons.accessible, size: 18, color: fg)
              : Text(seat.number, style: TextStyle(color: fg, fontSize: 12)),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.fill, this.border, this.text);

  final Color fill;
  final Color border;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: fill,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
      const SizedBox(width: 6),
      Text(text, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
