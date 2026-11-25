import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/organizer/data/organizer_events_repository.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';
import 'package:biletflow/features/organizer/presentation/organizer_labels.dart';
import 'package:biletflow/features/organizer/presentation/organizer_providers.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Event overview: facts, analytics, lifecycle actions and sibling screens.
class OrganizerEventScreen extends ConsumerStatefulWidget {
  const OrganizerEventScreen({required this.eventId, super.key});

  final String eventId;

  @override
  ConsumerState<OrganizerEventScreen> createState() =>
      _OrganizerEventScreenState();
}

class _OrganizerEventScreenState extends ConsumerState<OrganizerEventScreen> {
  bool _busy = false;

  String get _id => widget.eventId;

  Future<void> _refresh() async {
    ref.invalidate(organizerEventProvider(_id));
    ref.invalidate(eventAnalyticsProvider(_id));
    try {
      await ref.read(organizerEventProvider(_id).future);
    } on Object {
      // The error view shows the failure and offers a retry.
    }
  }

  /// Runs a lifecycle call, refreshing the page and surfacing backend errors.
  Future<void> _run(
    Future<OrganizerEvent> Function(OrganizerEventsRepository repo) call, {
    required String done,
    void Function(OrganizerEvent result)? then,
  }) async {
    setState(() => _busy = true);
    try {
      final result = await call(ref.read(organizerEventsRepositoryProvider));
      ref.invalidate(organizerEventProvider(_id));
      ref.invalidate(eventAnalyticsProvider(_id));
      ref.invalidate(organizerSummaryProvider);
      if (!mounted) return;
      showMessage(context, done);
      then?.call(result);
    } on Object catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publish() async {
    final ok = await confirmDialog(
      context,
      title: 'Publish this event?',
      message: 'It becomes visible to attendees and tickets go on sale.',
      confirmLabel: 'Publish',
    );
    if (!ok || !mounted) return;
    await _run((r) => r.publish(_id), done: 'Event published.');
  }

  Future<void> _unpublish() async {
    final ok = await confirmDialog(
      context,
      title: 'Unpublish this event?',
      message: 'It goes back to draft and disappears from the catalog.',
      confirmLabel: 'Unpublish',
    );
    if (!ok || !mounted) return;
    await _run((r) => r.unpublish(_id), done: 'Event moved back to draft.');
  }

  Future<void> _cancel() async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('Cancel this event?')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('Attendees will be notified. This cannot be undone.'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reason,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: context.tr('Reason (optional)'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('Keep event')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Brand.danger),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr('Cancel event')),
          ),
        ],
      ),
    );
    final text = reason.text.trim();
    reason.dispose();
    if (ok != true || !mounted) return;
    await _run(
      (r) => r.cancel(_id, reason: text.isEmpty ? null : text),
      done: 'Event cancelled.',
    );
  }

  Future<void> _duplicate() async {
    await _run(
      (r) => r.duplicate(_id),
      done: 'Event duplicated.',
      then: (copy) => context.push(AppRoutes.organizerEvent(copy.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final event = ref.watch(organizerEventProvider(_id));
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Event overview')),
        bottom: const BrandRule(),
      ),
      body: AsyncBody<OrganizerEvent>(
        value: event,
        onRetry: () => ref.invalidate(organizerEventProvider(_id)),
        builder: (context, e) => RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            children: [
              _Header(event: e),
              const SizedBox(height: 12),
              _Actions(
                event: e,
                busy: _busy,
                onPublish: _publish,
                onUnpublish: _unpublish,
                onCancel: _cancel,
                onDuplicate: _duplicate,
              ),
              SectionTitle(context.tr('Analytics')),
              _AnalyticsSection(eventId: _id),
              SectionTitle(context.tr('Manage')),
              _ManageList(eventId: _id),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.event});

  final OrganizerEvent event;

  @override
  Widget build(BuildContext context) {
    final lifecycle = event.isCancelled
        ? null
        : lifecyclePill(context, event.lifecycle);
    final place = [
      event.locationName,
      event.locationAddress,
    ].whereType<String>().where((s) => s.isNotEmpty).join(', ');
    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              statusPill(context, event.status),
              ?lifecycle,
              if (event.isSuspended)
                StatusPill(context.tr('Suspended'), tone: PillTone.danger),
              StatusPill(visibilityLabel(context, event.visibility)),
            ],
          ),
          const SizedBox(height: 10),
          Text(event.title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 10),
          InfoRow(
            context.tr('Starts'),
            formatDateTime(event.startsAt, event.timezone),
          ),
          InfoRow(
            context.tr('Ends'),
            formatDateTime(event.endsAt, event.timezone),
          ),
          InfoRow(context.tr('Time zone'), event.timezone),
          if (place.isNotEmpty) InfoRow(context.tr('Venue'), place),
          InfoRow(
            context.tr('Category'),
            categoryLabel(context, event.category),
          ),
          InfoRow(context.tr('Capacity'), '${event.capacity}'),
          InfoRow(
            context.tr('Seating'),
            event.isAssigned
                ? context.tr('Assigned seats')
                : context.tr('General admission'),
          ),
          InfoRow(
            context.tr('Paid sales'),
            event.paidSalesActive
                ? context.tr('Active')
                : context.tr('Not active yet'),
          ),
          if (event.registrationOpensAt != null)
            InfoRow(
              context.tr('Registration opens'),
              formatDateTime(event.registrationOpensAt!, event.timezone),
            ),
          if (event.registrationClosesAt != null)
            InfoRow(
              context.tr('Registration closes'),
              formatDateTime(event.registrationClosesAt!, event.timezone),
            ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.event,
    required this.busy,
    required this.onPublish,
    required this.onUnpublish,
    required this.onCancel,
    required this.onDuplicate,
  });

  final OrganizerEvent event;
  final bool busy;
  final VoidCallback onPublish;
  final VoidCallback onUnpublish;
  final VoidCallback onCancel;
  final VoidCallback onDuplicate;

  @override
  Widget build(BuildContext context) {
    final id = event.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (event.isDraft)
          GradientButton(
            label: context.tr('Publish'),
            icon: Icons.rocket_launch_outlined,
            busy: busy,
            onPressed: onPublish,
          ),
        if (event.isDraft) const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!event.isCancelled)
              OutlinedButton.icon(
                onPressed: busy
                    ? null
                    : () => context.push(AppRoutes.organizerEditEvent(id)),
                icon: const Icon(Icons.edit_outlined),
                label: Text(context.tr('Edit')),
              ),
            OutlinedButton.icon(
              onPressed: () => context.push(AppRoutes.event(id)),
              icon: const Icon(Icons.visibility_outlined),
              label: Text(context.tr('Public preview')),
            ),
            OutlinedButton.icon(
              onPressed: busy ? null : onDuplicate,
              icon: const Icon(Icons.copy_outlined),
              label: Text(context.tr('Duplicate')),
            ),
            if (event.isPublished)
              OutlinedButton.icon(
                onPressed: busy ? null : onUnpublish,
                icon: const Icon(Icons.unpublished_outlined),
                label: Text(context.tr('Unpublish')),
              ),
            if (!event.isCancelled)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Brand.danger),
                onPressed: busy ? null : onCancel,
                icon: const Icon(Icons.cancel_outlined),
                label: Text(context.tr('Cancel event')),
              ),
          ],
        ),
      ],
    );
  }
}

