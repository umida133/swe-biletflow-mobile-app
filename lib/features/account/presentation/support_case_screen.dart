import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/account/data/support_repository.dart';
import 'package:biletflow/features/account/domain/support_models.dart';
import 'package:biletflow/features/account/presentation/support_widgets.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

class SupportCaseScreen extends ConsumerStatefulWidget {
  const SupportCaseScreen({required this.caseId, super.key});

  final String caseId;

  @override
  ConsumerState<SupportCaseScreen> createState() => _SupportCaseScreenState();
}

class _SupportCaseScreenState extends ConsumerState<SupportCaseScreen> {
  final _composer = TextEditingController();
  final _scroll = ScrollController();
  SupportCase? _case;
  Object? _error;
  bool _loading = true;
  bool _sending = false;
  bool _resolving = false;

  SupportRepository get _repo => ref.read(supportRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _case == null;
      _error = null;
    });
    try {
      final loaded = await _repo.get(widget.caseId);
      if (!mounted) return;
      setState(() => _case = loaded);
    } on Object catch (e) {
      if (!mounted) return;
      if (_case == null) {
        _error = e;
      } else {
        showError(context, e);
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _send() async {
    final text = _composer.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _repo.post(widget.caseId, text);
      _composer.clear();
      await _load();
      _scrollToEnd();
    } on Object catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) setState(() => _sending = false);
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _resolve() async {
    final ok = await confirmDialog(
      context,
      title: 'Mark as resolved?',
      message: 'You can reopen it by sending another message.',
      confirmLabel: 'Mark resolved',
    );
    if (!ok || !mounted) return;
    setState(() => _resolving = true);
    try {
      await _repo.markResolved(widget.caseId);
      await _load();
    } on Object catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) setState(() => _resolving = false);
  }

  /// Staff action: change the status or take the case. The backend decides
  /// who really is staff (event organizer, assignee, platform admin).
  Future<void> _manage({SupportStatus? status, String? assigneeId}) async {
    setState(() => _resolving = true);
    try {
      await _repo.manage(widget.caseId, status: status, assigneeId: assigneeId);
      await _load();
    } on Object catch (e) {
      if (mounted) {
        if (e is ApiException && e.statusCode == 403) {
          showMessage(context, 'You cannot manage this support request.');
        } else {
          showError(context, e);
        }
      }
    }
    if (mounted) setState(() => _resolving = false);
  }

  @override
  Widget build(BuildContext context) {
    final current = _case;
    final me = ref.watch(authControllerProvider).user;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Support request')),
        actions: [
          IconButton(
            tooltip: context.tr('Refresh'),
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: _loading && current == null
          ? const LoadingView()
          : current == null
          ? ErrorView(error: _error ?? 'Something went wrong.', onRetry: _load)
          : _thread(context, current, me?.id),
    );
  }

  Widget _thread(BuildContext context, SupportCase c, String? myId) {
    final canResolve = myId == c.openedByUserId && !c.isResolved;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.subject, style: Theme.of(context).textTheme.titleLarge),
              if (c.eventTitle != null) Text(c.eventTitle!),
              if (myId != c.openedByUserId && c.requesterLine != null)
                Text(
                  '${context.tr('Requester')}: ${c.requesterLine}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        SupportStatusPill(c.status),
                        SupportCategoryPill(c.category),
                      ],
                    ),
                  ),
                  if (canResolve)
                    TextButton.icon(
                      onPressed: _resolving ? null : _resolve,
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: Text(context.tr('Mark resolved')),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (_looksLikeStaff(c, myId)) _staffPanel(context, c, myId!),
        const Divider(height: 1),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView.builder(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: c.messages.length,
              itemBuilder: (context, i) => _Bubble(
                message: c.messages[i],
                mine: c.messages[i].senderUserId == myId,
              ),
            ),
          ),
        ),
        if (c.isResolved)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              context.tr('This request is resolved. Reply to reopen it.'),
              style: const TextStyle(color: Brand.muted, fontSize: 12),
            ),
          ),
        _composerBar(context),
      ],
    );
  }

  bool _looksLikeStaff(SupportCase c, String? myId) {
    final me = ref.read(authControllerProvider).user;
    if (me == null || myId == null) return false;
    if (me.isPlatformAdmin) return true;
    if (c.assignedToUserId == myId) return true;
    // Organizers manage the cases raised about an event.
    return me.isOrganizer && c.eventId != null;
  }

  Widget _staffPanel(BuildContext context, SupportCase c, String myId) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final s in SupportStatus.values)
                  ChoiceChip(
                    label: Text(context.tr(s.label)),
                    selected: c.status == s,
                    onSelected: _resolving || c.status == s
                        ? null
                        : (_) => _manage(status: s),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: c.assignedToUserId == myId
                  ? Text(
                      context.tr('Assigned to you'),
                      style: const TextStyle(color: Brand.muted, fontSize: 12),
                    )
                  : TextButton.icon(
                      onPressed: _resolving
                          ? null
                          : () => _manage(assigneeId: myId),
                      icon: const Icon(Icons.person_add_alt, size: 18),
                      label: Text(context.tr('Assign to me')),
                    ),
            ),
          ],
        ),
      );

  Widget _composerBar(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _composer,
              enabled: !_sending,
              minLines: 1,
              maxLines: 5,
              maxLength: 5000,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(
                hintText: context.tr('Write a reply'),
                counterText: '',
              ),
            ),
          ),
          IconButton(
            tooltip: context.tr('Send'),
            onPressed: _sending ? null : _send,
            icon: _sending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send, color: Brand.orange),
          ),
        ],
      ),
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine});

  final SupportMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) => Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.82,
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: mine ? Brand.pale : Colors.white,
          borderRadius: BorderRadius.circular(Brand.radiusMd),
          border: Border.all(color: Brand.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${message.senderName} · ${formatDateTime(message.sentAt)}',
              style: const TextStyle(color: Brand.muted, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(message.body),
          ],
        ),
      ),
    ),
  );
}
