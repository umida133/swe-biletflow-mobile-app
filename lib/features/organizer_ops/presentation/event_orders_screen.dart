import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/features/organizer_ops/data/ops_repository.dart';
import 'package:biletflow/features/organizer_ops/domain/ops_models.dart';
import 'package:biletflow/features/organizer_ops/presentation/ops_common.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Orders of one event, with status filter, details and refunds.
class EventOrdersScreen extends ConsumerStatefulWidget {
  const EventOrdersScreen({required this.eventId, super.key});

  final String eventId;

  @override
  ConsumerState<EventOrdersScreen> createState() => _EventOrdersScreenState();
}

class _EventOrdersScreenState extends ConsumerState<EventOrdersScreen> {
  late final PagedLoader<EventOrder> _loader;
  String? _status;

  static const _filters = <String?, String>{
    null: 'All',
    'paid': 'Paid',
    'pending': 'Pending',
    'refunded': 'Refunded',
    'cancelled': 'Cancelled',
    'expired': 'Expired',
  };

  @override
  void initState() {
    super.initState();
    _loader = PagedLoader(_fetch)..reload();
  }

  Future<Paged<EventOrder>> _fetch(int offset) => ref
      .read(organizerOpsRepositoryProvider)
      .orders(widget.eventId, status: _status, offset: offset);

  @override
  void dispose() {
    _loader.dispose();
    super.dispose();
  }

  void _setStatus(String? status) {
    setState(() => _status = status);
    _loader.reload();
  }

  Future<void> _open(EventOrder order, String? timezone) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _OrderSheet(order: order, timezone: timezone),
    );
    if (changed == true) await _loader.reload();
  }

  @override
  Widget build(BuildContext context) {
    final timezone = ref
        .watch(opsEventProvider(widget.eventId))
        .asData
        ?.value
        .timezone;
    return Scaffold(
      appBar: AppBar(
        title: EventAppBarTitle(eventId: widget.eventId, title: 'Orders'),
        bottom: const BrandRule(),
      ),
      body: PagedListBody<EventOrder>(
        loader: _loader,
        emptyTitle: 'No orders yet',
        emptyMessage: 'Orders appear here as soon as people buy tickets.',
        header: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: FilterChipRow(
            options: _filters,
            selected: _status,
            onSelected: _setStatus,
          ),
        ),
        itemBuilder: (context, order) => _OrderCard(
          order: order,
          timezone: timezone,
          onTap: () => _open(order, timezone),
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap, this.timezone});

  final EventOrder order;
  final String? timezone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final buyer = order.buyerLabel;
    final tickets = order.items.length;
    return InfoCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  buyer ?? order.number,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              StatusPill(
                context.tr(orderStatusLabel(order.status)),
                tone: orderTone(order.status),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (order.buyerEmail != null && order.buyerEmail != buyer)
            Text(
              order.buyerEmail!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Brand.muted),
            ),
          Text(
            '${order.number} · $tickets ${context.tr(tickets == 1 ? 'ticket' : 'tickets')}',
            style: const TextStyle(color: Brand.muted),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  formatDateTime(order.createdAt, timezone),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Text(
                formatMoney(
                  order.totalMinor,
                  currency: order.currency,
                  free: context.tr('Free'),
                ),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OrderSheet extends ConsumerStatefulWidget {
  const _OrderSheet({required this.order, this.timezone});

  final EventOrder order;
  final String? timezone;

  @override
  ConsumerState<_OrderSheet> createState() => _OrderSheetState();
}

class _OrderSheetState extends ConsumerState<_OrderSheet> {
  bool _busy = false;

  Future<void> _refund() async {
    final order = widget.order;
    final free = order.isFree;
    final String? reason;
    if (free) {
      final ok = await confirmDialog(
        context,
        title: 'Cancel this registration?',
        message: 'The tickets are cancelled and the places are released.',
        confirmLabel: 'Cancel registration',
        destructive: true,
      );
      if (!ok) return;
      reason = null;
    } else {
      reason = await askText(
        context,
        title: 'Refund this order?',
        message: 'The full amount is returned (simulated). Tickets stop working and places are released.',
        label: 'Reason (optional)',
        confirmLabel: 'Refund',
        destructive: true,
      );
      if (reason == null) return;
    }
    setState(() => _busy = true);
    final repository = ref.read(organizerOpsRepositoryProvider);
    try {
      if (free) {
        await repository.cancelRegistration(order.id);
      } else {
        await repository.refundOrder(order.id, reason: reason);
      }
      if (!mounted) return;
      showMessage(
        context,
        free ? 'Registration cancelled.' : 'Order refunded.',
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    String money(int v) => formatMoney(
      v,
      currency: order.currency,
      free: '0 ${order.currency == 'KZT' ? '₸' : order.currency}',
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${context.tr('Order')} ${order.number}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                StatusPill(
                  context.tr(orderStatusLabel(order.status)),
                  tone: orderTone(order.status),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (order.buyerName != null)
              InfoRow(context.tr('Buyer'), order.buyerName!),
            if (order.buyerEmail != null)
              InfoRow(context.tr('Buyer email'), order.buyerEmail!),
            InfoRow(
              context.tr('Created'),
              formatDateTime(order.createdAt, widget.timezone),
            ),
            if (order.paidAt != null)
              InfoRow(
                context.tr('Paid'),
                formatDateTime(order.paidAt!, widget.timezone),
              ),
            if (order.promoCode != null)
              InfoRow(context.tr('Promo code'), order.promoCode!),
            const Divider(height: 28),
            for (final item in order.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.ticketTypeName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if (item.attendeeName != null ||
                              item.attendeeEmail != null)
                            Text(
                              [
                                ?item.attendeeName,
                                ?item.attendeeEmail,
                              ].join(' · '),
                              style: const TextStyle(color: Brand.muted),
                            ),
                          if (item.seatLabel(context.tr) != null)
                            Text(
                              item.seatLabel(context.tr)!,
                              style: const TextStyle(color: Brand.muted),
                            ),
                        ],
                      ),
                    ),
                    Text(money(item.unitPriceMinor)),
                  ],
                ),
              ),
            const Divider(height: 28),
            InfoRow(context.tr('Subtotal'), money(order.subtotalMinor)),
            if (order.discountMinor > 0)
              InfoRow(
                context.tr('Discount'),
                '- ${money(order.discountMinor)}',
              ),
            if (order.feesMinor > 0)
              InfoRow(context.tr('Fees'), money(order.feesMinor)),
            InfoRow(context.tr('Total'), money(order.totalMinor)),
            if (order.refundable) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _busy ? null : _refund,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.undo),
                label: Text(
                  context.tr(
                    order.isFree ? 'Cancel registration' : 'Refund order',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
