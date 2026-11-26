import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/organizer_ops/data/ops_repository.dart';
import 'package:biletflow/features/organizer_ops/domain/ops_models.dart';
import 'package:biletflow/features/organizer_ops/presentation/paid_sales_screen.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

final organizerProfileProvider = FutureProvider.autoDispose<OrganizerProfile?>(
  (ref) => ref.watch(organizerOpsRepositoryProvider).profile(),
);

final payoutAccountsProvider = FutureProvider.autoDispose<List<PayoutAccount>>(
  (ref) => ref.watch(organizerOpsRepositoryProvider).payoutAccounts(),
);

final organizerChecklistProvider =
    FutureProvider.autoDispose<ActivationChecklist>(
      (ref) => ref.watch(organizerOpsRepositoryProvider).checklist(),
    );

/// The organizer's own account: profile, verification, payouts, checklist.
class OrganizerProfileScreen extends ConsumerWidget {
  const OrganizerProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(organizerProfileProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Organizer profile')),
        bottom: const BrandRule(),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref
            ..invalidate(payoutAccountsProvider)
            ..invalidate(organizerChecklistProvider)
            ..invalidate(organizerProfileProvider);
          await ref.read(organizerProfileProvider.future);
        },
        child: AsyncBody<OrganizerProfile?>(
          value: profile,
          onRetry: () => ref.invalidate(organizerProfileProvider),
          builder: (context, p) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: p == null
                ? [const _ProfileForm(profile: null)]
                : [
                    _ProfileForm(profile: p),
                    _VerificationSection(profile: p),
                    const _PayoutSection(),
                    SectionTitle(context.tr('Paid sales checklist')),
                    const _ChecklistSection(),
                  ],
          ),
        ),
      ),
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.profile});

  final OrganizerProfile? profile;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.profile?.displayName);
    _email = TextEditingController(text: widget.profile?.contactEmail);
    _phone = TextEditingController(text: widget.profile?.contactPhone);
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final repository = ref.read(organizerOpsRepositoryProvider);
    try {
      if (widget.profile == null) {
        await repository.createProfile(
          displayName: _name.text,
          email: _email.text,
          phone: _phone.text,
        );
      } else {
        await repository.updateProfile(
          displayName: _name.text,
          email: _email.text,
          phone: _phone.text,
        );
      }
      if (!mounted) return;
      ref
        ..invalidate(organizerProfileProvider)
        ..invalidate(organizerChecklistProvider);
      showMessage(context, 'Profile saved.');
      setState(() => _saving = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final creating = widget.profile == null;
    return InfoCard(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr(
                creating ? 'Create your organizer profile' : 'Profile',
              ),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (creating) ...[
              const SizedBox(height: 6),
              Text(
                context.tr(
                  'You need an organizer profile before you can manage events and sell tickets.',
                ),
                style: const TextStyle(color: Brand.muted),
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _name,
              maxLength: 200,
              decoration: InputDecoration(
                labelText: context.tr('Display name'),
              ),
              validator: (v) => (v ?? '').trim().isEmpty
                  ? context.tr('Enter a display name.')
                  : null,
            ),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: context.tr('Contact email'),
              ),
              validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return null;
                return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)
                    ? null
                    : context.tr('Enter a valid email address.');
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              maxLength: 32,
              decoration: InputDecoration(
                labelText: context.tr('Contact phone'),
              ),
            ),
            const SizedBox(height: 12),
            GradientButton(
              label: context.tr(creating ? 'Create profile' : 'Save changes'),
              busy: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _VerificationSection extends ConsumerStatefulWidget {
  const _VerificationSection({required this.profile});

  final OrganizerProfile profile;

  @override
  ConsumerState<_VerificationSection> createState() =>
      _VerificationSectionState();
}

class _VerificationSectionState extends ConsumerState<_VerificationSection> {
  bool _busy = false;

  Future<void> _verify() async {
    setState(() => _busy = true);
    try {
      await ref.read(organizerOpsRepositoryProvider).requestVerification();
      if (!mounted) return;
      ref
        ..invalidate(organizerProfileProvider)
        ..invalidate(organizerChecklistProvider);
      showMessage(context, 'Verification updated.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.profile.verificationStatus;
    final (label, tone) = switch (status) {
      'verified' => ('Verified', PillTone.success),
      'pending' => ('Pending', PillTone.warning),
      _ => ('Not verified', PillTone.neutral),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          context.tr('Verification'),
          trailing: StatusPill(context.tr(label), tone: tone),
        ),
        InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr(
                  widget.profile.isVerified
                      ? 'Your organizer account is verified.'
                      : 'Verification is required to sell paid tickets. In this demo it completes immediately for a complete profile.',
                ),
                style: const TextStyle(color: Brand.muted),
              ),
              if (!widget.profile.isVerified) ...[
                const SizedBox(height: 12),
                GradientButton(
                  label: context.tr('Request verification'),
                  icon: Icons.verified_outlined,
                  busy: _busy,
                  onPressed: _verify,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PayoutSection extends ConsumerStatefulWidget {
  const _PayoutSection();

  @override
  ConsumerState<_PayoutSection> createState() => _PayoutSectionState();
}

class _PayoutSectionState extends ConsumerState<_PayoutSection> {
  final _ref = TextEditingController();
  bool _adding = false;
  String? _error;

  @override
  void dispose() {
    _ref.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final value = _ref.text.trim();
    if (!RegExp(r'^[A-Za-z0-9_\-]{3,100}$').hasMatch(value)) {
      setState(
        () => _error = 'Use 3 to 100 letters, digits, dashes or underscores.',
      );
      return;
    }
    setState(() {
      _adding = true;
      _error = null;
    });
    try {
      await ref.read(organizerOpsRepositoryProvider).createPayoutAccount(value);
      if (!mounted) return;
      _ref.clear();
      ref
        ..invalidate(payoutAccountsProvider)
        ..invalidate(organizerChecklistProvider);
      showMessage(context, 'Payout account added.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _setStatus(PayoutAccount account, String status) async {
    try {
      await ref
          .read(organizerOpsRepositoryProvider)
          .updatePayoutAccount(account.id, status);
      if (!mounted) return;
      ref
        ..invalidate(payoutAccountsProvider)
        ..invalidate(organizerChecklistProvider);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(payoutAccountsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(context.tr('Payout accounts')),
        AsyncBody<List<PayoutAccount>>(
          value: accounts,
          onRetry: () => ref.invalidate(payoutAccountsProvider),
          builder: (context, list) => Column(
            children: [
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    context.tr('No payout account yet.'),
                    style: const TextStyle(color: Brand.muted),
                  ),
                ),
              for (final a in list)
                InfoCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.providerRef,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            StatusPill(
                              context.tr(switch (a.status) {
                                'connected' => 'Connected',
                                'disabled' => 'Disabled',
                                _ => 'Pending',
                              }),
                              tone: switch (a.status) {
                                'connected' => PillTone.success,
                                'disabled' => PillTone.neutral,
                                _ => PillTone.warning,
                              },
                            ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: context.tr('Change status'),
                        onSelected: (s) => _setStatus(a, s),
                        itemBuilder: (context) => [
                          for (final s in const ['connected', 'disabled'])
                            if (s != a.status)
                              PopupMenuItem(
                                value: s,
                                child: Text(
                                  context.tr(
                                    s == 'connected' ? 'Connect' : 'Disable',
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _ref,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: context.tr('Sandbox payout reference'),
            helperText: context.tr(
              'A sandbox reference such as sandbox_acc_123. Never enter card or bank numbers.',
            ),
            helperMaxLines: 2,
            errorText: _error == null ? null : context.tr(_error!),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _adding ? null : _add,
          icon: const Icon(Icons.add),
          label: Text(context.tr('Add payout account')),
        ),
      ],
    );
  }
}

class _ChecklistSection extends ConsumerWidget {
  const _ChecklistSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      AsyncBody<ActivationChecklist>(
        value: ref.watch(organizerChecklistProvider),
        onRetry: () => ref.invalidate(organizerChecklistProvider),
        builder: (context, c) => ActivationChecklistCard(
          checklist: c,
          onTermsChanged: () => ref
            ..invalidate(organizerChecklistProvider)
            ..invalidate(eventActivationProvider),
        ),
      );
}
