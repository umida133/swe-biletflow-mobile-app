import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/account/presentation/notifications_providers.dart';
import 'package:biletflow/features/auth/data/auth_repository.dart';
import 'package:biletflow/features/auth/domain/app_user.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

const _languages = {'en': 'English', 'ru': 'Русский', 'kk': 'Қазақша'};

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _name = TextEditingController();
  final _nameKey = GlobalKey<FormState>();
  bool _savingName = false;
  bool _resending = false;

  @override
  void initState() {
    super.initState();
    _name.text = ref.read(authControllerProvider).user?.name ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _saveName(AppUser user) async {
    if (!(_nameKey.currentState?.validate() ?? false)) return;
    setState(() => _savingName = true);
    try {
      final updated = await ref
          .read(authRepositoryProvider)
          .updateProfile(fullName: _name.text.trim());
      if (!mounted) return;
      ref.read(authControllerProvider.notifier).updateUser(updated);
      showMessage(context, 'Profile saved.');
    } on Object catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) setState(() => _savingName = false);
  }

  Future<void> _setLanguage(String code) async {
    ref.read(localeProvider.notifier).set(code);
    try {
      await ref.read(authRepositoryProvider).updateProfile(locale: code);
    } on Object {
      /* The choice still applies on this device when saving fails. */
    }
  }

  Future<void> _resend(AppUser user) async {
    setState(() => _resending = true);
    try {
      await ref.read(authRepositoryProvider).resendVerification(user.email);
      if (mounted) showMessage(context, 'Verification email sent.');
    } on Object catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) setState(() => _resending = false);
  }

  Future<void> _signOut() async {
    final ok = await confirmDialog(
      context,
      title: 'Sign out?',
      message: 'You will need to sign in again to see your tickets.',
      confirmLabel: 'Sign out',
      destructive: true,
    );
    if (ok && mounted) {
      await ref.read(authControllerProvider.notifier).signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Account'))),
      body: user == null
          ? const LoadingView()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _profileCard(context, user),
                SectionTitle(context.tr('Language')),
                _languageSelector(context),
                SectionTitle(context.tr('Shortcuts')),
                _shortcuts(context, user),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: _signOut,
                  icon: const Icon(Icons.logout),
                  label: Text(context.tr('Sign out')),
                ),
                const SizedBox(height: 24),
                Center(
                  child: Text(
                    'BiletFlow',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _profileCard(BuildContext context, AppUser user) => InfoCard(
    child: Form(
      key: _nameKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: Brand.pale,
                child: Text(
                  initials(user.name.isEmpty ? user.email : user.name),
                  style: const TextStyle(
                    color: Brand.accentStrong,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      user.email,
                      style: const TextStyle(color: Brand.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusPill(
                context.tr(user.emailVerified ? 'Verified' : 'Not verified'),
                tone: user.emailVerified ? PillTone.success : PillTone.warning,
              ),
              for (final role in user.roles)
                StatusPill(context.tr(_roleLabel(role)), tone: PillTone.accent),
              if (!user.emailVerified)
                TextButton(
                  onPressed: _resending ? null : () => _resend(user),
                  child: Text(context.tr('Resend verification email')),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _name,
            enabled: !_savingName,
            maxLength: 200,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(labelText: context.tr('Full name')),
            validator: (v) => (v ?? '').trim().isEmpty
                ? context.tr('Enter your name.')
                : null,
            onFieldSubmitted: (_) => _saveName(user),
          ),
          const SizedBox(height: 8),
          GradientButton(
            label: context.tr('Save'),
            busy: _savingName,
            onPressed: () => _saveName(user),
          ),
        ],
      ),
    ),
  );

  String _roleLabel(AppRole role) => switch (role) {
    AppRole.attendee => 'Attendee',
    AppRole.organizer => 'Organizer',
    AppRole.platformAdmin => 'Platform admin',
  };

  Widget _languageSelector(BuildContext context) {
    final current = ref.watch(localeProvider).languageCode;
    return SegmentedButton<String>(
      segments: [
        for (final e in _languages.entries)
          ButtonSegment(value: e.key, label: Text(e.value)),
      ],
      selected: {current},
      showSelectedIcon: false,
      onSelectionChanged: (s) => _setLanguage(s.first),
    );
  }

  Widget _shortcuts(BuildContext context, AppUser user) {
    final unread = ref.watch(unreadNotificationsProvider).value ?? 0;
    Widget tile(
      IconData icon,
      String label,
      String route, {
      Widget? trailing,
    }) => ListTile(
      leading: Icon(icon, color: Brand.accentStrong),
      title: Text(context.tr(label)),
      trailing: trailing ?? const Icon(Icons.chevron_right),
      onTap: () => context.push(route),
    );
    return Card(
      child: Column(
        children: [
          tile(Icons.receipt_long_outlined, 'My orders', AppRoutes.orders),
          const Divider(height: 1),
          tile(
            Icons.notifications_none,
            'Notifications',
            AppRoutes.notifications,
            trailing: unread > 0
                ? Badge(
                    label: Text(unread > 9 ? '9+' : '$unread'),
                    backgroundColor: Brand.orange,
                  )
                : null,
          ),
          const Divider(height: 1),
          tile(Icons.support_agent, 'Support', AppRoutes.support),
          if (user.isOrganizer) ...[
            const Divider(height: 1),
            tile(
              Icons.storefront_outlined,
              'Organizer profile',
              AppRoutes.organizerProfile,
            ),
          ],
        ],
      ),
    );
  }
}
