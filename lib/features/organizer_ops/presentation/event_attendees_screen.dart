import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/features/organizer_ops/data/ops_repository.dart';
import 'package:biletflow/features/organizer_ops/domain/ops_models.dart';
import 'package:biletflow/features/organizer_ops/presentation/ops_common.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Attendee list of one event: search, filters, paging and CSV export.
class EventAttendeesScreen extends ConsumerStatefulWidget {
  const EventAttendeesScreen({required this.eventId, super.key});

  final String eventId;

  @override
  ConsumerState<EventAttendeesScreen> createState() =>
      _EventAttendeesScreenState();
}

class _EventAttendeesScreenState extends ConsumerState<EventAttendeesScreen> {
  late final PagedLoader<AttendeeRow> _loader;
  final _search = TextEditingController();
  Timer? _debounce;
  String? _status;
  String? _ticketTypeId;
  bool _exporting = false;

  static const _filters = <String?, String>{
    null: 'All',
    'valid': 'Not checked in',
    'checked_in': 'Checked in',
    'cancelled': 'Cancelled',
    'refunded': 'Refunded',
  };

  @override
  void initState() {
    super.initState();
    _loader = PagedLoader(_fetch)..reload();
  }

  Future<Paged<AttendeeRow>> _fetch(int offset) => ref
      .read(organizerOpsRepositoryProvider)
      .attendees(
        widget.eventId,
        query: _search.text,
        ticketTypeId: _ticketTypeId,
        ticketStatus: _status,
        offset: offset,
      );

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _loader.dispose();
    super.dispose();
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _loader.reload);
  }

  Future<void> _copyCsv() async {
    setState(() => _exporting = true);
    try {
      final csv = await ref
          .read(organizerOpsRepositoryProvider)
          .attendeesCsv(widget.eventId);
      await Clipboard.setData(ClipboardData(text: csv));
      if (!mounted) return;
      showMessage(context, 'Attendee CSV copied to the clipboard.');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final timezone = ref
        .watch(opsEventProvider(widget.eventId))
        .asData
        ?.value
        .timezone;
    final types =
        ref.watch(opsTicketTypesProvider(widget.eventId)).asData?.value ??
        const <TicketTypeOption>[];
    return Scaffold(
      appBar: AppBar(
        title: EventAppBarTitle(eventId: widget.eventId, title: 'Attendees'),
        bottom: const BrandRule(),
        actions: [
          IconButton(
            tooltip: context.tr('Copy CSV'),
            onPressed: _exporting ? null : _copyCsv,
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.copy_all_outlined),
          ),
        ],
      ),
      body: PagedListBody<AttendeeRow>(
        loader: _loader,
        emptyTitle: 'No attendees found',
        emptyMessage: 'Try another search or filter.',
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _search,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: context.tr('Search by name, email or ticket code'),
                prefixIcon: const Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 10),
            FilterChipRow(
              options: _filters,
              selected: _status,
              onSelected: (value) {
                setState(() => _status = value);
                _loader.reload();
              },
            ),
            if (types.length > 1) ...[
              const SizedBox(height: 6),
              DropdownButtonFormField<String?>(
                initialValue: _ticketTypeId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: context.tr('Ticket type'),
                ),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(context.tr('All ticket types')),
                  ),
                  for (final t in types)
                    DropdownMenuItem<String?>(value: t.id, child: Text(t.name)),
                ],
                onChanged: (value) {
                  setState(() => _ticketTypeId = value);
                  _loader.reload();
                },
              ),
            ],
            const SizedBox(height: 12),
          ],
        ),
        itemBuilder: (context, row) =>
            _AttendeeCard(row: row, timezone: timezone),
      ),
    );
  }
}

class _AttendeeCard extends StatelessWidget {
  const _AttendeeCard({required this.row, this.timezone});

  final AttendeeRow row;
  final String? timezone;

  @override
  Widget build(BuildContext context) {
    final seat = row.seatLabel(context.tr);
    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  row.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              StatusPill(
                context.tr(ticketStatusLabel(row.status)),
                tone: ticketTone(row.status),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(row.email, style: const TextStyle(color: Brand.muted)),
          const SizedBox(height: 8),
          Text('${row.ticketTypeName}${seat == null ? '' : ' · $seat'}'),
          const SizedBox(height: 2),
          Text(
            row.ticketCode,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
            ),
          ),
          if (row.checkedInAt != null) ...[
            const SizedBox(height: 4),
            Text(
              '${context.tr('Checked in')} ${formatDateTime(row.checkedInAt!, timezone)}',
              style: const TextStyle(color: Brand.success, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }
}
