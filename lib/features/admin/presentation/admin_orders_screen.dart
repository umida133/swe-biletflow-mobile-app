import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/format/formatters.dart' show formatDateTime;
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/features/admin/presentation/admin_widgets.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// All orders, newest first. The API only filters by event id, which the
/// mobile UI does not expose.
class AdminOrdersScreen extends ConsumerWidget {
  const AdminOrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(adminRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Orders'))),
      body: AdminPagedList<AdminOrder>(
        queryKey: 'orders',
        fetch: (limit, offset) => repo.orders(limit: limit, offset: offset),
        emptyTitle: 'No orders yet.',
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
