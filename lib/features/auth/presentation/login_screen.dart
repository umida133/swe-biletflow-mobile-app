import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/shared/widgets/demo_banner.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    await ref
        .read(authControllerProvider.notifier)
        .signIn(email: _email.text, password: _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Sign in')),
        actions: const [LanguagePicker(), SizedBox(width: 16)],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (Env.useStubData) const DemoBanner(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: AutofillGroup(
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 28),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Image.asset(
                                  'assets/brand/logo.png',
                                  width: 64,
                                  height: 64,
                                  semanticLabel: 'BiletFlow',
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'BiletFlow',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              context.tr('Every entry, effortless.'),
                              style: Theme.of(context).textTheme.headlineLarge,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              context.tr('Sign in to your BiletFlow account'),
                              style: const TextStyle(color: Brand.muted),
                            ),
                            const SizedBox(height: 32),
                            TextFormField(
                              controller: _email,
                              enabled: !state.isSubmitting,
                              decoration: InputDecoration(
                                labelText: context.tr('Email'),
                                prefixIcon: const Icon(Icons.mail_outline),
                              ),
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.username],
                              autocorrect: false,
                              textInputAction: TextInputAction.next,
                              validator: (v) =>
                                  RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                      .hasMatch(v?.trim() ?? '')
                                  ? null
                                  : context.tr('Enter a valid email address.'),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _password,
                              enabled: !state.isSubmitting,
                              decoration: InputDecoration(
                                labelText: context.tr('Password'),
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: context.tr(
                                    _obscure
                                        ? 'Show password'
                                        : 'Hide password',
                                  ),
                                  icon: Icon(
                                    _obscure
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () =>
                                      setState(() => _obscure = !_obscure),
                                ),
                              ),
                              obscureText: _obscure,
                              autofillHints: const [AutofillHints.password],
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _submit(),
                              validator: (v) =>
                                  (v?.length ?? 0) < (Env.useStubData ? 4 : 1)
                                  ? context.tr(
                                      Env.useStubData
                                          ? 'Password must be at least 4 characters.'
                                          : 'Enter your password.',
                                    )
                                  : null,
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: state.isSubmitting
                                    ? null
                                    : Env.useStubData
                                    ? _recover
                                    : () => context.push(
                                        AppRoutes.forgotPassword,
                                      ),
                                child: Text(context.tr('Forgot password?')),
                              ),
                            ),
                            if (state.errorMessage != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: Text(
                                  context.tr(state.errorMessage!),
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                  semanticsLabel: context.tr(
                                    state.errorMessage!,
                                  ),
                                ),
                              ),
                            GradientButton(
                              onPressed: _submit,
                              busy: state.isSubmitting,
                              label: context.tr('Sign in'),
                            ),
                            if (!Env.useStubData) ...[
                              const SizedBox(height: 12),
                              OutlinedButton(
                                onPressed: state.isSubmitting
                                    ? null
                                    : () => context.push(AppRoutes.register),
                                child: Text(context.tr('Create account')),
                              ),
                            ],
                            const SizedBox(height: 24),
                            if (Env.useStubData)
                              Text(
                                context.tr(
                                  'Use any valid email and a password of 4+ characters. Demo check-ins reset when the app restarts.',
                                ),
                                style: const TextStyle(
                                  color: Brand.muted,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _recover() async {
    final form = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('Password recovery')),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.tr(
                  'Recovery requires the backend. No email has been sent.',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                initialValue: _email.text,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: context.tr('Email')),
                validator: (v) =>
                    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                        .hasMatch(v?.trim() ?? '')
                    ? null
                    : context.tr('Enter a valid email address.'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.tr('Close')),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      context.tr(
                        'Recovery requires the backend. No email has been sent.',
                      ),
                    ),
                  ),
                );
              }
            },
            child: Text(context.tr('Continue')),
          ),
        ],
      ),
    );
  }
}
