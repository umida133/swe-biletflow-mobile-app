import 'package:flutter/material.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/organizer/domain/analytics_query.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';
import 'package:biletflow/features/organizer/presentation/date_range_chips.dart';

/// Date range chips plus a ticket type dropdown for the event analytics.
class AnalyticsFilterBar extends StatelessWidget {
  const AnalyticsFilterBar({
    required this.query,
    required this.timezone,
    required this.ticketTypes,
    required this.onChanged,
    super.key,
  });

  final AnalyticsQuery query;
  final String timezone;
  final List<OrganizerTicketType> ticketTypes;
  final ValueChanged<AnalyticsQuery> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = ticketTypes.any((t) => t.id == query.ticketTypeId)
        ? query.ticketTypeId
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DateRangeChips(
          value: query.range,
          timezone: timezone,
          onChanged: (range) => onChanged(query.withRange(range)),
        ),
        if (ticketTypes.isNotEmpty) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<String?>(
            key: ValueKey(selected),
            initialValue: selected,
            isExpanded: true,
            decoration: InputDecoration(labelText: context.tr('Ticket type')),
            items: [
              DropdownMenuItem<String?>(
                child: Text(context.tr('All ticket types')),
              ),
              for (final t in ticketTypes)
                DropdownMenuItem<String?>(
                  value: t.id,
                  child: Text(t.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (id) => onChanged(query.withTicketType(id)),
          ),
        ],
      ],
    );
  }
}
