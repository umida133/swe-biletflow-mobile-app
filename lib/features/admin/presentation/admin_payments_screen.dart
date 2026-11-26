import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/format/formatters.dart' show formatDateTime;
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/features/admin/presentation/admin_widgets.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// A payment record card, shared by the payments and activations screens.
class AdminPaymentCard extends StatelessWidget {
  const AdminPaymentCard({required this.payment, super.key});

  final AdminPayment payment;

  @override
  Widget build(BuildContext context) => InfoCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                money(payment.amountMinor, payment.currency),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            StatusPill(
              context.tr(humanize(payment.status)),
              tone: paymentStatusTone(payment.status),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            StatusPill(
              context.tr(humanize(payment.purpose)),
              tone: PillTone.info,
            ),
            if (payment.isSimulated)
              StatusPill(context.tr('Simulated'), tone: PillTone.warning),
          ],
        ),
        const SizedBox(height: 8),
        if (payment.providerRef != null)
          InfoRow(context.tr('Reference'), payment.providerRef!),
        if (payment.failureReason != null)
          InfoRow(context.tr('Failure'), payment.failureReason!),
        if (payment.createdAt != null)
          InfoRow(context.tr('Created'), formatDateTime(payment.createdAt!)),
        if (payment.completedAt != null)
          InfoRow(
            context.tr('Completed'),
            formatDateTime(payment.completedAt!),
          ),
      ],
    ),
  );
}

class AdminPaymentsScreen extends ConsumerStatefulWidget {
  const AdminPaymentsScreen({super.key});

  @override
  ConsumerState<AdminPaymentsScreen> createState() =>
      _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends ConsumerState<AdminPaymentsScreen> {
  String _q = '';
  String? _purpose;
  String? _status;
  AdminPeriod? _period;

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(adminRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Payments'))),
      body: AdminPagedList<AdminPayment>(
        queryKey: (_q, _purpose, _status, _period),
        fetch: (limit, offset) => repo.payments(
          q: _q,
          purpose: _purpose,
          status: _status,
          period: _period,
          limit: limit,
          offset: offset,
        ),
        emptyTitle: 'No payments match these filters.',
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InfoCard(
              child: Row(
                children: [
                  const Icon(Icons.science_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      context.tr(
                        'Every payment here is a demonstration record. No real money moved.',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            AdminSearchField(
              hint: 'Payer, event, reference, payment or order ID',
              initial: _q,
              onSubmitted: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 12),
            AdminFilterChips<String>(
              options: const [
                ('All types', null),
                ('Ticket payment', 'ticket_purchase'),
                ('Activation fee', 'activation_fee'),
              ],
              selected: _purpose,
              onChanged: (v) => setState(() => _purpose = v),
            ),
            const SizedBox(height: 8),
            AdminFilterChips<String>(
              options: const [
                ('All statuses', null),
                ('Succeeded', 'succeeded'),
                ('Failed', 'failed'),
                ('Initiated', 'initiated'),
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
        itemBuilder: (context, payment) => AdminPaymentCard(payment: payment),
      ),
    );
  }
}

class AdminActivationsScreen extends ConsumerWidget {
  const AdminActivationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(adminRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Activations'))),
      body: AdminPagedList<AdminPayment>(
        queryKey: 'activations',
        fetch: (limit, offset) =>
            repo.activations(limit: limit, offset: offset),
        emptyTitle: 'No activation payments yet.',
        emptyMessage:
            'Organizers pay a one-time fee to start selling paid tickets.',
        itemBuilder: (context, payment) => AdminPaymentCard(payment: payment),
      ),
    );
  }
}
