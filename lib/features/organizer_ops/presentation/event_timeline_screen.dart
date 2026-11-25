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

/// Audit timeline of one event, newest first.
class EventTimelineScreen extends ConsumerStatefulWidget {
  const EventTimelineScreen({required this.eventId, super.key});

  final String eventId;

  @override
  ConsumerState<EventTimelineScreen> createState() =>
      _EventTimelineScreenState();
}

class _EventTimelineScreenState extends ConsumerState<EventTimelineScreen> {
  late final PagedLoader<TimelineEntry> _loader;

  @override
  void initState() {
    super.initState();
    _loader = PagedLoader(_fetch)..reload();
  }

  Future<Paged<TimelineEntry>> _fetch(int offset) => ref
      .read(organizerOpsRepositoryProvider)
      .timeline(widget.eventId, offset: offset);

  @override
  void dispose() {
    _loader.dispose();
    super.dispose();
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
        title: EventAppBarTitle(eventId: widget.eventId, title: 'Timeline'),
        bottom: const BrandRule(),
      ),
      body: PagedListBody<TimelineEntry>(
        loader: _loader,
        emptyTitle: 'No activity yet',
        emptyMessage: 'Changes to this event are recorded here.',
        emptyIcon: Icons.history,
        itemBuilder: (context, entry) =>
            _TimelineTile(entry: entry, timezone: timezone),
      ),
    );
  }
}

/// Icon for an audit `action_type` such as `order.paid`.
IconData timelineIcon(String actionType) {
  final module = actionType.split('.').first;
  return switch (module) {
    'event' => Icons.event_outlined,
    'ticket_type' => Icons.confirmation_number_outlined,
    'ticket' => Icons.qr_code_2,
    'order' => Icons.receipt_long_outlined,
    'payment' => Icons.payments_outlined,
    'refund' => Icons.undo,
    'campaign' => Icons.local_offer_outlined,
    'staff' => Icons.badge_outlined,
    'support' => Icons.support_agent_outlined,
    _ => Icons.history,
  };
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({required this.entry, this.timezone});

  final TimelineEntry entry;
  final String? timezone;

  @override
  Widget build(BuildContext context) => InfoCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          backgroundColor: Brand.pale,
          foregroundColor: Brand.accentStrong,
          child: Icon(timelineIcon(entry.actionType), size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(entry.description),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  if (entry.actorName != null) entry.actorName!,
                  formatDateTime(entry.occurredAt, timezone),
                ].join(' · '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
