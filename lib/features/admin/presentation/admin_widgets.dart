import 'package:flutter/material.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Capitalised label for a backend enum value: `platform_admin` -> `Platform admin`.
String humanize(String value) {
  final text = value.replaceAll('_', ' ');
  return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}

/// Amount with an explicit zero (admin tables never say "Free").
String money(int minor, String currency) => minor == 0
    ? '0 ${currency == 'KZT' ? '₸' : currency}'
    : formatMoney(minor, currency: currency);

PillTone userStatusTone(String status) =>
    status == 'suspended' ? PillTone.danger : PillTone.success;

PillTone eventStatusTone(String status) => switch (status) {
  'published' => PillTone.success,
  'cancelled' => PillTone.danger,
  _ => PillTone.neutral,
};

PillTone orderStatusTone(String status) => switch (status) {
  'paid' => PillTone.success,
  'pending' => PillTone.warning,
  'refunded' => PillTone.info,
  _ => PillTone.neutral,
};

PillTone paymentStatusTone(String status) => switch (status) {
  'succeeded' => PillTone.success,
  'failed' => PillTone.danger,
  _ => PillTone.warning,
};

/// Search box that reports the text on submit and on clear.
class AdminSearchField extends StatefulWidget {
  const AdminSearchField({
    required this.hint,
    required this.onSubmitted,
    this.initial = '',
    super.key,
  });

  final String hint;
  final String initial;
  final ValueChanged<String> onSubmitted;

  @override
  State<AdminSearchField> createState() => _AdminSearchFieldState();
}

class _AdminSearchFieldState extends State<AdminSearchField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    textInputAction: TextInputAction.search,
    onSubmitted: widget.onSubmitted,
    onChanged: (_) => setState(() {}),
    decoration: InputDecoration(
      hintText: context.tr(widget.hint),
      prefixIcon: const Icon(Icons.search),
      suffixIcon: _controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: context.tr('Clear'),
              icon: const Icon(Icons.close),
              onPressed: () {
                _controller.clear();
                widget.onSubmitted('');
                setState(() {});
              },
            ),
    ),
  );
}

/// Horizontally scrolling single-choice filter chips. `null` value = "All".
class AdminFilterChips<T> extends StatelessWidget {
  const AdminFilterChips({
    required this.options,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final List<(String, T?)> options;
  final T? selected;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (label, value) in options)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(context.tr(label)),
              selected: selected == value,
              onSelected: (_) => onChanged(value),
            ),
          ),
      ],
    ),
  );
}

/// Asks for a suspension reason (3-500 chars, as the API requires).
Future<String?> askReason(
  BuildContext context, {
  required String title,
  required String confirmLabel,
}) => showDialog<String>(
  context: context,
  builder: (_) => _ReasonDialog(title: title, confirmLabel: confirmLabel),
);

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.title, required this.confirmLabel});

  final String title;
  final String confirmLabel;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Form(
      key: _formKey,
      child: TextFormField(
        controller: _controller,
        autofocus: true,
        maxLines: 3,
        maxLength: 500,
        decoration: InputDecoration(
          labelText: context.tr('Reason (recorded in the audit log)'),
        ),
        validator: (v) => (v ?? '').trim().length < 3
            ? context.tr('Enter a reason of at least 3 characters.')
            : null,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.tr('Cancel')),
      ),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: Brand.danger),
        onPressed: () {
          if (_formKey.currentState!.validate()) {
            Navigator.pop(context, _controller.text.trim());
          }
        },
        child: Text(widget.confirmLabel),
      ),
    ],
  );
}

/// Date-range filter: a button opening the range picker, and a clear action.
class AdminDateFilter extends StatelessWidget {
  const AdminDateFilter({
    required this.period,
    required this.onChanged,
    super.key,
  });

  final AdminPeriod? period;
  final ValueChanged<AdminPeriod?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final current = period;
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 5, 12, 31),
      initialDateRange: current == null
          ? null
          : DateTimeRange(start: current.from, end: current.to),
    );
    if (range == null || !context.mounted) return;
    onChanged((from: range.start, to: range.end));
  }

  static String _day(DateTime d) =>
      '${'${d.day}'.padLeft(2, '0')}.${'${d.month}'.padLeft(2, '0')}.${d.year}';

  @override
  Widget build(BuildContext context) {
    final current = period;
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: () => _pick(context),
          icon: const Icon(Icons.date_range, size: 18),
          label: Text(
            current == null
                ? context.tr('Any date')
                : '${_day(current.from)} – ${_day(current.to)}',
          ),
        ),
        if (current != null)
          IconButton(
            tooltip: context.tr('Clear dates'),
            icon: const Icon(Icons.close),
            onPressed: () => onChanged(null),
          ),
      ],
    );
  }
}

