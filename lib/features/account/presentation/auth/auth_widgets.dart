import 'package:flutter/material.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';

/// Minimum password length, same as the web `validation.ts`.
const minPasswordLength = 8;

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

String? emailError(BuildContext context, String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return context.tr('Enter your email.');
  if (!_emailPattern.hasMatch(v)) {
    return context.tr('Enter a valid email address.');
  }
  return null;
}

String? newPasswordError(BuildContext context, String? value) {
  final v = value ?? '';
  if (v.isEmpty) return context.tr('Enter a password.');
  if (v.length < minPasswordLength) {
    return context.tr('Use at least 8 characters.');
  }
  return null;
}

/// Shared frame of the extra auth screens: app bar, centred column, header.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    required this.title,
    required this.children,
    this.subtitle,
    super.key,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr(title))),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.tr(title),
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    context.tr(subtitle!),
                    style: const TextStyle(color: Brand.muted),
                  ),
                ],
                const SizedBox(height: 24),
                ...children,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Password field with a show/hide toggle.
class PasswordField extends StatefulWidget {
  const PasswordField({
    required this.controller,
    required this.label,
    required this.validator,
    this.enabled = true,
    this.autofillHint = AutofillHints.newPassword,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String? Function(String?) validator;
  final bool enabled;
  final String autofillHint;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    enabled: widget.enabled,
    obscureText: _obscure,
    autofillHints: [widget.autofillHint],
    decoration: InputDecoration(
      labelText: widget.label,
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: IconButton(
        tooltip: context.tr(_obscure ? 'Show password' : 'Hide password'),
        icon: Icon(
          _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
        onPressed: () => setState(() => _obscure = !_obscure),
      ),
    ),
    validator: widget.validator,
  );
}

/// Centered result block (check your email, success, ...).
class AuthNotice extends StatelessWidget {
  const AuthNotice({
    required this.icon,
    required this.title,
    required this.message,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Icon(icon, size: 56, color: Brand.success),
      const SizedBox(height: 12),
      Text(
        context.tr(title),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Brand.muted),
      ),
    ],
  );
}
