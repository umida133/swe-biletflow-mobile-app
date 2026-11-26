import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/organizer/data/organizer_events_repository.dart';
import 'package:biletflow/features/organizer/domain/event_validation.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';
import 'package:biletflow/features/organizer/domain/venue_models.dart';
import 'package:biletflow/features/organizer/presentation/cover_image_section.dart';
import 'package:biletflow/features/organizer/presentation/organizer_labels.dart';
import 'package:biletflow/features/organizer/presentation/organizer_providers.dart';
import 'package:biletflow/features/organizer/presentation/venue_picker.dart';
import 'package:biletflow/features/organizer/presentation/zone_time.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Create ([eventId] null) or edit an event.
class EventFormScreen extends ConsumerWidget {
  const EventFormScreen({this.eventId, super.key});

  final String? eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = eventId;
    final title = id == null ? 'Create event' : 'Edit event';
    if (id == null) {
      return _FormScaffold(title: title, child: const _EventForm());
    }
    final event = ref.watch(organizerEventProvider(id));
    return _FormScaffold(
      title: title,
      child: AsyncBody<OrganizerEvent>(
        value: event,
        onRetry: () => ref.invalidate(organizerEventProvider(id)),
        builder: (context, e) => _EventForm(event: e),
      ),
    );
  }
}

class _FormScaffold extends StatelessWidget {
  const _FormScaffold({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr(title)), bottom: const BrandRule()),
    body: child,
  );
}

class _EventForm extends ConsumerStatefulWidget {
  const _EventForm({this.event});

  final OrganizerEvent? event;

  @override
  ConsumerState<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends ConsumerState<_EventForm> {
  late final _title = TextEditingController(text: widget.event?.title);
  late final _description = TextEditingController(
    text: widget.event?.description,
  );
  late final _venue = TextEditingController(text: widget.event?.locationName);
  late final _address = TextEditingController(
    text: widget.event?.locationAddress,
  );
  late final _capacity = TextEditingController(
    text: widget.event == null ? '' : '${widget.event!.capacity}',
  );
  late final _refundPolicy = TextEditingController(
    text: widget.event?.refundPolicy,
  );
  late String? _venueId = widget.event?.venueId;
  late String? _category = widget.event?.category?.toLowerCase();
  late String _timezone = widget.event?.timezone ?? defaultTimeZone;
  late String _visibility = widget.event?.visibility ?? 'public';
  late String _seating = widget.event?.seatingMode ?? 'general_admission';
  late DateTime? _startsAt = _wall(widget.event?.startsAt);
  late DateTime? _endsAt = _wall(widget.event?.endsAt);
  late DateTime? _opens = _wall(widget.event?.registrationOpensAt);
  late DateTime? _closes = _wall(widget.event?.registrationClosesAt);
  Map<String, String> _errors = {};
  bool _saving = false;

  bool get _editing => widget.event != null;

  DateTime? _wall(DateTime? instant) => instant == null
      ? null
      : instantToWall(instant, widget.event?.timezone ?? defaultTimeZone);

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _venue.dispose();
    _address.dispose();
    _capacity.dispose();
    _refundPolicy.dispose();
    super.dispose();
  }

  String? _err(String field) => _errors[field];

  /// Selects a hall and fills in the fields that are still empty from it.
  void _selectVenue(VenueSummary venue) {
    setState(() {
      _venueId = venue.id;
      _errors = {..._errors}..remove('venue');
      if (_venue.text.trim().isEmpty) _venue.text = venue.name;
      if (_address.text.trim().isEmpty) _address.text = venue.fullAddress;
      if (_capacity.text.trim().isEmpty && venue.seatsTotal > 0) {
        _capacity.text = '${venue.seatsTotal}';
      }
    });
  }