class _ManageList extends StatelessWidget {
  const _ManageList({required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context) {
    final entries = <(IconData, String, String)>[
      (
        Icons.confirmation_number_outlined,
        'Ticket types',
        AppRoutes.organizerTickets(eventId),
      ),
      (
        Icons.receipt_long_outlined,
        'Orders',
        AppRoutes.organizerOrders(eventId),
      ),
      (
        Icons.people_outline,
        'Attendees',
        AppRoutes.organizerAttendees(eventId),
      ),
      (Icons.badge_outlined, 'Door staff', AppRoutes.organizerStaff(eventId)),
      (
        Icons.campaign_outlined,
        'Promo codes',
        AppRoutes.organizerCampaigns(eventId),
      ),
      (Icons.history, 'Timeline', AppRoutes.organizerTimeline(eventId)),
      (
        Icons.payments_outlined,
        'Paid sales',
        AppRoutes.organizerPaidSales(eventId),
      ),
    ];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (icon, label, route) in entries)
            ListTile(
              leading: Icon(icon, color: Brand.accentStrong),
              title: Text(context.tr(label)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(route),
            ),
        ],
      ),
    );
  }
}

class _AnalyticsSection extends ConsumerWidget {
  const _AnalyticsSection({required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analytics = ref.watch(eventAnalyticsProvider(eventId));
    return analytics.when(
      skipLoadingOnReload: true,
      loading: () => const SizedBox(height: 120, child: LoadingView()),
      error: (e, _) => SizedBox(
        height: 150,
        child: ErrorView(
          error: e,
          onRetry: () => ref.invalidate(eventAnalyticsProvider(eventId)),
        ),
      ),
      data: (a) => AnalyticsPanel(analytics: a),
    );
  }
}

/// Sales, revenue and check-in numbers with plain-container bars.
class AnalyticsPanel extends StatelessWidget {
  const AnalyticsPanel({required this.analytics, super.key});

  final EventAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final a = analytics;
    final cur = a.revenue.currency;
    String money(int v) => formatMoney(v, currency: cur, free: '0 ₸');
    final maxSold = a.byTicketType.fold<int>(
      1,
      (m, t) => t.sold > m ? t.sold : m,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${a.sold} / ${a.capacity} ${context.tr('tickets sold')}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Bar(fraction: a.capacity == 0 ? 0 : a.sold / a.capacity),
              const SizedBox(height: 8),
              Text(
                '${context.tr('Reserved')}: ${a.reserved} · ${context.tr('Remaining')}: ${a.remaining}',
                style: const TextStyle(color: Brand.muted),
              ),
            ],
          ),
        ),
        InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Revenue'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              InfoRow(context.tr('Gross'), money(a.revenue.grossMinor)),
              InfoRow(context.tr('Discounts'), money(a.revenue.discountsMinor)),
              InfoRow(context.tr('Refunds'), money(a.revenue.refundsMinor)),
              InfoRow(context.tr('Net'), money(a.revenue.netMinor)),
              Text(
                context.tr('Payments are simulated.'),
                style: const TextStyle(color: Brand.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Check-in'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Bar(fraction: a.issued == 0 ? 0 : a.checkedIn / a.issued),
              const SizedBox(height: 8),
              Text(
                '${a.checkedIn} / ${a.issued} ${context.tr('checked in')} (${a.checkedInPercent.toStringAsFixed(0)}%)',
                style: const TextStyle(color: Brand.muted),
              ),
            ],
          ),
        ),
        if (a.byTicketType.isNotEmpty)
          InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('Sales by ticket type'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                for (final t in a.byTicketType)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(t.name)),
                            Text(
                              '${t.sold} · ${money(t.revenueMinor)}',
                              style: const TextStyle(color: Brand.muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Bar(fraction: t.sold / maxSold),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A horizontal progress bar drawn with containers.
class Bar extends StatelessWidget {
  const Bar({required this.fraction, super.key});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    final f = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 10,
        color: Brand.pale,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: f,
          child: Container(
            decoration: const BoxDecoration(gradient: Brand.gradient),
          ),
        ),
      ),
    );
  }
}
