import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/organizer_ops/data/ops_repository.dart';
import 'package:biletflow/features/organizer_ops/domain/ops_models.dart';
import 'package:biletflow/features/organizer_ops/presentation/ops_common.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

final eventActivationProvider = FutureProvider.autoDispose
    .family<ActivationStatus, String>(
      (ref, eventId) =>
          ref.watch(organizerOpsRepositoryProvider).activation(eventId),
    );

/// Paid-sales activation of one event: requirements and the (simulated) fee.
class PaidSalesScreen extends ConsumerStatefulWidget {
  const PaidSalesScreen({required this.eventId, super.key});

  final String eventId;

  @override
  ConsumerState<PaidSalesScreen> createState() => _PaidSalesScreenState();
}

class _PaidSalesScreenState extends ConsumerState<PaidSalesScreen> {
  bool _busy = false;

  Future<void> _activate(ActivationStatus status) async {
    final ok = await confirmDialog(
      context,
      title: 'Activate paid sales?',
      message: context
          .tr(
            'This pays the activation fee of {fee}. The payment is simulated: no real money is charged.',
          )
          .replaceAll(
            '{fee}',
            formatMoney(status.feeMinor, currency: status.currency),
          ),
      confirmLabel: 'Pay and activate',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(organizerOpsRepositoryProvider)
          .activatePaidSales(widget.eventId);
      if (!mounted) return;
      ref.invalidate(eventActivationProvider(widget.eventId));
      showMessage(
        context,
        result.paidSalesActive
            ? 'Paid sales are active.'
            : 'The payment did not go through. You can try again.',
      );
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activation = ref.watch(eventActivationProvider(widget.eventId));
    return Scaffold(
      appBar: AppBar(
        title: EventAppBarTitle(eventId: widget.eventId, title: 'Paid sales'),
        bottom: const BrandRule(),
      ),
      body: RefreshIndicator(
        onRefresh: () async =>
            ref.refresh(eventActivationProvider(widget.eventId).future),
        child: AsyncBody<ActivationStatus>(
          value: activation,
          onRetry: () =>
              ref.invalidate(eventActivationProvider(widget.eventId)),
          builder: (context, status) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              InfoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.tr('Paid ticket sales'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        StatusPill(
                          context.tr(
                            status.paidSalesActive ? 'Active' : 'Not active',
                          ),
                          tone: status.paidSalesActive
                              ? PillTone.success
                              : PillTone.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        status.paidSalesActive
                            ? 'Buyers can purchase paid tickets for this event.'
                            : 'Free tickets work right away. To sell paid tickets, complete the requirements below and pay the activation fee.',
                      ),
                      style: const TextStyle(color: Brand.muted),
                    ),
                    const SizedBox(height: 8),
                    InfoRow(
                      context.tr('Activation fee'),
                      formatMoney(status.feeMinor, currency: status.currency),
                    ),
                  ],
                ),
              ),
              SectionTitle(context.tr('Requirements')),
              ActivationChecklistCard(checklist: status.checklist),
              if (!status.checklist.ready && !status.paidSalesActive)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: OutlinedButton.icon(
                    onPressed: () => context.push(AppRoutes.organizerProfile),
                    icon: const Icon(Icons.badge_outlined),
                    label: Text(context.tr('Open organizer profile')),
                  ),
                ),
              if (status.payment != null && !status.paidSalesActive) ...[
                SectionTitle(context.tr('Last payment attempt')),
                _PaymentCard(payment: status.payment!),
              ],
              if (!status.paidSalesActive) ...[
                const SizedBox(height: 20),
                InfoCard(
                  child: Row(
                    children: [
                      const Icon(Icons.science_outlined, color: Brand.info),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Demo mode: the activation payment is simulated and no real money moves.',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                GradientButton(
                  label: context.tr('Pay fee and activate'),
                  icon: Icons.lock_open,
                  busy: _busy,
                  onPressed: status.checklist.ready
                      ? () => _activate(status)
                      : null,
                ),
                if (!status.checklist.ready)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      context.tr('Complete all requirements to activate.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Brand.muted),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.payment});

  final ActivationPayment payment;

  @override
  Widget build(BuildContext context) {
    final failed = payment.status == 'failed';
    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  formatMoney(payment.amountMinor, currency: payment.currency),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              StatusPill(
                context.tr(
                  failed
                      ? 'Failed'
                      : payment.status == 'succeeded'
                      ? 'Succeeded'
                      : 'Pending',
                ),
                tone: failed
                    ? PillTone.danger
                    : payment.status == 'succeeded'
                    ? PillTone.success
                    : PillTone.warning,
              ),
            ],
          ),
          if (payment.failureReason != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                context.tr(payment.failureReason!),
                style: const TextStyle(color: Brand.danger),
              ),
            ),
          if (payment.isSimulated)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                context.tr('Simulated payment'),
                style: const TextStyle(color: Brand.muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// The three organizer requirements for selling paid tickets.
class ActivationChecklistCard extends StatelessWidget {
  const ActivationChecklistCard({required this.checklist, super.key});

  final ActivationChecklist checklist;

  @override
  Widget build(BuildContext context) => InfoCard(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Column(
      children: [
        _row(
          context,
          'Organizer profile is complete',
          checklist.profileComplete,
        ),
        _row(context, 'Organizer is verified', checklist.verified),
        _row(
          context,
          'Payout account is connected',
          checklist.payoutAccountConnected,
        ),
      ],
    ),
  );

  Widget _row(BuildContext context, String label, bool done) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      done ? Icons.check_circle : Icons.radio_button_unchecked,
      color: done ? Brand.success : Brand.muted,
    ),
    title: Text(context.tr(label)),
    trailing: Text(
      context.tr(done ? 'Done' : 'Missing'),
      style: TextStyle(color: done ? Brand.success : Brand.danger),
    ),
  );
}
