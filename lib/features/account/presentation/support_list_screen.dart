import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/account/data/support_repository.dart';
import 'package:biletflow/features/account/domain/support_models.dart';
import 'package:biletflow/features/account/presentation/paged_controller.dart';
import 'package:biletflow/features/account/presentation/support_widgets.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

class SupportListScreen extends ConsumerStatefulWidget {
  const SupportListScreen({super.key});

  @override
  ConsumerState<SupportListScreen> createState() => _SupportListScreenState();
}

class _SupportListScreenState extends ConsumerState<SupportListScreen> {
  late final PagedController<SupportCase> _list;
  SupportStatus? _filter;

  @override
  void initState() {
    super.initState();
    _list = PagedController(
      (offset) => ref
          .read(supportRepositoryProvider)
          .list(status: _filter, offset: offset),
    )..refresh();
  }

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  void _setFilter(SupportStatus? status) {
    setState(() => _filter = status);
    unawaited(_list.refresh());
  }

  Future<void> _newCase() async {
    await context.push(AppRoutes.supportNew);
    if (mounted) unawaited(_list.refresh());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('Support'))),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _newCase,
      icon: const Icon(Icons.add),
      label: Text(context.tr('New request')),
    ),
    body: Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            children: [
              _chip(context.tr('All'), _filter == null, () => _setFilter(null)),
              for (final s in SupportStatus.values)
                _chip(context.tr(s.label), _filter == s, () => _setFilter(s)),
            ],
          ),
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: _list,
            builder: (context, _) => _body(context),
          ),
        ),
      ],
    ),
  );

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    ),
  );

  Widget _body(BuildContext context) {
    if (_list.loading) return const LoadingView();
    if (_list.error != null && _list.items.isEmpty) {
      return ErrorView(error: _list.error!, onRetry: _list.refresh);
    }
    if (_list.items.isEmpty) {
      return EmptyView(
        icon: Icons.support_agent,
        title: context.tr('No support requests'),
        message: context.tr(
          'Questions about an order, a ticket or your account? Send us a request.',
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _list.refresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        itemCount: _list.items.length + (_list.hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == _list.items.length) {
            return OutlinedButton(
              onPressed: _list.loadingMore ? null : _list.loadMore,
              child: Text(context.tr('Load more')),
            );
          }
          return _CaseCard(item: _list.items[i]);
        },
      ),
    );
  }
}

class _CaseCard extends StatelessWidget {
  const _CaseCard({required this.item});

  final SupportCase item;

  @override
  Widget build(BuildContext context) => InfoCard(
    onTap: () => context.push(AppRoutes.supportCase(item.id)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.subject,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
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
