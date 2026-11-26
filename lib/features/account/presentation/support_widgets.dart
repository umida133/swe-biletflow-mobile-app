import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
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

/// A case row of the support list and the admin monitoring lists. Staff see
/// who asked; [showRequester] is false on a person's own cases.
class SupportCaseCard extends StatelessWidget {
  const SupportCaseCard({
    required this.item,
    required this.showRequester,
    this.onTap,
    super.key,
  });

  final SupportCase item;
  final bool showRequester;

  /// Defaults to opening the case.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InfoCard(
    onTap: onTap ?? () => context.push(AppRoutes.supportCase(item.id)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.subject,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        if (item.eventTitle != null) ...[
          const SizedBox(height: 4),
          Text(item.eventTitle!),
        ],
        if (showRequester && item.requesterLine != null) ...[
          const SizedBox(height: 4),
          Text(
            '${context.tr('Requester')}: ${item.requesterLine}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            SupportStatusPill(item.status),
            SupportCategoryPill(item.category),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${context.tr('Updated')} ${formatDateTime(item.updatedAt)}',
          style: const TextStyle(color: Brand.muted, fontSize: 12),
        ),
      ],
    ),
  );
}
