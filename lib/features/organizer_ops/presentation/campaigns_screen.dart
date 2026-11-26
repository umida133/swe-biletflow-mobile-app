import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/organizer_ops/data/ops_repository.dart';
import 'package:biletflow/features/organizer_ops/domain/ops_models.dart';
import 'package:biletflow/features/organizer_ops/presentation/ops_common.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

final eventCampaignsProvider = FutureProvider.autoDispose
    .family<List<Campaign>, String>(
      (ref, eventId) =>
          ref.watch(organizerOpsRepositoryProvider).campaigns(eventId),
    );

/// Promo-code campaigns of one event.
class CampaignsScreen extends ConsumerWidget {
  const CampaignsScreen({required this.eventId, super.key});

  final String eventId;

  Future<void> _openForm(
    BuildContext context,
    WidgetRef ref, {
    Campaign? campaign,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => CampaignForm(eventId: eventId, campaign: campaign),
    );
    if (saved == true) ref.invalidate(eventCampaignsProvider(eventId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campaigns = ref.watch(eventCampaignsProvider(eventId));
    final timezone = ref
        .watch(opsEventProvider(eventId))
        .asData
        ?.value
        .timezone;
    final types =
        ref.watch(opsTicketTypesProvider(eventId)).asData?.value ??
        const <TicketTypeOption>[];
    return Scaffold(
      appBar: AppBar(
        title: EventAppBarTitle(eventId: eventId, title: 'Campaigns'),
        bottom: const BrandRule(),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context, ref),
        icon: const Icon(Icons.add),
        label: Text(context.tr('New campaign')),
      ),
      body: RefreshIndicator(
        onRefresh: () async =>
            ref.refresh(eventCampaignsProvider(eventId).future),
        child: AsyncBody<List<Campaign>>(
          value: campaigns,
          onRetry: () => ref.invalidate(eventCampaignsProvider(eventId)),
          builder: (context, items) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              Text(
                context.tr(
                  'Share a promo code or its QR with your audience. The QR is promotional only: it opens the event page with the code applied and never admits entry.',
                ),
                style: const TextStyle(color: Brand.muted),
              ),
              const SizedBox(height: 12),
              if (items.isEmpty)
                SizedBox(
                  height: 280,
                  child: EmptyView(
                    icon: Icons.local_offer_outlined,
                    title: context.tr('No campaigns yet'),
                    message: context.tr('Create a promo code to boost sales.'),
                  ),
                ),
              for (final c in items)
                _CampaignCard(
                  campaign: c,
                  eventId: eventId,
                  timezone: timezone,
                  ticketTypes: types,
                  onEdit: () => _openForm(context, ref, campaign: c),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String discountLabel(BuildContext context, Campaign c) =>
    c.isPercent ? '-${c.discountValue}%' : '-${formatMoney(c.discountValue)}';

class _CampaignCard extends ConsumerStatefulWidget {
  const _CampaignCard({
    required this.campaign,
    required this.eventId,
    required this.ticketTypes,
    required this.onEdit,
    this.timezone,
  });

  final Campaign campaign;
  final String eventId;
  final String? timezone;
  final List<TicketTypeOption> ticketTypes;
  final VoidCallback onEdit;

  @override
  ConsumerState<_CampaignCard> createState() => _CampaignCardState();
}

class _CampaignCardState extends ConsumerState<_CampaignCard> {
  bool _busy = false;

  Future<void> _toggle() async {
    final c = widget.campaign;
    setState(() => _busy = true);
    try {
      await ref
          .read(organizerOpsRepositoryProvider)
          .setCampaignEnabled(c.id, enabled: !c.isActive);
      ref.invalidate(eventCampaignsProvider(widget.eventId));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.campaign.code));
    if (mounted) showMessage(context, 'Promo code copied.');
  }

  Future<void> _showQr() => showDialog<void>(
    context: context,
    builder: (_) => CampaignQrDialog(campaign: widget.campaign),
  );

  String _scope(BuildContext context) {
    final c = widget.campaign;
    if (c.ticketTypeIds.isEmpty) return context.tr('All ticket types');
    final names = [
      for (final id in c.ticketTypeIds)
        widget.ticketTypes
                .where((t) => t.id == id)
                .map((t) => t.name)
                .firstOrNull ??
            context.tr('Ticket type'),
    ];
    return names.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.campaign;
    final tz = widget.timezone;
    final window = tz == null
        ? ''
        : [
            if (c.startsAt != null)
              '${context.tr('From')} ${formatDateTime(c.startsAt!, tz)}',
            if (c.endsAt != null)
              '${context.tr('until')} ${formatDateTime(c.endsAt!, tz)}',
          ].join(' ');
    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  c.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              StatusPill(
                context.tr(c.isActive ? 'Active' : 'Disabled'),
                tone: c.isActive ? PillTone.success : PillTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Brand.pale,
                  borderRadius: BorderRadius.circular(Brand.radiusSm),
                ),
                child: Text(
                  c.code,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                    color: Brand.accentStrong,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                discountLabel(context, c),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(_scope(context), style: const TextStyle(color: Brand.muted)),
          if (window.isNotEmpty)
            Text(window, style: const TextStyle(color: Brand.muted)),
          Text(
            c.maxRedemptions == null
                ? '${c.redemptionCount} ${context.tr('redeemed')}'
                : '${c.redemptionCount} / ${c.maxRedemptions} ${context.tr('redeemed')}',
            style: const TextStyle(color: Brand.muted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                onPressed: _copy,
                icon: const Icon(Icons.copy, size: 18),
                label: Text(context.tr('Copy code')),
              ),
              TextButton.icon(
                onPressed: _showQr,
                icon: const Icon(Icons.qr_code_2, size: 18),
                label: Text(context.tr('QR')),
              ),
              TextButton.icon(
                onPressed: widget.onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(context.tr('Edit')),
              ),
              TextButton.icon(
                onPressed: _busy ? null : _toggle,
                icon: Icon(
                  c.isActive
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline,
                  size: 18,
                ),
                label: Text(context.tr(c.isActive ? 'Disable' : 'Enable')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The campaign's promotional QR with its explanation.
class CampaignQrDialog extends ConsumerStatefulWidget {
  const CampaignQrDialog({required this.campaign, super.key});

  final Campaign campaign;

  @override
  ConsumerState<CampaignQrDialog> createState() => _CampaignQrDialogState();
}

class _CampaignQrDialogState extends ConsumerState<CampaignQrDialog> {
  late final Future<List<int>> _qr = ref
      .read(organizerOpsRepositoryProvider)
      .campaignQr(widget.campaign.id);

  Campaign get campaign => widget.campaign;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(campaign.name),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 220,
          height: 220,
          child: FutureBuilder<List<int>>(
            future: _qr,
            builder: (context, snapshot) {
              if (snapshot.hasError) return ErrorView(error: snapshot.error!);
              final bytes = snapshot.data;
              if (bytes == null) return const LoadingView();
              return Image.memory(
                Uint8List.fromList(bytes),
                fit: BoxFit.contain,
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Text(
          context.tr(
            'Promotional QR. It opens the event page with this promo code and never admits entry.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Brand.muted),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: campaign.qrLink));
          if (context.mounted) showMessage(context, 'Link copied.');
        },
        child: Text(context.tr('Copy link')),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.tr('Close')),
      ),
    ],
  );
}

/// Create/edit sheet. Pops `true` after a successful save.
class CampaignForm extends ConsumerStatefulWidget {
  const CampaignForm({required this.eventId, this.campaign, super.key});

  final String eventId;
  final Campaign? campaign;

  @override
  ConsumerState<CampaignForm> createState() => _CampaignFormState();
}

class _CampaignFormState extends ConsumerState<CampaignForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _code;
  late final TextEditingController _value;
  late final TextEditingController _max;
  late String _type;
  late Set<String> _typeIds;
  DateTime? _startsAt;
  DateTime? _endsAt;
  bool _saving = false;
  String? _dateError;

  /// Why the server refused the last save. Shown in the sheet, because a snack
  /// bar would be hidden behind it.
  String? _saveError;

  bool get _editing => widget.campaign != null;

  @override
  void initState() {
    super.initState();
    final c = widget.campaign;
    _name = TextEditingController(text: c?.name);
    _code = TextEditingController(text: c?.code);
    _type = c?.discountType ?? 'percent';
    _value = TextEditingController(
      text: c == null
          ? ''
          : c.isPercent
          ? '${c.discountValue}'
          : '${c.discountValue / 100}'.replaceFirst(RegExp(r'\.0$'), ''),
    );
    _max = TextEditingController(text: c?.maxRedemptions?.toString());
    _typeIds = {...?c?.ticketTypeIds};
    _startsAt = c?.startsAt;
    _endsAt = c?.endsAt;
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _value.dispose();
    _max.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start, String timezone) async {
    final picked = await pickInstant(
      context,
      initial: start ? _startsAt : _endsAt,
      timezone: timezone,
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _startsAt = picked;
      } else {
        _endsAt = picked;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_startsAt != null && _endsAt != null && !_endsAt!.isAfter(_startsAt!)) {
      setState(() => _dateError = 'The end must be after the start.');
      return;
    }
    setState(() {
      _dateError = null;
      _saveError = null;
      _saving = true;
    });
    final value = _type == 'percent'
        ? int.parse(_value.text.trim())
        : parseMoneyToMinor(_value.text)!;
    final draft = CampaignDraft(
      name: _name.text.trim(),
      discountType: _type,
      discountValue: value,
      code: _code.text.trim().isEmpty ? null : _code.text.trim(),
      startsAt: _startsAt,
      endsAt: _endsAt,
      maxRedemptions: int.tryParse(_max.text.trim()),
      ticketTypeIds: _typeIds.toList(),
    );
    final repository = ref.read(organizerOpsRepositoryProvider);
    try {
      if (_editing) {
        await repository.updateCampaign(widget.campaign!.id, draft);
      } else {
        await repository.createCampaign(widget.eventId, draft);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = e is ApiException ? e.message : '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final timezone = ref
        .watch(opsEventProvider(widget.eventId))
        .asData
        ?.value
        .timezone;
    final types =
        ref.watch(opsTicketTypesProvider(widget.eventId)).asData?.value ??
        const <TicketTypeOption>[];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(_editing ? 'Edit campaign' : 'New campaign'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                maxLength: 200,
                decoration: InputDecoration(labelText: context.tr('Name')),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? context.tr('Enter a name.')
                    : null,
              ),
              TextFormField(
                controller: _code,
                maxLength: 32,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                  TextInputFormatter.withFunction(
                    (old, value) =>
                        value.copyWith(text: value.text.toUpperCase()),
                  ),
                ],
                decoration: InputDecoration(
                  labelText: context.tr('Promo code'),
                  helperText: _editing
                      ? context.tr(
                          'A new code replaces the old one. The QR keeps working.',
                        )
                      : context.tr('Leave empty to generate one.'),
                  helperMaxLines: 2,
                ),
                validator: (v) {
                  final t = (v ?? '').trim();
                  // An existing code can be changed but not removed.
                  if (!_editing && t.isEmpty) return null;
                  if (_editing && t == widget.campaign!.code) return null;
                  return t.length < 4
                      ? context.tr('Use 4 to 32 letters or digits.')
                      : null;
                },
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'percent',
                    label: Text(context.tr('Percent')),
                  ),
                  ButtonSegment(
                    value: 'fixed',
                    label: Text(context.tr('Fixed amount')),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() {
                  _type = s.first;
                  // A percentage must not silently become an amount.
                  _value.clear();
                }),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _value,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: context.tr(
                    _type == 'percent' ? 'Discount (1-100 %)' : 'Discount (₸)',
                  ),
                ),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (_type == 'percent') {
                    final n = int.tryParse(t);
                    return (n == null || n < 1 || n > 100)
                        ? context.tr('Enter a percent from 1 to 100.')
                        : null;
                  }
                  final minor = parseMoneyToMinor(t);
                  return (minor == null || minor <= 0)
                      ? context.tr('Enter an amount greater than 0.')
                      : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _max,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: context.tr('Redemption limit (optional)'),
                ),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  final n = int.tryParse(t);
                  return (n == null || n < 1)
                      ? context.tr('Enter a whole number greater than 0.')
                      : null;
                },
              ),
              const SizedBox(height: 16),
              Text(
                context.tr('Applies to'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Text(
                context.tr(
                  'Leave all unselected to apply to every ticket type.',
                ),
                style: const TextStyle(color: Brand.muted, fontSize: 13),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final t in types)
                    FilterChip(
                      label: Text(t.name),
                      selected: _typeIds.contains(t.id),
                      onSelected: (on) => setState(
                        () => on ? _typeIds.add(t.id) : _typeIds.remove(t.id),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _DateTile(
                label: 'Starts',
                value: _startsAt,
                timezone: timezone,
                onPick: timezone == null ? null : () => _pick(true, timezone),
                onClear: () => setState(() => _startsAt = null),
              ),
              _DateTile(
                label: 'Ends',
                value: _endsAt,
                timezone: timezone,
                onPick: timezone == null ? null : () => _pick(false, timezone),
                onClear: () => setState(() => _endsAt = null),
              ),
              if (_dateError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    context.tr(_dateError!),
                    style: const TextStyle(color: Brand.danger),
                  ),
                ),
              if (_editing && widget.campaign!.redemptionCount > 0)
                Text(
                  context.tr('Orders already placed keep their discount.'),
                  style: const TextStyle(color: Brand.muted, fontSize: 13),
                ),
              if (_saveError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    context.tr(_saveError!),
                    style: const TextStyle(color: Brand.danger),
                  ),
                ),
              const SizedBox(height: 20),
              GradientButton(
                label: context.tr(
                  _editing ? 'Save changes' : 'Create campaign',
                ),
                busy: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.label,
    required this.value,
    required this.onPick,
    required this.onClear,
    this.timezone,
  });

  final String label;
  final DateTime? value;
  final String? timezone;
  final VoidCallback? onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(context.tr(label)),
    subtitle: Text(
      value == null
          ? context.tr('Not set')
          : timezone == null
          ? context.tr('Loading time zone…')
          : formatDateTime(value!, timezone),
    ),
    onTap: onPick,
    trailing: value == null
        ? const Icon(Icons.event_outlined)
        : IconButton(
            tooltip: context.tr('Clear'),
            onPressed: onClear,
            icon: const Icon(Icons.close),
          ),
  );
}
