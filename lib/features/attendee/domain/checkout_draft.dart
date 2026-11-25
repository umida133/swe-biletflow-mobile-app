import 'package:flutter/foundation.dart';

import 'package:biletflow/features/attendee/domain/order_models.dart';

/// One ticket type the buyer picked.
@immutable
class DraftLine {
  const DraftLine({
    required this.ticketTypeId,
    required this.name,
    required this.quantity,
    required this.unitPriceMinor,
  });

  final String ticketTypeId;
  final String name;
  final int quantity;
  final int unitPriceMinor;

  int get subtotalMinor => quantity * unitPriceMinor;
}

/// A seat held for the buyer, shown in the checkout summary.
@immutable
class DraftSeat {
  const DraftSeat({required this.holdId, required this.label});

  final String holdId;
  final String label;
}

/// Everything the event page hands to checkout. Prices here are only for
/// display; the order is priced by the server.
@immutable
class CheckoutDraft {
  const CheckoutDraft({
    required this.eventId,
    required this.eventTitle,
    required this.lines,
    this.currency = 'KZT',
    this.promoCode,
    this.promoDiscountMinor = 0,
    this.seats = const [],
    this.resumeOrder,
  });

  /// Payment-only draft for an order that is already pending.
  factory CheckoutDraft.resume(Order order) {
    final lines = <String, DraftLine>{};
    for (final item in order.items) {
      final line = lines[item.ticketTypeId];
      lines[item.ticketTypeId] = DraftLine(
        ticketTypeId: item.ticketTypeId,
        name: item.ticketTypeName,
        quantity: (line?.quantity ?? 0) + 1,
        unitPriceMinor: item.unitPriceMinor,
      );
    }
    return CheckoutDraft(
      eventId: order.eventId,
      eventTitle: order.eventTitle,
      lines: lines.values.toList(),
      currency: order.currency,
      promoCode: order.promoCode,
      promoDiscountMinor: order.discountMinor,
      seats: [
        for (final item in order.items)
          if (item.seatLabel != null)
            DraftSeat(holdId: item.id, label: item.seatLabel!),
      ],
      resumeOrder: order,
    );
  }

  final String eventId;
  final String eventTitle;
  final List<DraftLine> lines;
  final String currency;
  final String? promoCode;
  final int promoDiscountMinor;

  /// Set when checkout continues an existing pending order.
  final Order? resumeOrder;

  /// Held seats (assigned seating only), one per ticket in line order.
  final List<DraftSeat> seats;

  List<String> get seatHoldIds => [for (final s in seats) s.holdId];

  int get ticketCount => lines.fold(0, (sum, l) => sum + l.quantity);

  int get subtotalMinor => lines.fold(0, (sum, l) => sum + l.subtotalMinor);

  int get estimatedTotalMinor => subtotalMinor - promoDiscountMinor;
}

/// What checkout tells the event page when it closes.
enum CheckoutOutcome {
  /// The order was cancelled or expired; the seat holds are gone.
  orderEnded,

  /// The server no longer knows the seat holds; the seat map is stale.
  holdsLost,
}
