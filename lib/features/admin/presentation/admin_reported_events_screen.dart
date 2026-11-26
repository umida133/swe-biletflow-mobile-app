import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart' show formatDateTime;
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/account/data/support_repository.dart';
import 'package:biletflow/features/account/domain/support_models.dart';
import 'package:biletflow/features/account/presentation/support_widgets.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/features/admin/presentation/admin_widgets.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Events people opened support cases about, most open cases first, with the
/// cases and the sales suspension one tap away.
class AdminReportedEventsScreen extends ConsumerStatefulWidget {
  const AdminReportedEventsScreen({super.key});

  @override
  ConsumerState<AdminReportedEventsScreen> createState() =>
      _AdminReportedEventsScreenState();
}

class _AdminReportedEventsScreenState
    extends ConsumerState<AdminReportedEventsScreen> {
  final _list = GlobalKey<AdminPagedListState<ReportedEvent>>();
  String _q = '';
  bool _onlyOpen = true;
  AdminPeriod? _period;
  String? _busyId;

  Future<void> _toggle(ReportedEvent event) => toggleEventSuspension(
    context,
    ref.read(adminRepositoryProvider),
    eventId: event.eventId,
    title: event.title,
    suspended: event.suspended,
    onBusy: (busy) => setState(() => _busyId = busy ? event.eventId : null),
    onDone: () async => _list.currentState?.reload(),
  );

  Future<void> _showCases(ReportedEvent event) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _EventCasesSheet(event: event),
    );
    // Cases may have been resolved from the sheet.
    if (mounted) await _list.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(adminRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Reported events'))),
      body: AdminPagedList<ReportedEvent>(
        key: _list,
        queryKey: (_q, _onlyOpen, _period),
        fetch: (limit, offset) => repo.reportedEvents(
          q: _q,
          onlyOpen: _onlyOpen,
          period: _period,
          limit: limit,
          offset: offset,
        ),
        emptyTitle: 'No reported events.',
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminSearchField(
              hint: 'Search by title or organizer',
              initial: _q,
              onSubmitted: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 12),
            FilterChip(
              label: Text(context.tr('Open cases only')),
              selected: _onlyOpen,
              onSelected: (v) => setState(() => _onlyOpen = v),
            ),
            const SizedBox(height: 8),
            AdminDateFilter(
              period: _period,
              onChanged: (v) => setState(() => _period = v),
            ),
          ],
        ),
        itemBuilder: (context, event) => _ReportedEventCard(
          event: event,
          busy: _busyId == event.eventId,
          onCases: () => _showCases(event),
          onToggle: () => _toggle(event),
        ),
      ),
    );
  }
}

class _ReportedEventCard extends StatelessWidget {
  const _ReportedEventCard({
    required this.event,
    required this.busy,
    required this.onCases,
    required this.onToggle,
  });

  final ReportedEvent event;
  final bool busy;
  final VoidCallback onCases;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(event.title, style: theme.textTheme.titleMedium),
          Text(event.organizerName, style: theme.textTheme.bodySmall),
          if (event.lastReportedAt != null)
            Text(
              '${context.tr('Last report')}: '
              '${formatDateTime(event.lastReportedAt!)}',
              style: theme.textTheme.bodySmall,
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              StatusPill(
                '${context.tr('Open cases')}: ${event.openCases} / '
                '${event.totalCases}',
                tone: event.openCases > 0 ? PillTone.warning : PillTone.neutral,
              ),
              StatusPill(
                context.tr(humanize(event.status)),
                tone: eventStatusTone(event.status),
              ),
              if (event.suspended)
                StatusPill(
                  context.tr('Sales suspended'),
                  tone: PillTone.danger,
                ),
            ],
          ),
          const SizedBox(height: 8),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8,
            overflowSpacing: 4,
            children: [
              TextButton.icon(
                onPressed: onCases,
                icon: const Icon(Icons.support_agent_outlined, size: 18),
                label: Text(context.tr('Support cases')),
              ),
              OutlinedButton.icon(
                style: event.suspended
                    ? null
                    : OutlinedButton.styleFrom(foregroundColor: Brand.danger),
                onPressed: busy ? null : onToggle,
                icon: Icon(
                  event.suspended ? Icons.lock_open : Icons.block,
                  size: 18,
                ),
                label: Text(
                  context.tr(event.suspended ? 'Reinstate' : 'Suspend'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// All support cases of one event.
class _EventCasesSheet extends ConsumerWidget {
  const _EventCasesSheet({required this.event});

  final ReportedEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(supportRepositoryProvider);
    return AdminPagedList<SupportCase>(
      queryKey: event.eventId,
      fetch: (limit, offset) =>
          repo.list(eventId: event.eventId, limit: limit, offset: offset),
      emptyTitle: 'No support requests',
      header: Text(event.title, style: Theme.of(context).textTheme.titleLarge),
      itemBuilder: (context, item) =>
          SupportCaseCard(item: item, showRequester: true),
    );
  }
}
