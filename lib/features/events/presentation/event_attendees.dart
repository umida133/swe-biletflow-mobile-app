import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/features/check_in/data/demo_admission_store.dart';
import 'package:biletflow/features/check_in/data/door_repository.dart';
import 'package:biletflow/features/check_in/domain/admission_ticket.dart';
import 'package:biletflow/features/events/presentation/event_selection_screen.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Asks for confirmation, reverses the check-in, and reports whether it worked.
Future<bool> reverseTicket(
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
  if (confirmed != true || !context.mounted) return false;
  try {
    await ref.read(doorActionsProvider).undo(ticket);
    if (!context.mounted) return true;
    showMessage(context, 'Check-in reversed');
    return true;
  } on ApiException catch (e) {
    if (!context.mounted) return false;
    showError(context, e);
    return false;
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
    final async = ref.watch(admissionTicketsProvider(widget.eventId));
    final event = ref.watch(selectedEventProvider);
    final demo = Env.useStubData;
    final connected =
        !demo || ref.watch(admissionStoreProvider).connectionAvailable;
    final canCheckIn = event?.canCheckIn ?? false;
    final canUndo = event?.canUndo ?? false;
    final manual = ref.watch(doorActionsProvider).manualCheckInAvailable;
    final all = async.value ?? const <AdmissionTicket>[];
    final results = all
        .where(
          (t) =>
              '${t.name} ${t.email} ${t.displayCode}'.toLowerCase().contains(
                _query,
              ) &&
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
        if (!manual && canCheckIn)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              context.tr('Check people in by scanning their ticket QR code.'),
              style: const TextStyle(fontSize: 12, color: Brand.muted),
            ),
          ),
        Expanded(
          child: async.isLoading && all.isEmpty
              ? const LoadingView()
              : async.hasError && all.isEmpty
              ? ErrorView(
                  error: async.error!,
                  onRetry: () => ref.read(doorRefreshProvider.notifier).bump(),
                )
              : results.isEmpty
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
                                  child: Text(
                                    t.name.isEmpty
                                        ? '?'
                                        : initials(t.name).substring(0, 1),
                                  ),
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
                            SelectableText(t.displayCode),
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
                                    canCheckIn)
                                  if (t.checkedIn) ...[
                                    if (canUndo)
                                      TextButton.icon(
                                        onPressed: connected
                                            ? () =>
                                                  reverseTicket(context, ref, t)
                                            : null,
                                        icon: const Icon(Icons.undo, size: 18),
                                        label: Text(context.tr('Undo')),
                                      ),
                                  ] else if (manual)
                                    FilledButton(
                                      onPressed: connected
                                          ? () {
                                              try {
                                                final result = ref
                                                    .read(
                                                      admissionStoreProvider
                                                          .notifier,
                                                    )
                                                    .verify(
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
