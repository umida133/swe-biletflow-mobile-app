import 'package:flutter/material.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/attendee/domain/ticket_models.dart';
import 'package:biletflow/features/attendee/presentation/widgets/status_pills.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// A ticket in "My tickets".
class TicketCard extends StatelessWidget {
  const TicketCard({required this.ticket, required this.onTap, super.key});

  final Ticket ticket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dim = ticket.isWithdrawn;
    return Opacity(
      opacity: dim ? 0.65 : 1,
      child: InfoCard(
        onTap: onTap,
        child: Row(
          children: [
            const Icon(Icons.confirmation_number_outlined, color: Brand.orange),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ticket.event.title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    formatDateTime(
                      ticket.event.startsAt,
                      ticket.event.timezone,
                    ),
                    style: const TextStyle(color: Brand.muted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      ticket.ticketTypeName,
                      ?ticket.seatLabel(context.tr),
                    ].join(' · '),
                    style: const TextStyle(color: Brand.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TicketStatusPill(ticket.status),
          ],
        ),
      ),
    );
  }
}
