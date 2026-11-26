import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/account/domain/support_models.dart';
import 'package:biletflow/features/account/presentation/support_widgets.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/features/admin/presentation/admin_widgets.dart';

/// Payment and refund support cases. A case is answered and resolved on its
/// own support page.
class AdminDisputesScreen extends ConsumerStatefulWidget {
  const AdminDisputesScreen({super.key});

  @override
  ConsumerState<AdminDisputesScreen> createState() =>
      _AdminDisputesScreenState();
}

class _AdminDisputesScreenState extends ConsumerState<AdminDisputesScreen> {
  final _list = GlobalKey<AdminPagedListState<SupportCase>>();
  String _q = '';
  SupportStatus? _status;
  AdminPeriod? _period;

  Future<void> _open(SupportCase item) async {
    await context.push(AppRoutes.supportCase(item.id));
    if (mounted) unawaited(_list.currentState?.reload());
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(adminRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Disputes'))),
      body: AdminPagedList<SupportCase>(
        key: _list,
        queryKey: (_q, _status, _period),
        fetch: (limit, offset) => repo.disputes(
          q: _q,
          status: _status,
          period: _period,
          limit: limit,
          offset: offset,
        ),
        emptyTitle: 'No disputes match these filters.',
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminSearchField(
              hint: 'Subject, requester or event',
              initial: _q,
              onSubmitted: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 12),
            AdminFilterChips<SupportStatus>(
              options: [
                ('All statuses', null),
                for (final s in SupportStatus.values) (s.label, s),
              ],
              selected: _status,
              onChanged: (v) => setState(() => _status = v),
            ),
            const SizedBox(height: 8),
            AdminDateFilter(
              period: _period,
              onChanged: (v) => setState(() => _period = v),
            ),
          ],
        ),
        itemBuilder: (context, item) => SupportCaseCard(
          item: item,
          showRequester: true,
          onTap: () => _open(item),
        ),
      ),
    );
  }
}
