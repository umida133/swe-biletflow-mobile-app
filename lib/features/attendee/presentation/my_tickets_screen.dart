import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/attendee/data/tickets_repository.dart';
import 'package:biletflow/features/attendee/domain/ticket_models.dart';
import 'package:biletflow/features/attendee/presentation/attendee_refresh.dart';
import 'package:biletflow/features/attendee/presentation/widgets/ticket_card.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

const _pageSize = 20;

/// Tab: the signed-in user's tickets, Upcoming or All.
class MyTicketsScreen extends ConsumerStatefulWidget {
  const MyTicketsScreen({super.key});

  @override
  ConsumerState<MyTicketsScreen> createState() => _MyTicketsScreenState();
}

class _MyTicketsScreenState extends ConsumerState<MyTicketsScreen> {
  bool _upcoming = true;
  List<Ticket> _items = const [];
  int _total = 0;
  int _unloaded = 0;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  /// The backend lists tickets by event start, oldest first. "Upcoming" is
  /// already in the right order (soonest first). "All" would show the oldest
  /// past events first, so it is paged from the end of the list instead:
  /// the newest page is fetched first, reversed, and "Load more" walks back
  /// towards the start. [_unloaded] counts the server rows not fetched yet.
  Future<({List<Ticket> items, int total, int unloaded})> _fetch({
    required bool more,
  }) async {
    final repo = ref.read(ticketsRepositoryProvider);
    if (_upcoming) {
      final page = await repo.mine(
        upcomingOnly: true,
        limit: _pageSize,
        offset: more ? _items.length : 0,
      );
      final loaded = (more ? _items.length : 0) + page.items.length;
      return (
        items: page.items,
        total: page.total,
        unloaded: page.total - loaded,
      );
    }
    final total = more ? _total : (await repo.mine(limit: 1)).total;
    final end = more ? _unloaded : total;
    final start = end > _pageSize ? end - _pageSize : 0;
    final page = end == 0
        ? null
        : await repo.mine(limit: end - start, offset: start);
    return (
      items: page == null ? <Ticket>[] : page.items.reversed.toList(),
      total: total,
      unloaded: start,
    );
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
      final page = await _fetch(more: more);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items = more ? [..._items, ...page.items] : page.items;
        _total = page.total;
        _unloaded = page.unloaded;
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

  void _setUpcoming(bool value) {
    if (value == _upcoming) return;
    setState(() {
      _upcoming = value;
      _items = const [];
    });
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(ticketsRefreshProvider, (_, _) => unawaited(_load()));
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('My tickets')),
        actions: [
          TextButton(
            onPressed: () => context.push(AppRoutes.orders),
            child: Text(context.tr('My orders')),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: true, label: Text(context.tr('Upcoming'))),
                ButtonSegment(value: false, label: Text(context.tr('All'))),
              ],
              selected: {_upcoming},
              onSelectionChanged: (s) => _setUpcoming(s.first),
            ),
          ),
          Expanded(child: _body(context)),
        ],
      ),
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
              icon: Icons.confirmation_number_outlined,
              title: context.tr(
                _upcoming ? 'No upcoming tickets' : 'No tickets yet',
              ),
              message: context.tr(
                'Find an event and your tickets will appear here.',
              ),
              action: FilledButton(
                onPressed: () => context.go(AppRoutes.discover),
                child: Text(context.tr('Browse events')),
              ),
            ),
          ],
        ),
      );
    }
    final hasMore = _unloaded > 0;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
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
          final t = _items[i];
          return TicketCard(
            ticket: t,
            onTap: () => context.push(AppRoutes.ticket(t.id)),
          );
        },
      ),
    );
  }
}