  Future<void> _save() async {
    final values = EventFormValues(
      title: _title.text,
      description: _description.text,
      category: _category,
      locationName: _venue.text,
      locationAddress: _address.text,
      startsAt: _startsAt,
      endsAt: _endsAt,
      timezone: _timezone,
      capacity: _capacity.text,
      registrationOpensAt: _opens,
      registrationClosesAt: _closes,
      seatingMode: _seating,
      venueId: _venueId,
      refundPolicy: _refundPolicy.text,
    );
    final errors = validateEventForm(
      values,
      creating: !_editing,
      now: DateTime.now().toUtc(),
    );
    setState(() => _errors = errors);
    if (errors.isNotEmpty) {
      showMessage(context, 'Fix the highlighted fields to continue.');
      return;
    }
    String? blankToNull(String s) => s.trim().isEmpty ? null : s.trim();
    final draft = EventDraft(
      title: _title.text.trim(),
      description: blankToNull(_description.text),
      category: _category,
      locationName: _venue.text.trim(),
      locationAddress: blankToNull(_address.text),
      startsAt: wallToInstant(_startsAt!, _timezone),
      endsAt: wallToInstant(_endsAt!, _timezone),
      timezone: _timezone,
      visibility: _visibility,
      capacity: int.parse(_capacity.text.trim()),
      seatingMode: _seating,
      // Leaving assigned seating also releases the hall.
      venueId: _seating == 'assigned'
          ? _venueId
          : (widget.event?.isAssigned ?? false)
          ? null
          : widget.event?.venueId,
      refundPolicy: blankToNull(_refundPolicy.text),
      registrationOpensAt: _opens == null
          ? null
          : wallToInstant(_opens!, _timezone),
      registrationClosesAt: _closes == null
          ? null
          : wallToInstant(_closes!, _timezone),
    );
    setState(() => _saving = true);
    final repo = ref.read(organizerEventsRepositoryProvider);
    try {
      final saved = _editing
          ? await repo.update(widget.event!.id, draft)
          : await repo.create(draft);
      ref.invalidate(organizerEventProvider(saved.id));
      if (!mounted) return;
      if (_editing) {
        showMessage(context, 'Event saved.');
        context.pop();
      } else {
        context.pushReplacement(AppRoutes.organizerEvent(saved.id));
      }
    } on Object catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    if (event != null && event.isCancelled) {
      return EmptyView(
        icon: Icons.block,
        title: context.tr('This event is cancelled'),
        message: context.tr('Cancelled events can no longer be edited.'),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (event != null && event.isPublished)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: InfoCard(
              child: Text(
                context.tr(
                  'This event is published. Some changes may be rejected once tickets are sold.',
                ),
              ),
            ),
          ),
        if (event != null) ...[
          SectionTitle(context.tr('Cover image')),
          CoverImageSection(event: event),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              context.tr(
                'You can add a cover image on the event overview once the draft is created.',
              ),
              style: const TextStyle(color: Brand.muted, fontSize: 13),
            ),
          ),
        SectionTitle(context.tr('Event details')),
        TextField(
          controller: _title,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          decoration: _dec('Event title', 'title'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _description,
          minLines: 4,
          maxLines: 8,
          textCapitalization: TextCapitalization.sentences,
          decoration: _dec('Description', 'description'),
        ),
        const SizedBox(height: 16),
        Text(
          context.tr('Category'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in {...eventCategories, ?_category})
              ChoiceChip(
                label: Text(categoryLabel(context, c)),
                selected: _category == c,
                onSelected: (_) => setState(() => _category = c),
              ),
          ],
        ),
        if (_err('category') != null) _ErrorText(_err('category')!),
        SectionTitle(context.tr('Venue, date and time')),
        TextField(
          controller: _venue,
          decoration: _dec('Venue name', 'locationName'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _address,
          decoration: _dec('Street address', 'locationAddress'),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _timezone,
          decoration: InputDecoration(
            labelText: context.tr('Time zone'),
            helperText: context.tr(
              'Every time for this event uses this time zone.',
            ),
          ),
          items: [
            for (final tz in {...eventTimeZones, _timezone})
              DropdownMenuItem(value: tz, child: Text(tz)),
          ],
          onChanged: (v) => setState(() => _timezone = v ?? _timezone),
        ),
        const SizedBox(height: 12),
        DateTimeField(
          label: 'Starts',
          value: _startsAt,
          errorText: _err('startsAt'),
          onChanged: (v) => setState(() => _startsAt = v),
        ),
        const SizedBox(height: 12),
        DateTimeField(
          label: 'Ends',
          value: _endsAt,
          errorText: _err('endsAt'),
          onChanged: (v) => setState(() => _endsAt = v),
        ),
        SectionTitle(context.tr('Registration and visibility')),
        TextField(
          controller: _capacity,
          keyboardType: TextInputType.number,
          decoration: _dec(
            'Capacity',
            'capacity',
            helper: 'Maximum number of attendees.',
          ),
        ),
        const SizedBox(height: 12),
        DateTimeField(
          label: 'Registration opens (optional)',
          value: _opens,
          optional: true,
          errorText: _err('registrationOpensAt'),
          onChanged: (v) => setState(() => _opens = v),
        ),
        const SizedBox(height: 12),
        DateTimeField(
          label: 'Registration closes (optional)',
          value: _closes,
          optional: true,
          errorText: _err('registrationClosesAt'),
          onChanged: (v) => setState(() => _closes = v),
        ),
        const SizedBox(height: 16),
        Text(
          context.tr('Visibility'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            for (final v in eventVisibilities)
              ButtonSegment(value: v, label: Text(visibilityLabel(context, v))),
          ],
          selected: {_visibility},
          onSelectionChanged: (s) => setState(() => _visibility = s.first),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            visibilityHint(context, _visibility),
            style: const TextStyle(color: Brand.muted, fontSize: 13),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          context.tr('Seating'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: 'general_admission',
              label: Text(context.tr('General admission')),
            ),
            ButtonSegment(
              value: 'assigned',
              label: Text(context.tr('Assigned seats')),
            ),
          ],
          selected: {_seating},
          onSelectionChanged: (s) => setState(() => _seating = s.first),
        ),
        if (_seating == 'assigned') ...[
          const SizedBox(height: 12),
          VenueField(
            venueId: _venueId,
            capacity: _capacity,
            errorText: _err('venue'),
            onSelected: _selectVenue,
          ),
        ],
        SectionTitle(context.tr('Refund policy')),
        TextField(
          controller: _refundPolicy,
          minLines: 3,
          maxLines: 8,
          maxLength: 2000,
          textCapitalization: TextCapitalization.sentences,
          decoration: _dec(
            'Refund policy (optional)',
            'refundPolicy',
            helper: 'Tell buyers when and how they can get their money back.',
          ).copyWith(helperMaxLines: 2),
        ),
        const SizedBox(height: 28),
        GradientButton(
          label: context.tr(_editing ? 'Save changes' : 'Create event'),
          busy: _saving,
          onPressed: _save,
        ),
      ],
    );
  }

  InputDecoration _dec(String label, String field, {String? helper}) =>
      InputDecoration(
        labelText: context.tr(label),
        helperText: helper == null ? null : context.tr(helper),
        errorText: _err(field) == null ? null : context.tr(_err(field)!),
      );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      context.tr(text),
      style: const TextStyle(color: Brand.danger, fontSize: 13),
    ),
  );
}
