import 'package:flutter/material.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/attendee/domain/seat_models.dart';

/// Fill and accent colour of each price category, by its position in
/// [SeatMap.categories].
const _categoryColors = <(Color, Color)>[
  (Color(0xFFE3EEFB), Color(0xFF1D5FA8)),
  (Color(0xFFE4F3E6), Color(0xFF2B6E36)),
  (Color(0xFFF1E7FA), Color(0xFF6E3A9E)),
  (Color(0xFFE0F2F1), Color(0xFF00695C)),
  (Color(0xFFFCE4EC), Color(0xFFA8245A)),
];

const _heldFill = Color(0xFFF1D9A6);

/// How a price category looks: a colour and, so that colour is never the only
/// cue (SRS 4.3.1), a short text symbol.
class _CategoryStyle {
  const _CategoryStyle(this.fill, this.accent, this.symbol);

  final Color fill;
  final Color accent;
  final String symbol;
}

/// The category's first letter, or its number when two share a letter.
Map<String, _CategoryStyle> _categoryStyles(List<String> categories) {
  String initial(String name) => name.isEmpty ? '' : name[0].toUpperCase();
  return {
    for (final (i, name) in categories.indexed)
      name: _CategoryStyle(
        _categoryColors[i % _categoryColors.length].$1,
        _categoryColors[i % _categoryColors.length].$2,
        categories.where((c) => initial(c) == initial(name)).length == 1
            ? initial(name)
            : '${i + 1}',
      ),
  };
}

String _categoryName(BuildContext context, String category) => context.tr(
  category.isEmpty
      ? category
      : '${category[0].toUpperCase()}${category.substring(1)}',
);

/// Icon that marks a seat which cannot be picked.
IconData? _statusIcon(String status) => switch (status) {
  'sold' => Icons.close,
  'held' => Icons.hourglass_empty,
  'mine' => Icons.person,
  _ => null,
};

String _statusText(String status) => switch (status) {
  'sold' => 'Sold',
  'held' => 'Held by someone checking out',
  'mine' => 'Already held by you',
  _ => 'Available',
};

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
    final styles = _categoryStyles(map.categories);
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
                            style: styles[seat.category]!,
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
        Text(context.tr('Price categories'), style: theme.textTheme.titleSmall),
        const SizedBox(height: 6),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final MapEntry(key: name, value: style) in styles.entries)
              _Legend(
                style.fill,
                style.accent,
                _categoryName(context, name),
                mark: Text(
                  style.symbol,
                  style: TextStyle(color: style.accent, fontSize: 11),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            _Legend(
              Brand.orange,
              Brand.orange,
              context.tr('Selected'),
              mark: const Icon(Icons.check, size: 13, color: Colors.white),
            ),
            for (final (status, color) in const [
              ('held', _heldFill),
              ('mine', _heldFill),
              ('sold', Brand.border),
            ])
              _Legend(
                color,
                color,
                context.tr(_statusText(status)),
                mark: Icon(_statusIcon(status), size: 13, color: Brand.ink),
              ),
            _Legend(
              Colors.white,
              Brand.border,
              context.tr('Wheelchair accessible'),
              mark: const Icon(Icons.accessible, size: 13, color: Brand.ink),
            ),
          ],
        ),
      ],
    );
  }
}

/// A seat: its number (with the wheelchair sign for accessible places) over
/// the price category symbol, or over the reason it cannot be picked.
class _SeatChip extends StatelessWidget {
  const _SeatChip({
    required this.seat,
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final Seat seat;
  final _CategoryStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final free = seat.isFree;
    final blocked = selected ? null : _statusIcon(seat.status);
    final (bg, border, fg) = selected
        ? (Brand.orange, Brand.orange, Colors.white)
        : free
        ? (style.fill, style.accent, Brand.ink)
        : seat.status == 'sold'
        ? (Brand.border, Brand.border, Brand.muted)
        : (_heldFill, _heldFill, Brand.ink);
    return Semantics(
      button: true,
      enabled: free,
      selected: selected,
      excludeSemantics: true,
      onTap: free ? onTap : null,
      label: [
        seat.number,
        _categoryName(context, seat.category),
        if (seat.isAccessible) context.tr('Wheelchair accessible'),
        if (!selected) context.tr(_statusText(seat.status)),
      ].join(', '),
      child: InkWell(
        key: ValueKey(seat.id),
        borderRadius: BorderRadius.circular(8),
        onTap: free || selected ? onTap : null,
        child: Container(
          width: 42,
          height: 44,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: bg,
            border: Border.all(color: border, width: selected ? 2 : 1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (seat.isAccessible)
                      Icon(Icons.accessible, size: 13, color: fg),
                    Text(
                      seat.number,
                      style: TextStyle(color: fg, fontSize: 12),
                    ),
                  ],
                ),
                if (blocked != null)
                  Icon(blocked, size: 13, color: fg)
                else
                  Text(
                    selected ? '✓ ${style.symbol}' : style.symbol,
                    style: TextStyle(
                      color: selected ? Colors.white : style.accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.fill, this.border, this.text, {required this.mark});

  final Color fill;
  final Color border;
  final String text;
  final Widget mark;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 18,
        height: 18,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(4),
        ),
        child: mark,
      ),
      const SizedBox(width: 6),
      Flexible(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
    ],
  );
}
