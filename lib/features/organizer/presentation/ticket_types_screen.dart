import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/organizer/data/ticket_types_repository.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';
import 'package:biletflow/features/organizer/domain/ticket_type_validation.dart';
import 'package:biletflow/features/organizer/presentation/organizer_providers.dart';
import 'package:biletflow/features/organizer/presentation/zone_time.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Organizer ticket type management for one event.
class TicketTypesScreen extends ConsumerWidget {
  const TicketTypesScreen({required this.eventId, super.key});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final types = ref.watch(ticketTypesProvider(eventId));
    final event = ref.watch(organizerEventProvider(eventId)).asData?.value;
    final timezone = event?.timezone ?? defaultTimeZone;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Ticket types')),
        bottom: const BrandRule(),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context, ref, timezone: timezone),
        icon: const Icon(Icons.add),
        label: Text(context.tr('Add ticket type')),
      ),
      body: AsyncBody<List<OrganizerTicketType>>(
        value: types,
        onRetry: () => ref.invalidate(ticketTypesProvider(eventId)),
        builder: (context, list) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(ticketTypesProvider(eventId));
            try {
              await ref.read(ticketTypesProvider(eventId).future);
            } on Object {
              // The error view shows the failure and offers a retry.
            }
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              if (event != null && event.isAssigned)
                const _Notice(
                  icon: Icons.event_seat_outlined,
                  text: 'This event uses assigned seating. Buyers pick their seat from the venue layout, which cannot be edited here. Price categories are informational: any ticket type can be used for any seat.',
                ),
              if (list.any((t) => t.isPaid && !t.sellable))
                const _Notice(
                  icon: Icons.lock_clock_outlined,
                  text: 'Paid tickets go on sale only after paid-sales activation is complete for this event.',
                ),
              if (event != null &&
                  list.fold<int>(0, (s, t) => s + t.quantityTotal) >
                      event.capacity)
                const _Notice(
                  icon: Icons.warning_amber_outlined,
                  text: 'Ticket quantities add up to more than the event capacity. Sales stop when capacity is reached.',
                ),
              if (list.isEmpty)
                SizedBox(
                  height: 320,
                  child: EmptyView(
                    icon: Icons.confirmation_number_outlined,
                    title: context.tr('No ticket types yet'),
                    message: context.tr(
                      'Add at least one so attendees can register.',
                    ),
                  ),
                ),
              for (final t in list)
                _TicketTypeCard(
                  type: t,
                  timezone: timezone,
                  onEdit: () =>
                      _openForm(context, ref, timezone: timezone, existing: t),
                  onToggleHidden: () => _toggleHidden(context, ref, t),
                  onDelete: () => _delete(context, ref, t),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openForm(
    BuildContext context,
    WidgetRef ref, {
    required String timezone,
    OrganizerTicketType? existing,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => TicketTypeForm(
        eventId: eventId,
        timezone: timezone,
        existing: existing,
      ),
    );
    if (saved == true) {
      ref.invalidate(ticketTypesProvider(eventId));
      ref.invalidate(eventAnalyticsProvider);
    }
  }

  Future<void> _toggleHidden(
    BuildContext context,
    WidgetRef ref,
    OrganizerTicketType t,
  ) async {
    try {
      await ref
          .read(ticketTypesRepositoryProvider)
          .setHidden(t.id, hidden: !t.isHidden);
      ref.invalidate(ticketTypesProvider(eventId));
    } on Object catch (error) {
      if (context.mounted) showError(context, error);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    OrganizerTicketType t,
  ) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete this ticket type?',
      message: 'Nothing has been sold for it, so it can be removed completely. Ticket types with sales can only be hidden.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(ticketTypesRepositoryProvider).delete(t.id);
      ref.invalidate(ticketTypesProvider(eventId));
    } on Object catch (error) {
      if (context.mounted) showError(context, error);
    }
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Card(
    color: Brand.pale,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Brand.accentStrong),
          const SizedBox(width: 12),
          Expanded(child: Text(context.tr(text))),
        ],
      ),
    ),
  );
}

