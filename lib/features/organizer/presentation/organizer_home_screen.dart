import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/organizer/data/organizer_events_repository.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';
import 'package:biletflow/features/organizer/presentation/organizer_labels.dart';
import 'package:biletflow/features/organizer/presentation/organizer_providers.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Organizer tab: headline numbers plus the organizer's events.
class OrganizerHomeScreen extends ConsumerStatefulWidget {
  const OrganizerHomeScreen({super.key});

  @override
  ConsumerState<OrganizerHomeScreen> createState() =>
      _OrganizerHomeScreenState();
}

const _filters = <(String, EventFilter)>[
  ('All', EventFilter()),
  ('Draft', EventFilter(status: 'draft')),
  ('Published', EventFilter(status: 'published')),
  ('Active', EventFilter(lifecycle: 'active')),
  ('Past', EventFilter(lifecycle: 'completed')),
  ('Cancelled', EventFilter(status: 'cancelled')),
];

class _OrganizerHomeScreenState extends ConsumerState<OrganizerHomeScreen> {
  final _search = TextEditingController();
  EventFilter _filter = const EventFilter();
  final List<OrganizerEventSummary> _items = [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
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
      final page = await ref
          .read(organizerEventsRepositoryProvider)
          .myEvents(filter: _filter, offset: more ? _items.length : 0);
      if (!mounted || generation != _generation) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(page.items);
        _total = page.total;
      });
    } on Object catch (error) {
      if (!mounted || generation != _generation) return;
      if (more) {
        showError(context, error);
      } else {
        setState(() => _error = error);
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(organizerSummaryProvider);
    ref.invalidate(organizerHasProfileProvider);
    await _load();
  }

  Future<void> _openEvent(String id) async {
    await context.push(AppRoutes.organizerEvent(id));
    if (mounted) await _refresh();
  }

  void _setFilter(EventFilter filter) {
    if (filter == _filter) return;
    setState(() {
      _filter = filter;
      _items.clear();
      _loading = true;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(organizerHasProfileProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Organizer')),
        bottom: const BrandRule(),
        actions: [
          IconButton(
            tooltip: context.tr('Organizer profile'),
            icon: const Icon(Icons.badge_outlined),
            onPressed: () => context.push(AppRoutes.organizerProfile),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await context.push(AppRoutes.organizerNewEvent);
          if (mounted) await _refresh();
        },
        icon: const Icon(Icons.add),
        label: Text(context.tr('Create event')),
      ),
      body: profile.when(
        skipLoadingOnReload: true,
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(organizerHasProfileProvider),
        ),
        data: (hasProfile) => hasProfile
            ? _buildDashboard(context)
            : EmptyView(
                icon: Icons.badge_outlined,
                title: context.tr('Set up your organizer profile'),
                message: context.tr(
                  'Create your organizer profile to start publishing events.',
                ),
                action: GradientButton(
                  label: context.tr('Open organizer profile'),
                  onPressed: () async {
                    await context.push(AppRoutes.organizerProfile);
                    ref.invalidate(organizerHasProfileProvider);
                  },
                ),
              ),
      ),
    );
  }

  Widget _buildDashboard(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final visible = [
      for (final e in _items)
        if (query.isEmpty || e.title.toLowerCase().contains(query)) e,
    ];
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          const _SummaryCards(),
          const SizedBox(height: 8),
          SectionTitle(context.tr('Your events')),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: context.tr('Search by title'),
              prefixIcon: const Icon(Icons.search),
              helperText: query.isNotEmpty && _items.length < _total
                  ? context.tr('Searching loaded events only.')
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (label, filter) in _filters)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(context.tr(label)),
                      selected: _filter == filter,
                      onSelected: (_) => _setFilter(filter),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(padding: EdgeInsets.all(32), child: LoadingView())
          else if (_error != null)
            SizedBox(
              height: 240,
              child: ErrorView(error: _error!, onRetry: _load),
            )
          else if (visible.isEmpty)
            SizedBox(
              height: 260,
              child: EmptyView(
                icon: Icons.event_outlined,
                title: context.tr('No events here yet'),
                message: context.tr(
                  'Create an event or change the filter to see more.',
                ),
              ),
            )
          else ...[
            for (final event in visible)
              _EventCard(event: event, onTap: () => _openEvent(event.id)),
            if (_items.length < _total)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton(
                  onPressed: _loadingMore ? null : () => _load(more: true),
                  child: _loadingMore
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(context.tr('Load more')),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _SummaryCards extends ConsumerWidget {
  const _SummaryCards();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(organizerSummaryProvider);
    return summary.when(
      skipLoadingOnReload: true,
      loading: () => const SizedBox(height: 120, child: LoadingView()),
      error: (e, _) => SizedBox(
        height: 140,
        child: ErrorView(
          error: e,
          onRetry: () => ref.invalidate(organizerSummaryProvider),
        ),
      ),
      data: (s) {
        final tiles = [
          (context.tr('Events'), '${s.eventsTotal}'),
          (context.tr('Upcoming'), '${s.eventsUpcoming}'),
          (context.tr('Tickets sold'), '${s.ticketsSold}'),
          (
            context.tr('Net revenue'),
            formatMoney(
              s.revenue.netMinor,
              currency: s.revenue.currency,
              free: '0 ₸',
            ),
          ),
        ];
        return GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [for (final (label, value) in tiles) _Tile(label, value)],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: Theme.of(context).textTheme.titleLarge),
          ),
        ],
      ),
    ),
  );
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, required this.onTap});

  final OrganizerEventSummary event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lifecycle = event.status == 'published'
        ? lifecyclePill(context, event.lifecycle)
        : null;
    return InfoCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              statusPill(context, event.status),
              ?lifecycle,
              StatusPill(categoryLabel(context, event.category)),
            ],
          ),
          const SizedBox(height: 10),
          Text(event.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            formatDateTime(event.startsAt, event.timezone),
            style: const TextStyle(color: Brand.muted),
          ),
          if (event.locationName != null)
            Text(
              event.locationName!,
              style: const TextStyle(color: Brand.muted),
            ),
        ],
      ),
    );
  }
}
