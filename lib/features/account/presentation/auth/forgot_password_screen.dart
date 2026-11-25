import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/account/presentation/auth/auth_widgets.dart';
import 'package:biletflow/features/auth/data/auth_repository.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .requestPasswordReset(_email.text.trim());
      if (!mounted) return;
      setState(() => _sent = true);
    } on Object catch (e) {
      if (mounted) showError(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return AuthScaffold(
        title: 'Check your email',
        children: [
          AuthNotice(
            icon: Icons.mark_email_read_outlined,
            title: 'Reset instructions sent',
            message:
                '${context.tr('If an account exists for')} ${_email.text.trim()}, '
                '${context.tr('we sent a reset token. Paste it on the next screen.')}',
          ),
          const SizedBox(height: 24),
          GradientButton(
            label: context.tr('Enter reset token'),
            onPressed: () => context.push(AppRoutes.resetPassword),
          ),
          TextButton(
            onPressed: () => context.go(AppRoutes.login),
            child: Text(context.tr('Back to sign in')),
          ),
        ],
      );
    }
    return AuthScaffold(
      title: 'Forgot password?',
      subtitle: 'Enter your email and we will send you a reset token.',
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _email,
                enabled: !_busy,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(
                  labelText: context.tr('Email'),
                  prefixIcon: const Icon(Icons.mail_outline),
                ),
                validator: (v) => emailError(context, v),
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 24),
              GradientButton(
                label: context.tr('Send reset token'),
                busy: _busy,
                onPressed: _submit,
              ),
              TextButton(
                onPressed: () => context.go(AppRoutes.login),
                child: Text(context.tr('Back to sign in')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
