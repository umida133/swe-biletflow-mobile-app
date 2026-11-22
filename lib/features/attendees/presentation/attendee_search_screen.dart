import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/attendees/domain/attendee.dart';
import 'package:biletflow/features/attendees/presentation/attendee_search_controller.dart';
import 'package:biletflow/features/scanner/presentation/scanner_controller.dart';
import 'package:biletflow/shared/widgets/async_value_view.dart';

/// Fallback for guests whose QR code will not scan (cracked screen, printout
/// left at home): find them by name or ticket code and check them in.
///
/// Picking an attendee runs the normal scanner verification, so the verdict
/// shows on the scanner screen exactly as a camera scan would.
class AttendeeSearchScreen extends ConsumerStatefulWidget {
  const AttendeeSearchScreen({required this.eventId, super.key});

  final String eventId;

  @override
  ConsumerState<AttendeeSearchScreen> createState() =>
      _AttendeeSearchScreenState();
}

class _AttendeeSearchScreenState extends ConsumerState<AttendeeSearchScreen> {
  final TextEditingController _queryController = TextEditingController();

  String get eventId => widget.eventId;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _search() => ref
      .read(attendeeSearchControllerProvider.notifier)
      .search(_queryController.text);

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(attendeeSearchControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Find attendee'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.scannerFor(eventId)),
        ),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _queryController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Name or ticket code',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) => _search(),
            ),
          ),
          Expanded(
            child: AsyncValueView<List<Attendee>>(
              value: results,
              onRetry: _search,
              builder: (context, attendees) => attendees.isEmpty
                  ? const Center(
                      child: Text(
                        'Type at least $minAttendeeQueryLength characters to '
                        'search.',
                      ),
                    )
                  : ListView.separated(
                      itemCount: attendees.length,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1),
                      itemBuilder: (context, index) => _AttendeeTile(
                        attendee: attendees[index],
                        onTap: () => _checkIn(attendees[index]),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  void _checkIn(Attendee attendee) {
    ref
        .read(scannerControllerProvider.notifier)
        .submit(attendee.ticketCode, force: true);
    context.go(AppRoutes.scannerFor(eventId));
  }
}

class _AttendeeTile extends StatelessWidget {
  const _AttendeeTile({required this.attendee, required this.onTap});

  final Attendee attendee;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(attendee.name),
      subtitle: Text('${attendee.ticketCode} · ${attendee.ticketType}'),
      trailing: attendee.checkedIn
          ? const Chip(label: Text('Checked in'))
          : const Icon(Icons.login),
      onTap: onTap,
    );
  }
}
