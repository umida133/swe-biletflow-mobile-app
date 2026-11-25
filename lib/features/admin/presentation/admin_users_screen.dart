import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/features/admin/presentation/admin_widgets.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  final _list = GlobalKey<AdminPagedListState<AdminUser>>();
  String _q = '';
  String? _status;
  String? _role;

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(adminRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Users'))),
      body: AdminPagedList<AdminUser>(
        key: _list,
        queryKey: (_q, _status, _role),
        fetch: (limit, offset) => repo.users(
          q: _q,
          status: _status,
          role: _role,
          limit: limit,
          offset: offset,
        ),
        emptyTitle: 'No users match these filters.',
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminSearchField(
              hint: 'Search by name or email',
              initial: _q,
              onSubmitted: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 12),
            AdminFilterChips<String>(
              options: const [
                ('All statuses', null),
                ('Active', 'active'),
                ('Suspended', 'suspended'),
              ],
              selected: _status,
              onChanged: (v) => setState(() => _status = v),
            ),
            const SizedBox(height: 8),
            AdminFilterChips<String>(
              options: const [
                ('All roles', null),
                ('Attendee', 'attendee'),
                ('Organizer', 'organizer'),
                ('Platform admin', 'platform_admin'),
              ],
              selected: _role,
              onChanged: (v) => setState(() => _role = v),
            ),
          ],
        ),
        itemBuilder: (context, user) => AdminUserCard(
          user: user,
          onTap: () => showAdminUserSheet(
            context,
            user.id,
            onChanged: () => _list.currentState?.reload(),
          ),
        ),
      ),
    );
  }
}

class AdminUserCard extends StatelessWidget {
  const AdminUserCard({required this.user, required this.onTap, super.key});

  final AdminUser user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InfoCard(
    onTap: onTap,
    child: Row(
      children: [
        CircleAvatar(
          backgroundColor: Brand.pale,
          foregroundColor: Brand.accentStrong,
          child: Text(initials(user.fullName.isEmpty ? '?' : user.fullName)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.fullName,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(user.email, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final role in user.roles)
                    StatusPill(context.tr(humanize(role)), tone: PillTone.info),
                  StatusPill(
                    context.tr(humanize(user.status)),
                    tone: userStatusTone(user.status),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Icon(Icons.chevron_right, color: Brand.muted),
      ],
    ),
  );
}

Future<void> showAdminUserSheet(
  BuildContext context,
  String userId, {
  VoidCallback? onChanged,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _UserSheet(userId: userId, onChanged: onChanged),
);

class _UserSheet extends ConsumerStatefulWidget {
  const _UserSheet({required this.userId, this.onChanged});

  final String userId;
  final VoidCallback? onChanged;

  @override
  ConsumerState<_UserSheet> createState() => _UserSheetState();
}

class _UserSheetState extends ConsumerState<_UserSheet> {
  AdminUser? _user;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final user = await ref.read(adminRepositoryProvider).user(widget.userId);
      if (mounted) setState(() => _user = user);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _toggle(AdminUser user) async {
    final repo = ref.read(adminRepositoryProvider);
    final Future<AdminUser> action;
    if (user.isSuspended) {
      final ok = await confirmDialog(
        context,
        title: context
            .tr('Reinstate {name}?')
            .replaceAll('{name}', user.fullName),
        message: 'The user will be able to sign in again.',
        confirmLabel: 'Reinstate',
      );
      if (!ok) return;
      action = repo.unsuspendUser(user.id);
    } else {
      final reason = await askReason(
        context,
        title: context
            .tr('Suspend {name}?')
            .replaceAll('{name}', user.fullName),
        confirmLabel: context.tr('Suspend'),
      );
      if (reason == null) return;
      action = repo.suspendUser(user.id, reason);
    }
    setState(() => _busy = true);
    try {
      final updated = await action;
      if (!mounted) return;
      setState(() {
        _user = updated;
        _busy = false;
      });
      widget.onChanged?.call();
      showMessage(
        context,
        updated.isSuspended ? 'User suspended.' : 'User reinstated.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(authControllerProvider).user;
    final user = _user;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: user == null
          ? SizedBox(
              height: 220,
              child: _error == null
                  ? const LoadingView()
                  : ErrorView(error: _error!, onRetry: _load),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(user.email),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final role in user.roles)
                      StatusPill(
                        context.tr(humanize(role)),
                        tone: PillTone.info,
                      ),
                    StatusPill(
                      context.tr(humanize(user.status)),
                      tone: userStatusTone(user.status),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                InfoRow(
                  context.tr('Email verified'),
                  context.tr(user.emailVerified ? 'Yes' : 'No'),
                ),
                if (user.createdAt != null)
                  InfoRow(
                    context.tr('Joined'),
                    formatDateTime(user.createdAt!),
                  ),
                if (user.suspendedReason != null)
                  InfoRow(context.tr('Reason'), user.suspendedReason!),
                const SizedBox(height: 16),
                if (me?.id != user.id)
                  SizedBox(
                    width: double.infinity,
                    child: user.isSuspended
                        ? GradientButton(
                            label: context.tr('Reinstate'),
                            icon: Icons.lock_open,
                            busy: _busy,
                            onPressed: () => _toggle(user),
                          )
                        : OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Brand.danger,
                              minimumSize: const Size.fromHeight(52),
                            ),
                            onPressed: _busy ? null : () => _toggle(user),
                            icon: const Icon(Icons.block),
                            label: Text(context.tr('Suspend')),
                          ),
                  ),
              ],
            ),
    );
  }
}
