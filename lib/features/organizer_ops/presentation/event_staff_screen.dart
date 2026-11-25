import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/organizer_ops/data/ops_repository.dart';
import 'package:biletflow/features/organizer_ops/domain/ops_models.dart';
import 'package:biletflow/features/organizer_ops/presentation/ops_common.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

final eventStaffProvider = FutureProvider.autoDispose
    .family<List<StaffMember>, String>(
      (ref, eventId) =>
          ref.watch(organizerOpsRepositoryProvider).staff(eventId),
    );

/// Check-in staff (event admins) of one event.
class EventStaffScreen extends ConsumerStatefulWidget {
  const EventStaffScreen({required this.eventId, super.key});

  final String eventId;

  @override
  ConsumerState<EventStaffScreen> createState() => _EventStaffScreenState();
}

class _EventStaffScreenState extends ConsumerState<EventStaffScreen> {
  final _email = TextEditingController();
  bool _adding = false;
  String? _addError;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  bool get _emailValid =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim());

  Future<void> _add() async {
    if (!_emailValid) {
      setState(() => _addError = 'Enter a valid email address.');
      return;
    }
    setState(() {
      _adding = true;
      _addError = null;
    });
    try {
      await ref
          .read(organizerOpsRepositoryProvider)
          .addStaff(widget.eventId, _email.text);
      if (!mounted) return;
      _email.clear();
      ref.invalidate(eventStaffProvider(widget.eventId));
      showMessage(context, 'Event Admin added.');
      setState(() => _adding = false);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _adding = false;
        _addError = e.statusCode == 404
            ? 'No BiletFlow account uses this email. Ask them to register first.'
            : e.message;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _adding = false;
        _addError = 'Something went wrong.';
      });
    }
  }

  Future<void> _remove(StaffMember member) async {
    final ok = await confirmDialog(
      context,
      title: 'Remove this staff member?',
      message: 'This person will no longer be able to check in guests.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref
          .read(organizerOpsRepositoryProvider)
          .removeStaff(widget.eventId, member.userId);
      if (!mounted) return;
      ref.invalidate(eventStaffProvider(widget.eventId));
      showMessage(context, 'Staff member removed.');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final staff = ref.watch(eventStaffProvider(widget.eventId));
    return Scaffold(
      appBar: AppBar(
        title: EventAppBarTitle(
          eventId: widget.eventId,
          title: 'Check-in staff',
        ),
        bottom: const BrandRule(),
      ),
      body: RefreshIndicator(
        onRefresh: () async =>
            ref.refresh(eventStaffProvider(widget.eventId).future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr('Add an Event Admin'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.tr(
                      'Event Admins can scan tickets and look up attendees for this event. The person needs a BiletFlow account.',
                    ),
                    style: const TextStyle(color: Brand.muted),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    onSubmitted: (_) => _add(),
                    decoration: InputDecoration(
                      labelText: context.tr('Email'),
                      errorText: _addError == null
                          ? null
                          : context.tr(_addError!),
                      errorMaxLines: 3,
                    ),
                  ),
                  const SizedBox(height: 12),
                  GradientButton(
                    label: context.tr('Add staff'),
                    icon: Icons.person_add_alt,
                    busy: _adding,
                    onPressed: _add,
                  ),
                ],
              ),
            ),
            SectionTitle(context.tr('Current staff')),
            AsyncBody<List<StaffMember>>(
              value: staff,
              onRetry: () => ref.invalidate(eventStaffProvider(widget.eventId)),
              builder: (context, members) {
                if (members.isEmpty) {
                  return SizedBox(
                    height: 220,
                    child: EmptyView(
                      icon: Icons.badge_outlined,
                      title: context.tr('No check-in staff yet'),
                      message: context.tr('Add an Event Admin by email above.'),
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final m in members)
                      InfoCard(
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: Brand.pale,
                              foregroundColor: Brand.accentStrong,
                              child: Text(initials(m.fullName)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    m.fullName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    m.email,
                                    style: const TextStyle(color: Brand.muted),
                                  ),
                                  const SizedBox(height: 4),
                                  StatusPill(
                                    context.tr('Event Admin'),
                                    tone: PillTone.info,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: context.tr('Remove'),
                              onPressed: () => _remove(m),
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Brand.danger,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
