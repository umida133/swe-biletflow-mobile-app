import 'package:flutter/material.dart';
import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';

class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    color: Brand.pale,
    child: Row(
      children: [
        const Icon(Icons.science_outlined, size: 18, color: Brand.ink),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${context.tr('Demo mode')} · ${context.tr('Local simulation • no real admissions')}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
