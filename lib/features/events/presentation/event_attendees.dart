import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/check_in/data/demo_admission_store.dart';
import 'package:biletflow/features/check_in/domain/admission_ticket.dart';
import 'package:biletflow/features/events/presentation/event_selection_screen.dart';

Future<void> reverseTicket(
  BuildContext context,
  WidgetRef ref,
  AdmissionTicket ticket,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(context.tr('Undo check-in?')),
      content: Text(
        '${ticket.name}\n\n${context.tr('The ticket will be eligible for admission again. This action is recorded in activity.')}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.tr('Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(context.tr('Confirm')),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    final store = ref.read(admissionStoreProvider.notifier);
    store.undo(
      eventId: ticket.eventId,
      ticketId: ticket.id,
      actor: store.actor,
    );
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.tr('Check-in reversed'))));
  } on ApiException catch (e) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.tr(e.message))));
  }
}

class EventAttendees extends ConsumerStatefulWidget {
  const EventAttendees({required this.eventId, super.key});
  final String eventId;
  @override
  ConsumerState<EventAttendees> createState() => _EventAttendeesState();
}

class _EventAttendeesState extends ConsumerState<EventAttendees> {
  String _query = '';
  String _filter = 'All';
  @override
  Widget build(BuildContext context) {
    final data = ref.watch(admissionStoreProvider);
    final store = ref.read(admissionStoreProvider.notifier);
    final results = data.tickets
        .where(
          (t) =>
              t.eventId == widget.eventId &&
              '${t.name} ${t.email} ${t.id}'.toLowerCase().contains(_query) &&
              switch (_filter) {
                'Checked in' => t.checkedIn,
                'Not checked in' =>
                  !t.checkedIn && t.status == AdmissionStatus.valid,
                'Cancelled' => t.status == AdmissionStatus.cancelled,
                'Refunded' => t.status == AdmissionStatus.refunded,
                _ => true,
              },
        )
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: context.tr('Search by name, email or ticket ID'),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final filter in [
                'All',
                'Not checked in',
                'Checked in',
                'Cancelled',
                'Refunded',
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(context.tr(filter)),
                    selected: filter == _filter,
                    onSelected: (_) => setState(() => _filter = filter),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: results.isEmpty
              ? Center(child: Text(context.tr('No attendees found')))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: results.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final t = results[index];
                    final status = t.status == AdmissionStatus.cancelled
                        ? 'Cancelled'
                        : t.status == AdmissionStatus.refunded
                        ? 'Refunded'
                        : t.checkedIn
                        ? 'Checked in'
                        : 'Not checked in';
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: Brand.pale,
                                  foregroundColor: Brand.ink,
                                  child: Text(t.name.substring(0, 1)),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    t.name,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            SelectableText(t.id.split(':').last),
                            Text(
                              '${t.email}\n${t.type}',
                              style: const TextStyle(color: Brand.muted),
                            ),
                            if (t.seat != null)
                              Text('${context.tr('Seat')}: ${t.seat}'),
                            if (t.checkedInAt != null)
                              Text(
                                eventDate(t.checkedInAt!),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Brand.muted,
                                ),
                              ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Chip(
                                  avatar: Icon(
                                    t.checkedIn
                                        ? Icons.check_circle_outline
                                        : t.status == AdmissionStatus.valid
                                        ? Icons.schedule
                                        : Icons.block,
                                    size: 18,
                                  ),
                                  label: Text(context.tr(status)),
                                ),
                                if (t.status == AdmissionStatus.valid &&
                                    store.canCheckIn(t.eventId))
                                  if (t.checkedIn) ...[
                                    if (store.canUndo(t.eventId))
                                      TextButton.icon(
                                        onPressed: data.connectionAvailable
                                            ? () =>
                                                  reverseTicket(context, ref, t)
                                            : null,
                                        icon: const Icon(Icons.undo, size: 18),
                                        label: Text(context.tr('Undo')),
                                      ),
                                  ] else
                                    FilledButton(
                                      onPressed: data.connectionAvailable
                                          ? () {
                                              try {
                                                final result = store.verify(
                                                  eventId: t.eventId,
                                                  code: t.id,
                                                );
                                                ScaffoldMessenger.of(
                                                  context,
                                                ).showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      context.tr(
                                                        result
                                                                .outcome
                                                                .allowsEntry
                                                            ? 'Demo check-in recorded'
                                                            : 'Do not admit',
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              } on ApiException catch (e) {
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          context.tr(e.message),
                                                        ),
                                                      ),
                                                    );
                                              }
                                            }
                                          : null,
                                      child: Text(context.tr('Check in')),
                                    ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
