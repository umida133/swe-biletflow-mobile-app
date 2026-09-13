import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/features/events/domain/event.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';
import 'package:biletflow/shared/widgets/async_value_view.dart';

/// Step 2 of the flow: pick which event's tickets to verify.
///
/// Tapping a row writes the choice to [selectedEventProvider] *and* navigates
/// to a URL containing the event id -- the provider drives in-app state, the
/// URL keeps the scanner deep-linkable.
class EventSelectionScreen extends ConsumerWidget {
  const EventSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(eventsControllerProvider);
    final user = ref.watch(authControllerProvider).user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Select event'),
        actions: <Widget>[
          IconButton(
            onPressed: () =>
                ref.read(eventsControllerProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload',
          ),
          IconButton(
            onPressed: () =>
                ref.read(authControllerProvider.notifier).signOut(),
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (user != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Signed in as ${user.email}'),
            ),
          Expanded(
            child: AsyncValueView<List<Event>>(
              value: events,
              onRetry: () =>
                  ref.read(eventsControllerProvider.notifier).refresh(),
              builder: (context, data) {
                if (data.isEmpty) {
                  return const Center(
                    child: Text('No events assigned to you.'),
                  );
                }
                return ListView.separated(
                  itemCount: data.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final event = data[index];
                    return ListTile(
                      title: Text(event.name),
                      subtitle: Text(
                        '${event.venue} • ${_formatStart(event.startsAt)}\n'
                        '${event.ticketsCheckedIn}/${event.ticketsIssued} '
                        'checked in',
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openScanner(context, ref, event),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _openScanner(BuildContext context, WidgetRef ref, Event event) {
    ref.read(selectedEventProvider.notifier).select(event);
    context.goNamed(
      AppRoutes.scannerName,
      pathParameters: <String, String>{'eventId': event.id},
    );
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  static String _formatStart(DateTime startsAt) {
    final local = startsAt.toLocal();
    return '${local.year}-${_two(local.month)}-${_two(local.day)} '
        '${_two(local.hour)}:${_two(local.minute)}';
  }
}
