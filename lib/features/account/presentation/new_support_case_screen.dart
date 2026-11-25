import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/account/data/support_repository.dart';
import 'package:biletflow/features/account/domain/support_models.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

const _subjectMax = 200;
const _messageMax = 5000;

class NewSupportCaseScreen extends ConsumerStatefulWidget {
  const NewSupportCaseScreen({
    this.eventId,
    this.orderId,
    this.ticketId,
    this.kind,
    this.about,
    super.key,
  });

  final String? eventId;
  final String? orderId;
  final String? ticketId;
  final String? kind;
  final String? about;

  @override
  ConsumerState<NewSupportCaseScreen> createState() =>
      _NewSupportCaseScreenState();
}

class _NewSupportCaseScreenState extends ConsumerState<NewSupportCaseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subject = TextEditingController();
  late final TextEditingController _message;
  SupportCategory? _category;
  String? _kind;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final about = widget.about?.trim();
    _message = TextEditingController(
      text: about == null || about.isEmpty ? '' : '$about\n\n',
    );
  }

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  String get _effectiveKind =>
      _kind ??
      widget.kind ??
      (ref.read(authControllerProvider).user?.isOrganizer == true
          ? 'organizer'
          : 'attendee');

  Future<void> _send() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _sending = true);
    try {
      final created = await ref
          .read(supportRepositoryProvider)
          .open(
            kind: _effectiveKind,
            category: _category!,
            subject: _subject.text,
            message: _message.text,
            eventId: widget.eventId,
            orderId: widget.orderId,
            ticketId: widget.ticketId,
          );
      if (!mounted) return;
      context.pushReplacement(AppRoutes.supportCase(created.id));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOrganizer =
        ref.watch(authControllerProvider).user?.isOrganizer == true;
    final contextChips = [
      if (widget.eventId != null) context.tr('Event'),
      if (widget.orderId != null) context.tr('Order'),
      if (widget.ticketId != null) context.tr('Ticket'),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('New support request'))),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (contextChips.isNotEmpty) ...[
                Text(
                  context.tr('Included with your request'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final c in contextChips)
                      Chip(
                        avatar: const Icon(Icons.link, size: 16),
                        label: Text(c),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (isOrganizer) ...[
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'attendee',
                      label: Text(context.tr('Attendee question')),
                    ),
                    ButtonSegment(
                      value: 'organizer',
                      label: Text(context.tr('Organizer request')),
                    ),
                  ],
                  selected: {_effectiveKind},
                  onSelectionChanged: (s) => setState(() => _kind = s.first),
                ),
                const SizedBox(height: 16),
              ],
              DropdownButtonFormField<SupportCategory>(
                initialValue: _category,
                decoration: InputDecoration(
                  labelText: context.tr('What is it about?'),
                ),
                hint: Text(context.tr('Choose a topic')),
                items: [
                  for (final c in SupportCategory.values)
                    DropdownMenuItem(
                      value: c,
                      child: Text(context.tr(c.label)),
                    ),
                ],
                onChanged: _sending ? null : (c) => _category = c,
                validator: (c) =>
                    c == null ? context.tr('Choose a topic.') : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _subject,
                enabled: !_sending,
                maxLength: _subjectMax,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: context.tr('Subject')),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? context.tr('Add a short subject.')
                    : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _message,
                enabled: !_sending,
                maxLength: _messageMax,
                minLines: 5,
                maxLines: 10,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  labelText: context.tr('Message'),
                  helperText: context.tr(
                    'Don’t include card numbers or passwords.',
                  ),
                  alignLabelWithHint: true,
                ),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? context.tr('Write a message.')
                    : null,
              ),
              const SizedBox(height: 20),
              GradientButton(
                label: context.tr('Send request'),
                busy: _sending,
                onPressed: _send,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
