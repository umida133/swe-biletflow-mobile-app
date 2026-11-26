import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/format/formatters.dart' show formatDateTime;
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/features/admin/presentation/admin_widgets.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// All orders, newest first, with search, status and date filters.
class AdminOrdersScreen extends ConsumerStatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  ConsumerState<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends ConsumerState<AdminOrdersScreen> {
  String _q = '';
  String? _status;
  AdminPeriod? _period;

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(adminRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Orders'))),
      body: AdminPagedList<AdminOrder>(
        queryKey: (_q, _status, _period),
        fetch: (limit, offset) => repo.orders(
          q: _q,
          status: _status,
          period: _period,
          limit: limit,
          offset: offset,
        ),
        emptyTitle: 'No orders match these filters.',
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminSearchField(
              hint: 'Buyer, event, promo code or order ID',
              initial: _q,
              onSubmitted: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 12),
            AdminFilterChips<String>(
              options: const [
                ('All statuses', null),
                ('Pending', 'pending'),
                ('Paid', 'paid'),
                ('Cancelled', 'cancelled'),
                ('Refunded', 'refunded'),
                ('Expired', 'expired'),
              ],
              selected: _status,
              onChanged: (v) => setState(() => _status = v),
            ),
            const SizedBox(height: 8),
            AdminDateFilter(
              period: _period,
              onChanged: (v) => setState(() => _period = v),
            ),
          ],
        ),
        itemBuilder: (context, order) => InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      order.eventTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  StatusPill(
                    context.tr(humanize(order.status)),
                    tone: orderStatusTone(order.status),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (order.buyerName != null) Text(order.buyerName!),
              if (order.buyerEmail != null)
                Text(
                  order.buyerEmail!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              Text(
                '${order.ticketCount} ${context.tr('tickets')}'
                '${order.createdAt == null ? '' : ' · ${formatDateTime(order.createdAt!)}'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Divider(height: 24),
              InfoRow(
                context.tr('Subtotal'),
                money(order.subtotalMinor, order.currency),
              ),
              if (order.discountMinor > 0)
                InfoRow(
                  context.tr('Discount'),
                  '-${money(order.discountMinor, order.currency)}'
                  '${order.promoCode == null ? '' : ' (${order.promoCode})'}',
                ),
              InfoRow(
                context.tr('Fees'),
                money(order.feesMinor, order.currency),
              ),
              InfoRow(
                context.tr('Total'),
                money(order.totalMinor, order.currency),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
