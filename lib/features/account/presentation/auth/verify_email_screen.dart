import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/account/presentation/auth/auth_widgets.dart';
import 'package:biletflow/features/auth/data/auth_repository.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({this.token, super.key});

  final String? token;

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _token;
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
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).verifyEmail(_token.text.trim());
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
        title: 'Email verified',
        children: [
          AuthNotice(
            icon: Icons.verified_outlined,
            title: 'Thank you',
            message: context.tr('Your email address is confirmed.'),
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
      title: 'Verify your email',
      subtitle: 'Paste the token from the confirmation email.',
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
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 24),
              GradientButton(
                label: context.tr('Verify email'),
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
