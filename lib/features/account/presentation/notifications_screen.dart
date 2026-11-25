import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/account/data/notifications_repository.dart';
import 'package:biletflow/features/account/domain/app_notification.dart';
import 'package:biletflow/features/account/presentation/notifications_providers.dart';
import 'package:biletflow/features/account/presentation/paged_controller.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

const _maxMarkRounds = 20;

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  late final PagedController<AppNotification> _list;
  bool _marking = false;

  NotificationsRepository get _repo =>
      ref.read(notificationsRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _list = PagedController((offset) => _repo.list(offset: offset))..refresh();
  }

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  Future<void> _read(AppNotification n) async {
    if (n.isRead) return;
    try {
      await _repo.markRead(n.id);
      if (!mounted) return;
      _list.replace((x) => x.id == n.id, (x) => x.markedRead(DateTime.now()));
      ref.invalidate(unreadNotificationsProvider);
    } on Object catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _open(AppNotification n) async {
    await _read(n);
    if (!mounted) return;
    final caseId = n.caseId;
    final orderId = n.orderId;
    if (caseId != null) {
      unawaited(context.push(AppRoutes.supportCase(caseId)));
    } else if (orderId != null) {
      unawaited(context.push(AppRoutes.order(orderId)));
    }
  }

  Future<void> _markAll() async {
    setState(() => _marking = true);
    try {
      // Marked items leave the unread filter, so page 0 is always the next
      // batch; the round cap keeps a misbehaving backend from looping forever.
      for (var round = 0; round < _maxMarkRounds; round++) {
        final page = await _repo.list(limit: 50, unread: true);
        if (page.items.isEmpty) break;
        for (final n in page.items) {
          await _repo.markRead(n.id);
        }
        if (!mounted) return;
      }
    } on Object catch (e) {
      if (mounted) showError(context, e);
    }
    if (!mounted) return;
    ref.invalidate(unreadNotificationsProvider);
    await _list.refresh();
    if (mounted) setState(() => _marking = false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _list,
    builder: (context, _) {
      final hasUnread = _list.items.any((n) => !n.isRead);
      return Scaffold(
        appBar: AppBar(
          title: Text(context.tr('Notifications')),
          actions: [
            if (hasUnread)
              TextButton(
                onPressed: _marking ? null : _markAll,
                child: Text(context.tr('Mark all read')),
              ),
          ],
        ),
        body: _body(context),
      );
    },
  );

  Widget _body(BuildContext context) {
    if (_list.loading) return const LoadingView();
    if (_list.error != null && _list.items.isEmpty) {
      return ErrorView(error: _list.error!, onRetry: _list.refresh);
    }
    if (_list.items.isEmpty) {
      return EmptyView(
        icon: Icons.notifications_none,
        title: context.tr('No notifications yet'),
        message: context.tr('Order, ticket and support updates appear here.'),
      );
    }
    return RefreshIndicator(
      onRefresh: _list.refresh,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _list.items.length + (_list.hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == _list.items.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: OutlinedButton(
                onPressed: _list.loadingMore ? null : _list.loadMore,
                child: Text(context.tr('Load more')),
              ),
            );
          }
          return _NotificationTile(
            item: _list.items[i],
            onTap: () => _open(_list.items[i]),
          );
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item, required this.onTap});

  final AppNotification item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = !item.isRead;
    return Card(
      color: unread ? Brand.pale : null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Brand.radiusMd),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6, right: 12),
                child: CircleAvatar(
                  radius: 5,
                  backgroundColor: unread ? Brand.orange : Colors.transparent,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(item.title),
                      style: TextStyle(
                        fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                      ),
                      semanticsLabel: unread
                          ? '${context.tr('Unread')}: ${item.title}'
                          : item.title,
                    ),
                    if (item.body != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.body!,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Brand.muted),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      formatDateTime(item.createdAt),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
