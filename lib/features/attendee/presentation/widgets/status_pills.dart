import 'package:flutter/material.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Pill for a ticket status (`valid`, `checked_in`, `cancelled`, `refunded`).
class TicketStatusPill extends StatelessWidget {
  const TicketStatusPill(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = switch (status) {
      'valid' => ('Valid', PillTone.success),
      'checked_in' => ('Checked in', PillTone.info),
      'cancelled' => ('Cancelled', PillTone.danger),
      'refunded' => ('Refunded', PillTone.warning),
      _ => (status, PillTone.neutral),
    };
    return StatusPill(context.tr(label), tone: tone);
  }
}

/// Pill for an order status (`pending`, `paid`, `cancelled`, `refunded`, `expired`).
class OrderStatusPill extends StatelessWidget {
  const OrderStatusPill(this.status, {this.isFree = false, super.key});

  final String status;

  /// A paid free order is a registration, not a payment.
  final bool isFree;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = switch (status) {
      'paid' => (isFree ? 'Registered' : 'Paid', PillTone.success),
      'pending' => ('Awaiting payment', PillTone.warning),
      'cancelled' => ('Cancelled', PillTone.danger),
      'refunded' => ('Refunded', PillTone.warning),
      'expired' => ('Expired', PillTone.neutral),
      _ => (status, PillTone.neutral),
    };
    return StatusPill(context.tr(label), tone: tone);
  }
}
