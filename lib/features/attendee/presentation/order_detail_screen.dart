import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/attendee/data/orders_repository.dart';
import 'package:biletflow/features/attendee/domain/checkout_draft.dart';
import 'package:biletflow/features/attendee/domain/order_models.dart';
import 'package:biletflow/features/attendee/presentation/attendee_refresh.dart';
import 'package:biletflow/features/attendee/presentation/ticket_detail_screen.dart';
import 'package:biletflow/features/attendee/presentation/widgets/countdown_chip.dart';
import 'package:biletflow/features/attendee/presentation/widgets/status_pills.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

final orderProvider = FutureProvider.autoDispose.family<Order, String>(
  (ref, id) => ref.watch(ordersRepositoryProvider).get(id),
);

/// One order: items, totals and the actions its status allows.
class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({required this.orderId, super.key});

  final String orderId;

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  bool _busy = false;

  Future<void> _run(
    Future<Order> Function(OrdersRepository repo) action,
    String done,
  ) async {
    setState(() => _busy = true);
    try {
      await action(ref.read(ordersRepositoryProvider));
      ref
        ..invalidate(orderProvider(widget.orderId))
        ..invalidate(ticketProvider)
        ..read(ticketsRefreshProvider.notifier).bump();
      if (mounted) showMessage(context, done);
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelPending() async {
    final ok = await confirmDialog(
      context,
      title: 'Cancel this order?',
      message: 'Your reserved tickets will be released.',
      confirmLabel: 'Cancel order',
      destructive: true,
    );
    if (ok) {
      await _run((r) => r.cancelPending(widget.orderId), 'Order cancelled.');
    }
  }

  Future<void> _cancelRegistration() async {
    final ok = await confirmDialog(
      context,
      title: 'Cancel your registration?',
      message: 'Your tickets will be withdrawn and the places released.',
      confirmLabel: 'Cancel registration',
      destructive: true,
    );
    if (ok) {
      await _run(
        (r) => r.cancelRegistration(widget.orderId),
        'Registration cancelled.',
      );
    }
  }

  Future<void> _payNow(Order order) async {
    await context.push(
      AppRoutes.checkout(order.eventId),
      extra: CheckoutDraft.resume(order),
    );
    if (!mounted) return;
    ref
      ..invalidate(orderProvider(widget.orderId))
      ..read(ticketsRefreshProvider.notifier).bump();
  }

  void _help(Order order) => context.push(
    '${AppRoutes.supportNew}?event=${order.eventId}&order=${order.id}'
    '&kind=attendee&about=${Uri.encodeQueryComponent('${order.number} · ${order.eventTitle}')}',
  );

  @override
  Widget build(BuildContext context) {
    final order = ref.watch(orderProvider(widget.orderId));
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Order'))),
      body: AsyncBody<Order>(
        value: order,
        onRetry: () => ref.invalidate(orderProvider(widget.orderId)),
        builder: (context, o) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(orderProvider(widget.orderId)),
          child: _content(context, o),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, Order o) {
    final theme = Theme.of(context);
    String money(int v) =>
        formatMoney(v, currency: o.currency, free: context.tr('Free'));
    Widget row(String label, String value, {bool bold = false, Color? color}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontWeight: bold ? FontWeight.w700 : null,
                  color: color,
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontWeight: bold ? FontWeight.w700 : null,
                  color: color,
                ),
              ),
            ],
          ),
        );
    final firstTicket = o.items.where((i) => i.ticketId != null).firstOrNull;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(o.eventTitle, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 6),
        Row(
          children: [
            OrderStatusPill(o.status, isFree: o.isFree),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${context.tr('Order')} ${o.number} · ${formatDateTime(o.createdAt)}',
                style: const TextStyle(color: Brand.muted),
              ),
            ),
          ],
        ),
        if (o.isPending && o.reservedUntil != null) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: CountdownChip(
              deadline: o.reservedUntil!,
              label: 'Tickets held for',
              onExpired: () => ref.invalidate(orderProvider(widget.orderId)),
            ),
          ),
        ],
        SectionTitle(context.tr('Tickets')),
        for (final item in o.items)
          InfoCard(
            onTap: item.ticketId == null
                ? null
                : () => context.push(AppRoutes.ticket(item.ticketId!)),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.ticketTypeName,
                        style: theme.textTheme.titleMedium,
                      ),
                      if (item.attendeeName != null)
                        Text(
                          item.attendeeName!,
                          style: const TextStyle(color: Brand.muted),
                        ),
                      if (item.seatLabel != null)
                        Text(
                          '${context.tr('Seat')}: ${item.seatLabel}',
                          style: const TextStyle(color: Brand.muted),
                        ),
                    ],
                  ),
                ),
                Text(money(item.unitPriceMinor)),
                if (item.ticketId != null)
                  const Icon(Icons.chevron_right, color: Brand.muted),
              ],
            ),
          ),
        SectionTitle(context.tr('Summary')),
        InfoCard(
          child: Column(
            children: [
              row(context.tr('Subtotal'), money(o.subtotalMinor)),
              if (o.discountMinor > 0)
                row(
                  '${context.tr('Discount')}${o.promoCode == null ? '' : ' (${o.promoCode})'}',
                  '-${money(o.discountMinor)}',
                  color: Brand.success,
                ),
              if (o.feesMinor > 0) row(context.tr('Fees'), money(o.feesMinor)),
              row(context.tr('Total'), money(o.totalMinor), bold: true),
              if (o.paidAt != null)
                row(
                  context.tr(o.isFree ? 'Registered on' : 'Paid on'),
                  formatDateTime(o.paidAt!),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (o.isPaid && firstTicket != null)
          GradientButton(
            label: context.tr(
              o.items.length == 1 ? 'View ticket' : 'View tickets',
            ),
            icon: Icons.confirmation_number_outlined,
            onPressed: () => o.items.length == 1
                ? context.push(AppRoutes.ticket(firstTicket.ticketId!))
                : context.push(AppRoutes.tickets),
          ),
        if (o.isPending) ...[
          if (o.reservedUntil == null ||
              o.reservedUntil!.isAfter(DateTime.now())) ...[
            GradientButton(
              label: context.tr('Pay now'),
              icon: Icons.lock_outline,
              onPressed: _busy ? null : () => _payNow(o),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            context.tr(
              'Finish payment from the checkout screen, or cancel to release the tickets.',
            ),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : _cancelPending,
            child: Text(context.tr('Cancel order')),
          ),
        ],
        if (o.isPaid && o.isFree) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : _cancelRegistration,
            style: OutlinedButton.styleFrom(foregroundColor: Brand.danger),
            child: Text(context.tr('Cancel registration')),
          ),
        ],
        if (o.isPaid && !o.isFree) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => context.push(
              '${AppRoutes.supportNew}?event=${o.eventId}&order=${o.id}'
              '&kind=attendee&about=${Uri.encodeQueryComponent('${context.tr('Refund request')} · ${o.number} · ${o.eventTitle}')}',
            ),
            child: Text(context.tr('Request a refund')),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              context.tr(
                'Refunds are decided by the event organizer. Send them a request and you will be notified.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => _help(o),
          icon: const Icon(Icons.help_outline, size: 18),
          label: Text(context.tr('Get help')),
        ),
      ],
    );
  }
}
