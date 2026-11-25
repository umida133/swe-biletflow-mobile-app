import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/features/admin/presentation/admin_widgets.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

class AdminEventsScreen extends ConsumerStatefulWidget {
  const AdminEventsScreen({super.key});

  @override
  ConsumerState<AdminEventsScreen> createState() => _AdminEventsScreenState();
}

class _AdminEventsScreenState extends ConsumerState<AdminEventsScreen> {
  final _list = GlobalKey<AdminPagedListState<AdminEvent>>();
  String _q = '';
  String? _status;
  bool? _suspended;
  String? _busyId;

  Future<void> _toggle(AdminEvent event) async {
    final repo = ref.read(adminRepositoryProvider);
    final Future<AdminEvent> action;
    if (event.isSuspended) {
      final ok = await confirmDialog(
        context,
        title: context
            .tr('Reinstate sales for "{title}"?')
            .replaceAll('{title}', event.title),
        message: 'The event becomes visible and tickets can be sold again.',
        confirmLabel: 'Reinstate',
      );
      if (!ok) return;
      action = repo.unsuspendEvent(event.id);
    } else {
      final reason = await askReason(
        context,
        title: context
            .tr('Suspend all sales for "{title}"?')
            .replaceAll('{title}', event.title),
        confirmLabel: context.tr('Suspend'),
      );
      if (reason == null) return;
      action = repo.suspendEvent(event.id, reason);
    }
    setState(() => _busyId = event.id);
    try {
      final updated = await action;
      if (!mounted) return;
      setState(() => _busyId = null);
      showMessage(
        context,
        updated.isSuspended ? 'Event suspended.' : 'Event reinstated.',
      );
      await _list.currentState?.reload();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busyId = null);
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(adminRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Events'))),
      body: AdminPagedList<AdminEvent>(
        key: _list,
        queryKey: (_q, _status, _suspended),
        fetch: (limit, offset) => repo.events(
          q: _q,
          status: _status,
          suspended: _suspended,
          limit: limit,
          offset: offset,
        ),
        emptyTitle: 'No events match these filters.',
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminSearchField(
              hint: 'Search by title or organizer',
              initial: _q,
              onSubmitted: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 12),
            AdminFilterChips<String>(
              options: const [
                ('All statuses', null),
                ('Draft', 'draft'),
                ('Published', 'published'),
                ('Cancelled', 'cancelled'),
              ],
              selected: _status,
              onChanged: (v) => setState(() => _status = v),
            ),
            const SizedBox(height: 8),
            AdminFilterChips<bool>(
              options: const [
                ('All sales', null),
                ('Sales suspended', true),
                ('Sales running', false),
              ],
              selected: _suspended,
              onChanged: (v) => setState(() => _suspended = v),
            ),
          ],
        ),
        itemBuilder: (context, event) => _EventCard(
          event: event,
          busy: _busyId == event.id,
          onToggle: () => _toggle(event),
        ),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.busy,
    required this.onToggle,
  });

  final AdminEvent event;
  final bool busy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => InfoCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(event.title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 2),
        Text(event.organizerName, style: Theme.of(context).textTheme.bodySmall),
        if (event.startsAt != null)
          Text(
            formatDateTime(event.startsAt!),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            StatusPill(
              context.tr(humanize(event.status)),
              tone: eventStatusTone(event.status),
            ),
            if (event.paidSalesActive)
              StatusPill(context.tr('Paid sales'), tone: PillTone.accent),
            if (event.isSuspended)
              StatusPill(context.tr('Sales suspended'), tone: PillTone.danger),
          ],
        ),
        if (event.suspendedReason != null) ...[
          const SizedBox(height: 8),
          Text(
            '${context.tr('Reason')}: ${event.suspendedReason}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: event.isSuspended
              ? OutlinedButton.icon(
                  onPressed: busy ? null : onToggle,
                  icon: const Icon(Icons.lock_open, size: 18),
                  label: Text(context.tr('Reinstate')),
                )
              : OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Brand.danger,
                  ),
                  onPressed: busy ? null : onToggle,
                  icon: const Icon(Icons.block, size: 18),
                  label: Text(context.tr('Suspend')),
                ),
        ),
      ],
    ),
  );
}
