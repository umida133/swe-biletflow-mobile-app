import 'package:flutter/material.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/account/domain/support_models.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

PillTone supportStatusTone(SupportStatus status) => switch (status) {
  SupportStatus.open => PillTone.info,
  SupportStatus.inProgress => PillTone.accent,
  SupportStatus.waitingCustomer => PillTone.warning,
  SupportStatus.resolved => PillTone.success,
};

class SupportStatusPill extends StatelessWidget {
  const SupportStatusPill(this.status, {super.key});

  final SupportStatus status;

  @override
  Widget build(BuildContext context) =>
      StatusPill(context.tr(status.label), tone: supportStatusTone(status));
}

class SupportCategoryPill extends StatelessWidget {
  const SupportCategoryPill(this.category, {super.key});

  final SupportCategory category;

  @override
  Widget build(BuildContext context) => StatusPill(context.tr(category.label));
}
