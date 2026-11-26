import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/organizer/data/venues_repository.dart';
import 'package:biletflow/features/organizer/domain/venue_models.dart';
import 'package:biletflow/features/organizer/presentation/organizer_providers.dart';
import 'package:biletflow/features/organizer_ops/presentation/ops_common.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// The hall of an assigned-seating event: picker button and layout preview.
class VenueField extends ConsumerWidget {
  const VenueField({
    required this.venueId,
    required this.capacity,
    required this.onSelected,
    this.errorText,
    super.key,
  });

  final String? venueId;

  /// The form's capacity field, compared with the number of seats.
  final TextEditingController capacity;
  final ValueChanged<VenueSummary> onSelected;
  final String? errorText;

  Future<void> _pick(BuildContext context) async {
    final venue = await showModalBottomSheet<VenueSummary>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => const FractionallySizedBox(
        heightFactor: 0.85,
        child: VenuePickerSheet(),
      ),
    );
    if (venue != null && context.mounted) onSelected(venue);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = venueId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (id != null)
          AsyncBody<VenueDetail>(
            value: ref.watch(venueProvider(id)),
            onRetry: () => ref.invalidate(venueProvider(id)),
            builder: (context, venue) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                VenueLayoutPreview(venue: venue),
                ValueListenableBuilder(
                  valueListenable: capacity,
                  builder: (context, value, _) {
                    final wanted = int.tryParse(value.text.trim()) ?? 0;
                    if (wanted <= venue.summary.seatsTotal) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        context.tr(
                          'The capacity is above the number of seats in this hall. Each ticket needs a seat.',
                        ),
                        style: const TextStyle(color: Brand.danger),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => _pick(context),
          icon: const Icon(Icons.event_seat_outlined),
          label: Text(
            context.tr(id == null ? 'Choose a venue hall' : 'Change hall'),
          ),
        ),
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              context.tr(errorText!),
              style: const TextStyle(color: Brand.danger, fontSize: 13),
            ),
          ),
      ],
    );
  }
}

String _venueCounts(BuildContext context, VenueSummary v) =>
    '${context.tr('Sections')}: ${v.sections} · ${context.tr('Seats')}: ${v.seatsTotal} · ${context.tr('Accessible seats')}: ${v.accessibleSeats}';

/// Totals, price categories and the sections, rows and seats of a hall.
class VenueLayoutPreview extends StatelessWidget {
  const VenueLayoutPreview({required this.venue, super.key});

  final VenueDetail venue;

  @override
  Widget build(BuildContext context) {
    final v = venue.summary;
    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(v.name, style: Theme.of(context).textTheme.titleMedium),
          if (v.fullAddress.isNotEmpty)
            Text(v.fullAddress, style: const TextStyle(color: Brand.muted)),
          const SizedBox(height: 8),
          Text(_venueCounts(context, v)),
          if (v.priceCategories.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              context.tr('Price categories'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in v.priceCategories)
                  StatusPill('${c.name}: ${c.seats}'),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              context.tr(
                'Price categories are informational: any ticket type can be used for any seat.',
              ),
              style: const TextStyle(color: Brand.muted, fontSize: 13),
            ),
          ],
          for (final section in venue.layout)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              shape: const Border(),
              title: Text(section.name),
              subtitle: Text('${context.tr('Seats')}: ${section.seatCount}'),
              children: [for (final row in section.rows) _RowSeats(row: row)],
            ),
        ],
      ),
    );
  }
}

class _RowSeats extends StatelessWidget {
  const _RowSeats({required this.row});

  final VenueRow row;

  @override
  Widget build(BuildContext context) {
    final categories = {for (final s in row.seats) ?s.priceCategory}.join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              '${context.tr('Row')} ${row.label}',
              if (categories.isNotEmpty) categories,
            ].join(' · '),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final seat in row.seats)
                Container(
                  constraints: const BoxConstraints(minWidth: 28),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: seat.isAccessible ? Brand.infoSoft : null,
                    border: Border.all(color: Brand.border),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (seat.isAccessible)
                        Icon(
                          Icons.accessible,
                          size: 14,
                          color: Brand.info,
                          semanticLabel: context.tr('Accessible seat'),
                        ),
                      Text(seat.number, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Searchable, paged list of halls. Pops the chosen [VenueSummary].
class VenuePickerSheet extends ConsumerStatefulWidget {
  const VenuePickerSheet({super.key});

  @override
  ConsumerState<VenuePickerSheet> createState() => _VenuePickerSheetState();
}

class _VenuePickerSheetState extends ConsumerState<VenuePickerSheet> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  late final PagedLoader<VenueSummary> _loader = PagedLoader(
    (offset) =>
        ref.read(venuesRepositoryProvider).list(query: _query, offset: offset),
  );

  @override
  void initState() {
    super.initState();
    _loader.reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _loader.dispose();
    super.dispose();
  }

  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (text.trim() == _query) return;
      _query = text.trim();
      _loader.reload();
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: PagedListBody<VenueSummary>(
      loader: _loader,
      emptyTitle: 'No venue halls found',
      emptyIcon: Icons.event_seat_outlined,
      header: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: _search,
          onChanged: _onSearchChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: context.tr('Search by hall name or city'),
            prefixIcon: const Icon(Icons.search),
          ),
        ),
      ),
      itemBuilder: (context, venue) => InfoCard(
        onTap: () => Navigator.pop(context, venue),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(venue.name, style: Theme.of(context).textTheme.titleMedium),
              if (venue.fullAddress.isNotEmpty)
                Text(
                  venue.fullAddress,
                  style: const TextStyle(color: Brand.muted),
                ),
              const SizedBox(height: 4),
              Text(
                _venueCounts(context, venue),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
