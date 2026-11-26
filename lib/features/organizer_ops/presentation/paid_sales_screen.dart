import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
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
              ActivationChecklistCard(
                checklist: status.checklist,
                onTermsChanged: () => ref.invalidate(eventActivationProvider),
              ),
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

/// The organizer requirements for selling paid tickets, including accepting
/// the paid-event terms.
class ActivationChecklistCard extends StatelessWidget {
  const ActivationChecklistCard({
    required this.checklist,
    required this.onTermsChanged,
    super.key,
  });

  final ActivationChecklist checklist;

  /// Called when the checklist has to be fetched again.
  final VoidCallback onTermsChanged;

  @override
  Widget build(BuildContext context) => InfoCard(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
        _row(context, 'Paid-event terms accepted', checklist.termsAccepted),
        _PaidTerms(
          // A new version has to be ticked again.
          key: ValueKey(checklist.termsVersion),
          checklist: checklist,
          onChanged: onTermsChanged,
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

/// Terms version, link to the text and, until accepted, the acceptance form.
class _PaidTerms extends ConsumerStatefulWidget {
  const _PaidTerms({
    required this.checklist,
    required this.onChanged,
    super.key,
  });

  final ActivationChecklist checklist;
  final VoidCallback onChanged;

  @override
  ConsumerState<_PaidTerms> createState() => _PaidTermsState();
}

class _PaidTermsState extends ConsumerState<_PaidTerms> {
  bool _agreed = false;
  bool _busy = false;

  Future<void> _read() async {
    final uri = Uri.tryParse(widget.checklist.termsUrl);
    var opened = false;
    try {
      opened =
          uri != null &&
          await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      // Reported below, like a refusal to open.
    }
    if (!opened && mounted) showMessage(context, 'Could not open the link.');
  }

  Future<void> _accept() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(organizerOpsRepositoryProvider)
          .acceptPaidTerms(widget.checklist.termsVersion);
      if (!mounted) return;
      showMessage(context, 'Terms accepted.');
      widget.onChanged();
    } on Object catch (error) {
      if (!mounted) return;
      showError(context, error);
      if (error is ApiException && error.code == 'terms_version_outdated') {
        widget.onChanged();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.checklist;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (c.termsVersion.isNotEmpty)
          Text(
            '${context.tr('Terms version')}: ${c.termsVersion}',
            style: const TextStyle(color: Brand.muted, fontSize: 13),
          ),
        if (c.termsUrl.isNotEmpty)
          TextButton.icon(
            onPressed: _read,
            icon: const Icon(Icons.open_in_new, size: 18),
            label: Text(context.tr('Read the paid-event terms')),
          ),
        if (!c.termsAccepted) ...[
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _agreed,
            onChanged: _busy
                ? null
                : (v) => setState(() => _agreed = v ?? false),
            title: Text(
              context.tr('I have read and accept the paid-event terms.'),
            ),
          ),
          OutlinedButton(
            onPressed: _agreed && !_busy ? _accept : null,
            child: Text(context.tr('Accept terms')),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
