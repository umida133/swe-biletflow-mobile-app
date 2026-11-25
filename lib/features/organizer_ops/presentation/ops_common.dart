import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/features/organizer_ops/data/ops_repository.dart';
import 'package:biletflow/features/organizer_ops/domain/ops_models.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Title and timezone of the event the screen is about.
final opsEventProvider = FutureProvider.autoDispose.family<EventBrief, String>(
  (ref, eventId) => ref.watch(organizerOpsRepositoryProvider).event(eventId),
);

/// Ticket types of the event (attendee filter, campaign scope).
final opsTicketTypesProvider = FutureProvider.autoDispose
    .family<List<TicketTypeOption>, String>(
      (ref, eventId) =>
          ref.watch(organizerOpsRepositoryProvider).ticketTypes(eventId),
    );

/// Page-by-page list state shared by the orders, attendees and timeline
/// screens. Swap [fetch] and call [reload] when a filter changes.
class PagedLoader<T> extends ChangeNotifier {
  PagedLoader(this.fetch);

  Future<Paged<T>> Function(int offset) fetch;
  final List<T> items = [];
  int total = 0;
  bool loading = false;
  bool loadingMore = false;
  Object? error;
  int _generation = 0;
  bool _disposed = false;

  bool get hasMore => items.length < total;

  Future<void> reload() async {
    final generation = ++_generation;
    loading = true;
    loadingMore = false;
    error = null;
    notifyListeners();
    try {
      final page = await fetch(0);
      if (_stale(generation)) return;
      items
        ..clear()
        ..addAll(page.items);
      total = page.total;
    } catch (e) {
      if (_stale(generation)) return;
      error = e;
      items.clear();
    }
    loading = false;
    _notify();
  }

  Future<void> loadMore() async {
    if (loading || loadingMore || !hasMore) return;
    final generation = _generation;
    loadingMore = true;
    notifyListeners();
    try {
      final page = await fetch(items.length);
      if (_stale(generation)) return;
      items.addAll(page.items);
      total = page.total;
    } catch (e) {
      if (_stale(generation)) return;
      error = e;
    }
    loadingMore = false;
    _notify();
  }

  bool _stale(int generation) => _disposed || generation != _generation;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// A pull-to-refresh list driven by a [PagedLoader], with a header (filters)
/// above the cards and a "Load more" button below.
class PagedListBody<T> extends StatelessWidget {
  const PagedListBody({
    required this.loader,
    required this.itemBuilder,
    required this.emptyTitle,
    this.header,
    this.emptyMessage,
    this.emptyIcon = Icons.inbox_outlined,
    super.key,
  });

  final IconData emptyIcon;
  final PagedLoader<T> loader;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final String emptyTitle;
  final String? emptyMessage;
  final Widget? header;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: loader,
    builder: (context, _) {
      final items = loader.items;
      Widget content;
      if (loader.loading && items.isEmpty) {
        content = const SizedBox(height: 240, child: LoadingView());
      } else if (loader.error != null && items.isEmpty) {
        content = SizedBox(
          height: 280,
          child: ErrorView(error: loader.error!, onRetry: loader.reload),
        );
      } else if (items.isEmpty) {
        content = SizedBox(
          height: 280,
          child: EmptyView(
            icon: emptyIcon,
            title: context.tr(emptyTitle),
            message: emptyMessage == null ? null : context.tr(emptyMessage!),
          ),
        );
      } else {
        content = Column(
          children: [
            for (final item in items) itemBuilder(context, item),
            if (loader.hasMore)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: OutlinedButton(
                  onPressed: loader.loadingMore ? null : loader.loadMore,
                  child: loader.loadingMore
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(context.tr('Load more')),
                ),
              ),
          ],
        );
      }
      return RefreshIndicator(
        onRefresh: loader.reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [?header, content],
        ),
      );
    },
  );
}

/// Horizontal row of single-choice filter chips. `null` value = "All".
class FilterChipRow extends StatelessWidget {
  const FilterChipRow({
    required this.options,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  /// Value -> label, in display order. A null key is the "All" chip.
  final Map<String?, String> options;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        for (final entry in options.entries)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(context.tr(entry.value)),
              selected: entry.key == selected,
              onSelected: (_) => onSelected(entry.key),
            ),
          ),
      ],
    ),
  );
}

/// AppBar title: screen name over the event title.
class EventAppBarTitle extends ConsumerWidget {
  const EventAppBarTitle({
    required this.eventId,
    required this.title,
    super.key,
  });

  final String eventId;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final event = ref.watch(opsEventProvider(eventId)).asData?.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.tr(title)),
        if (event != null && event.title.isNotEmpty)
          Text(
            event.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Brand.muted),
          ),
      ],
    );
  }
}

/// Date then time picker; returns the chosen wall-clock time in [timezone]
/// as a UTC instant, or null if cancelled.
Future<DateTime?> pickInstant(
  BuildContext context, {
  required String timezone,
  DateTime? initial,
}) async {
  final local = inZone(initial ?? DateTime.now().toUtc(), timezone);
  final date = await showDatePicker(
    context: context,
    initialDate: local,
    firstDate: DateTime(2020),
    lastDate: DateTime(2100),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: local.hour, minute: local.minute),
  );
  if (time == null) return null;
  return wallToUtc(
    DateTime.utc(date.year, date.month, date.day, time.hour, time.minute),
    timezone,
  );
}

PillTone orderTone(String status) => switch (status) {
  'paid' => PillTone.success,
  'pending' => PillTone.warning,
  'refunded' => PillTone.info,
  'cancelled' || 'expired' => PillTone.neutral,
  _ => PillTone.neutral,
};

String orderStatusLabel(String status) => switch (status) {
  'paid' => 'Paid',
  'pending' => 'Pending',
  'refunded' => 'Refunded',
  'cancelled' => 'Cancelled',
  'expired' => 'Expired',
  _ => status,
};

PillTone ticketTone(String status) => switch (status) {
  'valid' => PillTone.info,
  'checked_in' => PillTone.success,
  'refunded' => PillTone.warning,
  'cancelled' => PillTone.danger,
  _ => PillTone.neutral,
};

String ticketStatusLabel(String status) => switch (status) {
  'valid' => 'Valid',
  'checked_in' => 'Checked in',
  'refunded' => 'Refunded',
  'cancelled' => 'Cancelled',
  _ => status,
};

/// Text field dialog; returns the trimmed text or null if cancelled.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  required String confirmLabel,
  String? message,
  bool destructive = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _AskTextDialog(
      title: title,
      label: label,
      message: message,
      confirmLabel: confirmLabel,
      destructive: destructive,
    ),
  );
}

class _AskTextDialog extends StatefulWidget {
  const _AskTextDialog({
    required this.title,
    required this.label,
    required this.confirmLabel,
    required this.destructive,
    this.message,
  });

  final String title;
  final String label;
  final String confirmLabel;
  final String? message;
  final bool destructive;

  @override
  State<_AskTextDialog> createState() => _AskTextDialogState();
}

class _AskTextDialogState extends State<_AskTextDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr(widget.title)),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.message != null) ...[
          Text(context.tr(widget.message!)),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _controller,
          maxLines: 3,
          maxLength: 1000,
          decoration: InputDecoration(labelText: context.tr(widget.label)),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.tr('Cancel')),
      ),
      FilledButton(
        style: widget.destructive
            ? FilledButton.styleFrom(backgroundColor: Brand.danger)
            : null,
        onPressed: () => Navigator.pop(context, _controller.text.trim()),
        child: Text(context.tr(widget.confirmLabel)),
      ),
    ],
  );
}
