import 'package:flutter/material.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/attendee/domain/event_models.dart';
import 'package:biletflow/features/attendee/presentation/widgets/event_cover.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Event card of the Discover list.
class EventCard extends StatelessWidget {
  const EventCard({required this.event, required this.onTap, super.key});

  final EventSummary event;
  final VoidCallback onTap;

  String _price(BuildContext context) {
    final min = event.minPriceMinor;
    if (min == null) return context.tr('Tickets coming soon');
    if (min == 0) return context.tr('Free');
    return '${context.tr('From')} ${formatMoney(min, currency: event.currency)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (pillLabel, tone) = switch (event.lifecycle) {
      _ when event.isCancelled => ('Cancelled', PillTone.danger),
      'active' => ('Happening now', PillTone.success),
      'completed' => ('Ended', PillTone.neutral),
      _ => ('Upcoming', PillTone.accent),
    };
    final cover = event.coverImageUrl;
    return InfoCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (cover != null) EventCover(cover),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (event.category != null && event.category!.isNotEmpty)
                      Text(
                        context.tr(_capitalize(event.category!)).toUpperCase(),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Brand.accentStrong,
                          letterSpacing: 0.8,
                        ),
                      ),
                    const Spacer(),
                    StatusPill(context.tr(pillLabel), tone: tone),
                  ],
                ),
                const SizedBox(height: 8),
                Text(event.title, style: theme.textTheme.titleLarge),
                const SizedBox(height: 10),
                _MetaRow(
                  Icons.calendar_today_outlined,
                  formatDateTime(event.startsAt, event.timezone),
                ),
                if (event.locationName != null &&
                    event.locationName!.isNotEmpty)
                  _MetaRow(Icons.place_outlined, event.locationName!),
                const SizedBox(height: 8),
                Text(
                  _price(context),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Brand.accentStrong,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _capitalize(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class _MetaRow extends StatelessWidget {
  const _MetaRow(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 3),
    child: Row(
      children: [
        Icon(icon, size: 16, color: Brand.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: Brand.muted),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );
}
