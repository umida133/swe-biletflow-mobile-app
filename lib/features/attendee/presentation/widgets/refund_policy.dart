import 'package:flutter/material.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// The organizer's refund policy (SRS 4.9), shown before buying.
class RefundPolicy extends StatelessWidget {
  const RefundPolicy(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(context.tr('Refund policy')),
      Text(text, style: Theme.of(context).textTheme.bodyLarge),
    ],
  );
}
