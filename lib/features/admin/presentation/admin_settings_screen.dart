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

/// Bounds of `PlatformSettingsUpdate`.
const _maxFeeMinor = 100000000;
const _maxMinutes = 120;
const _maxSeatHolds = 50;
const _maxTermsLength = 32;
final _termsPattern = RegExp(r'^[A-Za-z0-9._-]+$');

/// Minor units as an editable amount with two decimals: 150050 -> "1500.50".
String _feeText(int minor) =>
    '${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';

/// Every platform setting the API exposes.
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
  final _fee = TextEditingController();
  final _reservation = TextEditingController();
  final _seatHold = TextEditingController();
  final _maxHolds = TextEditingController();
  final _terms = TextEditingController();

  /// What the server holds; only fields that differ from it are sent.
  late PlatformSettings _saved;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _show(widget.initial);
  }

  void _show(PlatformSettings s) {
    _saved = s;
    _fee.text = _feeText(s.activationFeeMinor);
    _reservation.text = '${s.reservationTtlMinutes}';
    _seatHold.text = '${s.seatHoldTtlMinutes}';
    _maxHolds.text = '${s.maxSeatHoldsPerUser}';
    _terms.text = s.paidTermsVersion;
  }

  @override
  void dispose() {
    for (final c in [_fee, _reservation, _seatHold, _maxHolds, _terms]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validateFee(String? value) {
    final minor = parseMoneyToMinor(value ?? '');
    if (minor == null) {
      return context.tr('Enter an amount in tenge, for example 1500.00.');
    }
    return minor > _maxFeeMinor
        ? context.tr('The fee can be at most 1 000 000 ₸.')
        : null;
  }

  String? Function(String?) _wholeNumber(int max) => (value) {
    final n = int.tryParse((value ?? '').trim());
    return n == null || n < 1 || n > max
        ? context
              .tr('Enter a whole number from 1 to {max}.')
              .replaceAll('{max}', '$max')
        : null;
  };

  String? _validateTerms(String? value) {
    final text = (value ?? '').trim();
    return text.length > _maxTermsLength || !_termsPattern.hasMatch(text)
        ? context.tr(
            'Use 1–32 Latin letters, digits, dots, hyphens or underscores.',
          )
        : null;
  }

  Map<String, Object> _changes() {
    final fee = parseMoneyToMinor(_fee.text)!;
    final reservation = int.parse(_reservation.text.trim());
    final seatHold = int.parse(_seatHold.text.trim());
    final maxHolds = int.parse(_maxHolds.text.trim());
    final terms = _terms.text.trim();
    return {
      if (fee != _saved.activationFeeMinor) 'activation_fee_minor': fee,
      if (reservation != _saved.reservationTtlMinutes)
        'reservation_ttl_minutes': reservation,
      if (seatHold != _saved.seatHoldTtlMinutes)
        'seat_hold_ttl_minutes': seatHold,
      if (maxHolds != _saved.maxSeatHoldsPerUser)
        'max_seat_holds_per_user': maxHolds,
      if (terms != _saved.paidTermsVersion) 'paid_terms_version': terms,
    };
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final changes = _changes();
    if (changes.isEmpty) {
      showMessage(context, 'Nothing changed.');
      return;
    }
    if (changes.containsKey('paid_terms_version')) {
      final ok = await confirmDialog(
        context,
        title: 'Change the paid-event terms version?',
        message: 'Organizers will have to accept the paid-event terms again.',
        confirmLabel: 'Change version',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _saving = true);
    try {
      final saved = await ref
          .read(adminRepositoryProvider)
          .updateSettings(changes);
      if (!mounted) return;
      setState(() {
        _show(saved);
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

  Widget _field(
    TextEditingController controller,
    String label, {
    required String? Function(String?) validator,
    String? help,
    String? suffix,
    TextInputType keyboardType = TextInputType.number,
  }) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: context.tr(label),
        helperText: help == null ? null : context.tr(help),
        helperMaxLines: 3,
        errorMaxLines: 3,
        suffixText: suffix,
      ),
      validator: validator,
    ),
  );

  Widget _group(String title, List<Widget> fields) => InfoCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.tr(title), style: Theme.of(context).textTheme.titleLarge),
        ...fields,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Form(
    key: _formKey,
    // A scroll view, not a ListView: every field must stay mounted so that
    // validation covers it.
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _group('Paid sales', [
            _field(
              _fee,
              'Activation fee',
              help: 'Applies to events that start activation after you save.',
              suffix: _saved.currency == 'KZT' ? '₸' : _saved.currency,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: _validateFee,
            ),
            _field(
              _terms,
              'Paid-event terms version',
              help:
                  'Changing it makes organizers accept the paid-event terms '
                  'again.',
              keyboardType: TextInputType.text,
              validator: _validateTerms,
            ),
          ]),
          _group('Reservations and seat holds', [
            _field(
              _reservation,
              'Order reservation, minutes',
              help: 'How long an unpaid order keeps its tickets.',
              validator: _wholeNumber(_maxMinutes),
            ),
            _field(
              _seatHold,
              'Seat hold, minutes',
              validator: _wholeNumber(_maxMinutes),
            ),
            _field(
              _maxHolds,
              'Seat holds per user',
              validator: _wholeNumber(_maxSeatHolds),
            ),
          ]),
          const SizedBox(height: 12),
          GradientButton(
            label: context.tr('Save settings'),
            busy: _saving,
            onPressed: _save,
          ),
        ],
      ),
    ),
  );
}
