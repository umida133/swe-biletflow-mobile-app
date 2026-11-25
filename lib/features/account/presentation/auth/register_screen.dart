import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/account/presentation/auth/auth_widgets.dart';
import 'package:biletflow/features/auth/data/auth_repository.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _organizer = false;
  bool _busy = false;
  bool _resending = false;
  String? _registeredEmail;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final locale = ref.read(localeProvider).languageCode;
    try {
      await ref
          .read(authRepositoryProvider)
          .register(
            email: _email.text.trim(),
            password: _password.text,
            fullName: _name.text.trim(),
            organizer: _organizer,
            locale: locale,
          );
      if (!mounted) return;
      setState(() => _registeredEmail = _email.text.trim());
    } on Object catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .resendVerification(_registeredEmail!);
      if (mounted) showMessage(context, 'Verification email sent.');
    } on Object catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) setState(() => _resending = false);
  }

  @override
  Widget build(BuildContext context) {
    final sent = _registeredEmail;
    if (sent != null) {
      return AuthScaffold(
        title: 'Check your email',
        children: [
          AuthNotice(
            icon: Icons.mark_email_read_outlined,
            title: 'Account created',
            message:
                '${context.tr('We sent a confirmation email to')} $sent. '
                '${context.tr('Copy the token from the email and paste it on the verification screen.')}',
          ),
          const SizedBox(height: 24),
          GradientButton(
            label: context.tr('Enter verification token'),
            onPressed: () => context.push(AppRoutes.verifyEmail),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _resending ? null : _resend,
            child: Text(context.tr('Resend verification email')),
          ),
          TextButton(
            onPressed: () => context.go(AppRoutes.login),
            child: Text(context.tr('Back to sign in')),
          ),
        ],
      );
    }
    return AuthScaffold(
      title: 'Create account',
      subtitle: 'Buy tickets or run your own events.',
      children: [
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _name,
                  enabled: !_busy,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  decoration: InputDecoration(
                    labelText: context.tr('Full name'),
                    prefixIcon: const Icon(Icons.person_outline),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? context.tr('Enter your name.')
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _email,
                  enabled: !_busy,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.email],
                  decoration: InputDecoration(
                    labelText: context.tr('Email'),
                    prefixIcon: const Icon(Icons.mail_outline),
                  ),
                  validator: (v) => emailError(context, v),
                ),
                const SizedBox(height: 16),
                PasswordField(
                  controller: _password,
                  enabled: !_busy,
                  label: context.tr('Password'),
                  validator: (v) => newPasswordError(context, v),
                ),
                const SizedBox(height: 20),
                Text(
                  context.tr('I want to'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: false,
                      icon: const Icon(Icons.confirmation_number_outlined),
                      label: Text(context.tr('Buy tickets')),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: const Icon(Icons.event_outlined),
                      label: Text(context.tr('Organize events')),
                    ),
                  ],
                  selected: {_organizer},
                  onSelectionChanged: _busy
                      ? null
                      : (s) => setState(() => _organizer = s.first),
                ),
                const SizedBox(height: 24),
                GradientButton(
                  label: context.tr('Create account'),
                  busy: _busy,
                  onPressed: _submit,
                ),
                TextButton(
                  onPressed: () => context.go(AppRoutes.login),
                  child: Text(context.tr('Already have an account? Sign in')),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
