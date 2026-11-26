import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/format/formatters.dart' show formatDateTime;
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/features/admin/presentation/admin_widgets.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Promo-code uses across the platform, newest first.
class AdminPromoActivityScreen extends ConsumerStatefulWidget {
  const AdminPromoActivityScreen({super.key});

  @override
  ConsumerState<AdminPromoActivityScreen> createState() =>
      _AdminPromoActivityScreenState();
}

class _AdminPromoActivityScreenState
    extends ConsumerState<AdminPromoActivityScreen> {
  String _q = '';
  AdminPeriod? _period;

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(adminRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Promo activity'))),
      body: AdminPagedList<PromoActivity>(
        queryKey: (_q, _period),
        fetch: (limit, offset) => repo.promoActivity(
          q: _q,
          period: _period,
          limit: limit,
          offset: offset,
        ),
        emptyTitle: 'No promo code uses match these filters.',
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminSearchField(
              hint: 'Code, campaign, event or buyer email',
              initial: _q,
              onSubmitted: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 8),
            AdminDateFilter(
              period: _period,
              onChanged: (v) => setState(() => _period = v),
            ),
          ],
        ),
        itemBuilder: (context, use) => InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      use.code,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  StatusPill(
                    context.tr(humanize(use.orderStatus)),
                    tone: orderStatusTone(use.orderStatus),
                  ),
                ],
              ),
              Text(use.campaignName),
              Text(
                use.eventTitle,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Divider(height: 20),
              // The API sends no currency here; the platform sells in KZT.
              InfoRow(context.tr('Discount'), money(use.discountMinor, 'KZT')),
              InfoRow(context.tr('Buyer'), use.buyerEmail),
              if (use.redeemedAt != null)
                InfoRow(context.tr('Used'), formatDateTime(use.redeemedAt!)),
              if (use.released) ...[
                const SizedBox(height: 4),
                StatusPill(context.tr('Released: the use no longer counts')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
