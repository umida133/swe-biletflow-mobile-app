import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/attendee/data/catalog_repository.dart';
import 'package:biletflow/features/attendee/domain/date_filter.dart';
import 'package:biletflow/features/attendee/domain/event_models.dart';
import 'package:biletflow/features/attendee/presentation/widgets/campaign_link_sheet.dart';
import 'package:biletflow/features/attendee/presentation/widgets/event_card.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Event categories the catalog filters by (same set as the web app).
const _categories = ['music', 'tech', 'arts', 'education', 'sport'];
const _pageSize = 20;

/// Tab: the public event catalog with search, category chips and paging.
class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String? _category;
  DateFilter _date = DateFilter.any;
  bool _includePast = false;
  List<EventSummary> _items = const [];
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

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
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
      final range = dateRangeFor(_date, DateTime.now());
      final page = await ref
          .read(catalogRepositoryProvider)
          .events(
            query: _search.text,
            category: _category,
            dateFrom: range?.from,
            dateTo: range?.to,
            includePast: _includePast,
            limit: _pageSize,
            offset: more ? _items.length : 0,
          );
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

  void _onQueryChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _reload);
  }

  /// Loads page one of a different search, dropping the old results.
  Future<void> _reload() {
    setState(() => _items = const []);
    return _load();
  }

  void _selectCategory(String? category) {
    if (_category == category) return;
    setState(() => _category = category);
    unawaited(_reload());
  }

  void _selectDate(DateFilter date) {
    if (_date == date) return;
    setState(() => _date = date);
    unawaited(_reload());
  }

  void _setIncludePast(bool value) {
    setState(() => _includePast = value);
    unawaited(_reload());
  }

  bool get _filtered =>
      _search.text.trim().isNotEmpty ||
      _category != null ||
      _date != DateFilter.any ||
      _includePast;

  static const _dateLabels = {
    DateFilter.any: 'Any date',
    DateFilter.today: 'Today',
    DateFilter.week: 'This week',
    DateFilter.month: 'This month',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Discover events')),
        actions: [
          IconButton(
            tooltip: context.tr('Promo link or QR'),
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (_) => CampaignLinkSheet(
                repository: ref.read(catalogRepositoryProvider),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onChanged: _onQueryChanged,
              onSubmitted: (_) => _reload(),
              decoration: InputDecoration(
                hintText: context.tr('Event, venue or city'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: context.tr('Clear'),
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          unawaited(_reload());
                        },
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(context.tr('All events')),
                    selected: _category == null,
                    onSelected: (_) => _selectCategory(null),
                  ),
                ),
                for (final c in _categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        context.tr('${c[0].toUpperCase()}${c.substring(1)}'),
                      ),
                      selected: _category == c,
                      onSelected: (_) => _selectCategory(c),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              children: [
                for (final d in DateFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(context.tr(_dateLabels[d]!)),
                      selected: _date == d,
                      onSelected: (_) => _selectDate(d),
                    ),
                  ),
                FilterChip(
                  label: Text(context.tr('Include past events')),
                  selected: _includePast,
                  onSelected: _setIncludePast,
                ),
              ],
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
              icon: Icons.event_busy_outlined,
              title: context.tr(
                _filtered ? 'No events match' : 'No upcoming events yet',
              ),
              message: _filtered
                  ? context.tr('Try another search, category or date.')
                  : null,
            ),
          ],
        ),
      );
    }
    final hasMore = _items.length < _total;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: _items.length + (hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 4),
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
          final event = _items[i];
          return EventCard(
            event: event,
            onTap: () => context.push(AppRoutes.event(event.id)),
          );
        },
      ),
    );
  }
}
