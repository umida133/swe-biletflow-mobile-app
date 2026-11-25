import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

final adminSettingsProvider = FutureProvider.autoDispose<PlatformSettings>(
  (ref) => ref.watch(adminRepositoryProvider).settings(),
);

/// Minor units as an editable amount with two decimals: 150050 -> "1500.50".
String _feeText(int minor) =>
    '${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';

/// The only platform setting the API exposes is the activation fee.
class AdminSettingsScreen extends ConsumerWidget {
  const AdminSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(adminSettingsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Settings'))),
      body: AsyncBody<PlatformSettings>(
        value: settings,
        onRetry: () => ref.invalidate(adminSettingsProvider),
        builder: (context, data) => _SettingsForm(initial: data),
      ),
    );
  }
}

class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({required this.initial});

  final PlatformSettings initial;

  @override
  ConsumerState<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends ConsumerState<_SettingsForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fee = TextEditingController(
    text: _feeText(widget.initial.activationFeeMinor),
  );
  late String _currency = widget.initial.currency;
  bool _saving = false;

  @override
  void dispose() {
    _fee.dispose();
    super.dispose();
  }

  String? _validate(String? value) {
    return parseMoneyToMinor(value ?? '') == null
        ? context.tr('Enter an amount in tenge, for example 1500.00.')
        : null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final minor = parseMoneyToMinor(_fee.text)!;
    setState(() => _saving = true);
    try {
      final saved = await ref
          .read(adminRepositoryProvider)
          .updateSettings(activationFeeMinor: minor);
      if (!mounted) return;
      _fee.text = _feeText(saved.activationFeeMinor);
      setState(() {
        _currency = saved.currency;
        _saving = false;
      });
      ref.invalidate(adminSettingsProvider);
      showMessage(context, 'Settings saved.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Form(
        key: _formKey,
        child: InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('Activation fee'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                context.tr(
                  'Applies to events that start activation after you save.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _fee,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText:
                      '${context.tr('Activation fee')} (${_currency == 'KZT' ? '₸' : _currency})',
                ),
                validator: _validate,
                onFieldSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 20),
              GradientButton(
                label: context.tr('Save settings'),
                busy: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
