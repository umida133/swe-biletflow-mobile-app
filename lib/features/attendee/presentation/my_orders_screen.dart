import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/attendee/data/orders_repository.dart';
import 'package:biletflow/features/attendee/domain/order_models.dart';
import 'package:biletflow/features/attendee/presentation/attendee_refresh.dart';
import 'package:biletflow/features/attendee/presentation/widgets/status_pills.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

const _pageSize = 20;

/// Pushed screen: the signed-in user's orders, newest first.
class MyOrdersScreen extends ConsumerStatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  ConsumerState<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends ConsumerState<MyOrdersScreen> {
  List<Order> _items = const [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load({bool more = false}) async {
    final generation = ++_generation;
    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = _items.isEmpty;
        _error = null;
      }
    });
    try {
      final page = await ref
          .read(ordersRepositoryProvider)
          .mine(limit: _pageSize, offset: more ? _items.length : 0);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = more ? [..._items, ...page.items] : page.items;
        _total = page.total;
        _loading = false;
        _loadingMore = false;
      });
    } on ApiException catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e;
        _loading = false;
        _loadingMore = false;
      });
      if (more || _items.isNotEmpty) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(ticketsRefreshProvider, (_, _) => unawaited(_load()));
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('My orders'))),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null && _items.isEmpty) {
      return ErrorView(error: _error!, onRetry: _load);
    }
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 60),
            EmptyView(
              icon: Icons.receipt_long_outlined,
              title: context.tr('No orders yet'),
              message: context.tr(
                'Tickets you buy or register for will appear here.',
              ),
            ),
          ],
        ),
      );
    }
    final hasMore = _items.length < _total;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _items.length + (hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == _items.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Center(
                child: _loadingMore
                    ? const CircularProgressIndicator()
                    : OutlinedButton(
                        onPressed: () => _load(more: true),
                        child: Text(context.tr('Load more')),
                      ),
              ),
            );
          }
          final o = _items[i];
          return _OrderCard(
            order: o,
            onTap: () => context.push(AppRoutes.order(o.id)),
          );
        },
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});

  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InfoCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.eventTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              OrderStatusPill(order.status, isFree: order.isFree),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${context.tr('Order')} ${order.number} · '
            '${formatDate(order.createdAt)}',
            style: const TextStyle(color: Brand.muted),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                '${order.items.length} ${context.tr(order.items.length == 1 ? 'ticket' : 'tickets')}',
                style: const TextStyle(color: Brand.muted),
              ),
              const Spacer(),
              Text(
                formatMoney(
                  order.totalMinor,
                  currency: order.currency,
                  free: context.tr('Free'),
                ),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Brand.accentStrong,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