/// Pill label and tone describing a ticket type's sales state.
(String, PillTone) ticketTypeStatus(OrganizerTicketType t) {
  if (t.isHidden) return ('Hidden', PillTone.neutral);
  if (t.isPaid && !t.sellable) return ('Awaiting activation', PillTone.warning);
  if (t.quantityAvailable <= 0) return ('Sold out', PillTone.danger);
  if (t.onSale) return ('On sale', PillTone.success);
  final now = DateTime.now();
  if (t.salesStartAt != null && t.salesStartAt!.isAfter(now)) {
    return ('Scheduled', PillTone.info);
  }
  return ('Sales ended', PillTone.neutral);
}

class _TicketTypeCard extends StatelessWidget {
  const _TicketTypeCard({
    required this.type,
    required this.timezone,
    required this.onEdit,
    required this.onToggleHidden,
    required this.onDelete,
  });

  final OrganizerTicketType type;
  final String timezone;
  final VoidCallback onEdit;
  final VoidCallback onToggleHidden;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final t = type;
    final (label, tone) = ticketTypeStatus(t);
    final counters = [
      ('Available', t.quantityAvailable),
      ('Reserved', t.reserved),
      ('Sold', t.sold),
      ('Refunded', t.refunded),
      ('Checked in', t.checkedIn),
    ];
    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              StatusPill(context.tr(label), tone: tone),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${formatMoney(t.priceMinor, currency: t.currency, free: context.tr('Free'))} · ${context.tr('Quantity')}: ${t.quantityTotal} · ${context.tr('Max per order')}: ${t.maxPerOrder}',
            style: const TextStyle(color: Brand.muted),
          ),
          if (t.description != null && t.description!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(t.description!),
            ),
          if (t.salesStartAt != null || t.salesEndAt != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${context.tr('Sales')}: ${t.salesStartAt == null ? '…' : formatDateTime(t.salesStartAt!, timezone)} → ${t.salesEndAt == null ? '…' : formatDateTime(t.salesEndAt!, timezone)}',
                style: const TextStyle(color: Brand.muted, fontSize: 13),
              ),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              for (final (name, value) in counters)
                Text(
                  '${context.tr(name)}: $value',
                  style: const TextStyle(fontSize: 13),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(context.tr('Edit')),
              ),
              TextButton.icon(
                onPressed: onToggleHidden,
                icon: Icon(
                  t.isHidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                ),
                label: Text(context.tr(t.isHidden ? 'Show' : 'Hide')),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Brand.danger),
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(context.tr('Delete')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet form to create or edit a ticket type.
class TicketTypeForm extends ConsumerStatefulWidget {
  const TicketTypeForm({
    required this.eventId,
    required this.timezone,
    this.existing,
    super.key,
  });

  final String eventId;
  final String timezone;
  final OrganizerTicketType? existing;

  @override
  ConsumerState<TicketTypeForm> createState() => _TicketTypeFormState();
}

class _TicketTypeFormState extends ConsumerState<TicketTypeForm> {
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _description = TextEditingController(
    text: widget.existing?.description,
  );
  late final _price = TextEditingController(
    text: widget.existing == null || !widget.existing!.isPaid
        ? ''
        : _minorToText(widget.existing!.priceMinor),
  );
  late final _quantity = TextEditingController(
    text: widget.existing == null ? '' : '${widget.existing!.quantityTotal}',
  );
  late final _maxPerOrder = TextEditingController(
    text: '${widget.existing?.maxPerOrder ?? 10}',
  );
  late String _kind = widget.existing?.kind ?? 'free';
  late bool _hidden = widget.existing?.isHidden ?? false;
  late DateTime? _start = _wall(widget.existing?.salesStartAt);
  late DateTime? _end = _wall(widget.existing?.salesEndAt);
  Map<String, String> _errors = {};
  bool _saving = false;

  bool get _editing => widget.existing != null;

  int get _committed =>
      (widget.existing?.sold ?? 0) + (widget.existing?.reserved ?? 0);

  static String _minorToText(int minor) =>
      minor % 100 == 0 ? '${minor ~/ 100}' : (minor / 100).toStringAsFixed(2);

  DateTime? _wall(DateTime? instant) =>
      instant == null ? null : instantToWall(instant, widget.timezone);

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _quantity.dispose();
    _maxPerOrder.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final errors = validateTicketTypeForm(
      TicketTypeFormValues(
        name: _name.text,
        kind: _kind,
        price: _price.text,
        quantity: _quantity.text,
        maxPerOrder: _maxPerOrder.text,
        salesStart: _start,
        salesEnd: _end,
      ),
      minQuantity: _committed,
    );
    setState(() => _errors = errors);
    if (errors.isNotEmpty) return;
    final draft = TicketTypeDraft(
      name: _name.text.trim(),
      description: _description.text.trim().isEmpty
          ? null
          : _description.text.trim(),
      kind: _kind,
      priceMinor: priceMinor(_kind, _price.text)!,
      quantityTotal: int.parse(_quantity.text.trim()),
      maxPerOrder: int.parse(_maxPerOrder.text.trim()),
      salesStartAt: _start == null
          ? null
          : wallToInstant(_start!, widget.timezone),
      salesEndAt: _end == null ? null : wallToInstant(_end!, widget.timezone),
      isHidden: _hidden,
    );
    setState(() => _saving = true);
    final repo = ref.read(ticketTypesRepositoryProvider);
    try {
      if (_editing) {
        await repo.update(widget.existing!.id, draft);
      } else {
        await repo.create(widget.eventId, draft);
      }
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _dec(String label, String field, {String? helper}) =>
      InputDecoration(
        labelText: context.tr(label),
        helperText: helper == null ? null : context.tr(helper),
        errorText: _errors[field] == null ? null : context.tr(_errors[field]!),
      );

  @override
  Widget build(BuildContext context) {
    final priceLocked = _editing && _committed > 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: ListView(
        shrinkWrap: true,
        children: [
          Text(
            context.tr(_editing ? 'Edit ticket type' : 'New ticket type'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          TextField(controller: _name, decoration: _dec('Name', 'name')),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: context.tr('Description (optional)'),
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'free', label: Text(context.tr('Free'))),
              ButtonSegment(value: 'paid', label: Text(context.tr('Paid'))),
            ],
            selected: {_kind},
            onSelectionChanged: _editing
                ? null
                : (s) => setState(() => _kind = s.first),
          ),
          if (_kind == 'paid') ...[
            const SizedBox(height: 12),
            TextField(
              controller: _price,
              enabled: !priceLocked,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: _dec(
                'Price (₸)',
                'price',
                helper: priceLocked
                    ? 'Price cannot change after tickets were sold.'
                    : null,
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _quantity,
            keyboardType: TextInputType.number,
            decoration: _dec(
              'Quantity',
              'quantity',
              helper: 'How many tickets of this type can be sold.',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _maxPerOrder,
            keyboardType: TextInputType.number,
            decoration: _dec('Max per order', 'maxPerOrder'),
          ),
          const SizedBox(height: 12),
          DateTimeField(
            label: 'Sales start (optional)',
            value: _start,
            optional: true,
            onChanged: (v) => setState(() => _start = v),
          ),
          const SizedBox(height: 12),
          DateTimeField(
            label: 'Sales end (optional)',
            value: _end,
            optional: true,
            errorText: _errors['salesEnd'],
            onChanged: (v) => setState(() => _end = v),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${context.tr('Event time zone')}: ${widget.timezone}',
              style: const TextStyle(color: Brand.muted, fontSize: 13),
            ),
          ),
          if (!_editing)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.tr('Hidden from attendees')),
              value: _hidden,
              onChanged: (v) => setState(() => _hidden = v),
            ),
          const SizedBox(height: 16),
          GradientButton(
            label: context.tr('Save ticket type'),
            busy: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
