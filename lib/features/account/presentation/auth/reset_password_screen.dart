import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/account/presentation/auth/auth_widgets.dart';
import 'package:biletflow/features/auth/data/auth_repository.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({this.token, super.key});

  final String? token;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _token;
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _token = TextEditingController(text: widget.token ?? '');
  }

  @override
  void dispose() {
    _token.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .confirmPasswordReset(
            token: _token.text.trim(),
            newPassword: _password.text,
          );
      if (!mounted) return;
      setState(() => _done = true);
    } on Object catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return AuthScaffold(
        title: 'Password updated',
        children: [
          AuthNotice(
            icon: Icons.check_circle_outline,
            title: 'All set',
            message: context.tr('Sign in with your new password.'),
          ),
          const SizedBox(height: 24),
          GradientButton(
            label: context.tr('Sign in'),
            onPressed: () => context.go(AppRoutes.login),
          ),
        ],
      );
    }
    return AuthScaffold(
      title: 'Set a new password',
      subtitle:
          'Paste the token from the reset email, then choose a new password.',
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _token,
                enabled: !_busy,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: context.tr('Token from the email'),
                  helperText: context.tr(
                    kDebugMode
                        ? 'Open the email (locally: http://localhost:8025) and paste the token here.'
                        : 'Paste the token from the email we sent you.',
                  ),
                  helperMaxLines: 3,
                  prefixIcon: const Icon(Icons.vpn_key_outlined),
                ),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? context.tr('Enter the token from the email.')
                    : null,
              ),
              const SizedBox(height: 16),
              PasswordField(
                controller: _password,
                enabled: !_busy,
                label: context.tr('New password'),
                validator: (v) => newPasswordError(context, v),
              ),
              const SizedBox(height: 16),
              PasswordField(
                controller: _confirm,
                enabled: !_busy,
                label: context.tr('Confirm password'),
                validator: (v) => v != _password.text
                    ? context.tr('Passwords do not match.')
                    : null,
              ),
              const SizedBox(height: 24),
              GradientButton(
                label: context.tr('Update password'),
                busy: _busy,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