/// Suspends an event (asking for the reason) or lifts the suspension (after a
/// confirmation). [onBusy] brackets the request; [onDone] runs after success.
Future<void> toggleEventSuspension(
  BuildContext context,
  AdminRepository repo, {
  required String eventId,
  required String title,
  required bool suspended,
  required ValueChanged<bool> onBusy,
  required Future<void> Function() onDone,
}) async {
  String? reason;
  if (suspended) {
    final ok = await confirmDialog(
      context,
      title: context
          .tr('Reinstate sales for "{title}"?')
          .replaceAll('{title}', title),
      message: 'The event becomes visible and tickets can be sold again.',
      confirmLabel: 'Reinstate',
    );
    if (!ok) return;
  } else {
    reason = await askReason(
      context,
      title: context
          .tr('Suspend all sales for "{title}"?')
          .replaceAll('{title}', title),
      confirmLabel: context.tr('Suspend'),
    );
    if (reason == null) return;
  }
  if (!context.mounted) return;
  onBusy(true);
  try {
    final updated = reason == null
        ? await repo.unsuspendEvent(eventId)
        : await repo.suspendEvent(eventId, reason);
    if (!context.mounted) return;
    onBusy(false);
    showMessage(
      context,
      updated.isSuspended ? 'Event suspended.' : 'Event reinstated.',
    );
    await onDone();
  } catch (e) {
    if (!context.mounted) return;
    onBusy(false);
    showError(context, e);
  }
}

/// Paged list with pull-to-refresh, "Load more", loading/empty/error states.
/// Reloads from the first page whenever [queryKey] changes.
class AdminPagedList<T> extends StatefulWidget {
  const AdminPagedList({
    required this.queryKey,
    required this.fetch,
    required this.itemBuilder,
    required this.emptyTitle,
    this.header,
    this.emptyMessage,
    super.key,
  });

  final Object queryKey;
  final Future<Paged<T>> Function(int limit, int offset) fetch;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Widget? header;
  final String emptyTitle;
  final String? emptyMessage;

  @override
  State<AdminPagedList<T>> createState() => AdminPagedListState<T>();
}

class AdminPagedListState<T> extends State<AdminPagedList<T>> {
  static const _pageSize = 20;

  final List<T> _items = [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void didUpdateWidget(covariant AdminPagedList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.queryKey != widget.queryKey) reload();
  }

  /// Fetches the first page again (also used after a mutation).
  Future<void> reload() async {
    final generation = ++_generation;
    setState(() {
      _loadingMore = false;
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final page = await widget.fetch(_pageSize, 0);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _total = page.total;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _items.clear();
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    final generation = _generation;
    setState(() => _loadingMore = true);
    try {
      final page = await widget.fetch(_pageSize, _items.length);
      if (!mounted) return;
      if (generation != _generation) {
        setState(() => _loadingMore = false);
        return;
      }
      setState(() {
        _items.addAll(page.items);
        _total = page.total;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
      if (generation == _generation) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_loading) {
      body = const Padding(
        padding: EdgeInsets.only(top: 48),
        child: LoadingView(),
      );
    } else if (_error != null) {
      body = SizedBox(
        height: 320,
        child: ErrorView(error: _error!, onRetry: reload),
      );
    } else if (_items.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.only(top: 32),
        child: EmptyView(
          title: context.tr(widget.emptyTitle),
          message: widget.emptyMessage == null
              ? null
              : context.tr(widget.emptyMessage!),
        ),
      );
    } else {
      body = Column(
        children: [
          for (final item in _items) widget.itemBuilder(context, item),
          if (_items.length < _total)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: OutlinedButton(
                onPressed: _loadingMore ? null : _loadMore,
                child: _loadingMore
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
      onRefresh: reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          ?widget.header,
          if (!_loading && _error == null)
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: Text(
                '$_total ${context.tr('records')}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          body,
        ],
      ),
    );
  }
}
