import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/features/check_in/data/demo_admission_store.dart';
import 'package:biletflow/features/check_in/data/door_repository.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';
import 'package:biletflow/features/events/domain/event.dart';
import 'package:biletflow/features/check_in/domain/admission_ticket.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';
import 'package:biletflow/features/events/presentation/event_selection_screen.dart';
import 'package:biletflow/features/events/presentation/event_attendees.dart';
import 'package:biletflow/features/scanner/presentation/scanner_screen.dart';
import 'package:biletflow/shared/widgets/demo_banner.dart';

/// Resolves the route id against assigned events before enabling any action.
/// A stale selected event can never authorize an unrelated deep link.
class EventWorkspace extends ConsumerStatefulWidget {
  const EventWorkspace({required this.eventId, super.key});
  final String eventId;
  @override
  ConsumerState<EventWorkspace> createState() => _EventWorkspaceState();
}

class _EventWorkspaceState extends ConsumerState<EventWorkspace> {
  int _tab = 0;
  @override
  void didUpdateWidget(covariant EventWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.eventId != widget.eventId) _tab = 0;
  }

  @override
  Widget build(BuildContext context) {
    // Permissions and phase can change while the screen is open.
    ref.listen<AsyncValue<List<Event>>>(eventsControllerProvider, (_, next) {
      final fresh = next.value?.where((e) => e.id == widget.eventId);
      if (fresh != null && fresh.isNotEmpty) {
        ref.read(selectedEventProvider.notifier).select(fresh.first);
      }
    });
    final events = ref.watch(eventsControllerProvider);
    return events.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: () =>
                ref.read(eventsControllerProvider.notifier).refresh(),
            child: Text(context.tr('Try again')),
          ),
        ),
      ),
      data: (assigned) {
        final matches = assigned.where((e) => e.id == widget.eventId);
        if (matches.isEmpty) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(context.tr('Event unavailable')),
                  TextButton(
                    onPressed: () => leaveDoor(context),
                    child: Text(context.tr('Return to events')),
                  ),
                ],
              ),
            ),
          );
        }
        final event = matches.first;
        if (ref.watch(selectedEventProvider)?.id != event.id) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && widget.eventId == event.id) {
              ref.read(selectedEventProvider.notifier).select(event);
            }
          });
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final demo = Env.useStubData;
        final connected =
            !demo || ref.watch(admissionStoreProvider).connectionAvailable;
        final allowed = event.canCheckIn;
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: context.tr('Return to events'),
              icon: const Icon(Icons.arrow_back),
              onPressed: () => leaveDoor(context),
            ),
            title: Text(
              event.name,
              maxLines: 2,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (demo) const DemoBanner(),
                if (!connected)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    color: Brand.pale,
                    child: Text(
                      context.tr('No offline admission. Retry when connected.'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                Expanded(
                  child: switch (_tab) {
                    0 => _overview(event),
                    1 =>
                      allowed
                          ? ScannerScreen(
                              key: ValueKey(event.id),
                              eventId: event.id,
                            )
                          : Center(
                              child: Text(
                                context.tr(
                                  'Check-in unavailable for this event.',
                                ),
                              ),
                            ),
                    2 => EventAttendees(eventId: event.id),
                    _ => EventActivity(eventId: event.id),
                  },
                ),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (index) => setState(() => _tab = index),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.space_dashboard_outlined),
                selectedIcon: const Icon(Icons.space_dashboard),
                label: context.tr('Overview'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.qr_code_scanner),
                label: context.tr('Scan'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.people_outline),
                selectedIcon: const Icon(Icons.people),
                label: context.tr('Attendees'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.history),
                label: context.tr('Activity'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _overview(Event event) {
    final stats = ref.watch(doorStatsProvider(event.id));
    final demo = Env.useStubData;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            StatusPill(
              context.tr(phaseLabel(event.phase)),
              tone: switch (event.phase) {
                EventPhase.active => PillTone.success,
                EventPhase.upcoming => PillTone.info,
                EventPhase.completed => PillTone.neutral,
                EventPhase.cancelled => PillTone.danger,
              },
            ),
            const Spacer(),
            const Icon(Icons.location_on_outlined, size: 18),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                event.venue,
                style: const TextStyle(color: Brand.muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          context.tr('Attendance'),
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 20),
        AsyncBody<DoorStats>(
          value: stats,
          onRetry: () => ref.read(doorRefreshProvider.notifier).bump(),
          builder: (context, s) => LayoutBuilder(
            builder: (context, constraints) => Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final item in [
                  (
                    context.tr('Registered'),
                    '${s.issued}',
                    Icons.confirmation_number_outlined,
                  ),
                  (
                    context.tr('Checked in'),
                    '${s.checkedIn}',
                    Icons.how_to_reg_outlined,
                  ),
                  (
                    context.tr('Remaining'),
                    '${s.remaining}',
                    Icons.people_outline,
                  ),
                  (
                    context.tr('Attendance'),
                    '${s.percent}%',
                    Icons.donut_large,
                  ),
                ])
                  SizedBox(
                    width: (constraints.maxWidth - 12) / 2,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(item.$3, color: Brand.accentStrong),
                            const SizedBox(height: 12),
                            Text(
                              item.$2,
                              style: Theme.of(context).textTheme.headlineLarge,
                            ),
                            Text(item.$1),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          context.tr('Attendance excludes cancelled and refunded tickets.'),
          style: const TextStyle(fontSize: 12, color: Brand.muted),
        ),
        const SizedBox(height: 24),
        GradientButton(
          onPressed: event.canCheckIn ? () => setState(() => _tab = 1) : null,
          icon: Icons.qr_code_scanner,
          label: context.tr('Start scanning'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => setState(() => _tab = 2),
          icon: const Icon(Icons.person_search_outlined),
          label: Text(context.tr('Find attendee')),
        ),
        const SizedBox(height: 24),
        Text(
          context.tr('Event details'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Text(formatDateTime(event.startsAt, event.timezone)),
        Text(event.address.isEmpty ? event.venue : event.address),
        const SizedBox(height: 16),
        Text(
          context.tr('Check-in permissions'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        Text(
          context.tr(
            !event.canCheckIn
                ? 'Read only'
                : event.canUndo
                ? 'Scan, check in and undo'
                : 'Scan and check in only',
          ),
        ),
        if (demo) ..._demoTools(),
      ],
    );
  }

  List<Widget> _demoTools() {
    final data = ref.watch(admissionStoreProvider);
    final store = ref.read(admissionStoreProvider.notifier);
    return [
      const Divider(height: 32),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(context.tr('Simulate connection failure')),
        subtitle: Text(
          context.tr(
            data.connectionAvailable
                ? 'Demo connection available'
                : 'Demo connection unavailable',
          ),
        ),
        value: !data.connectionAvailable,
        onChanged: (v) => store.simulateConnection(available: !v),
      ),
      const SizedBox(height: 16),
      Text(
        context.tr('Demo tickets'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      Text(
        context.tr(
          'BF-1001 / BF-1002: valid • BF-1003: used • BF-1004: cancelled • BF-1005: refunded • TCK-OTHER: wrong event • PROMO-DEMO: campaign',
        ),
      ),
      const SizedBox(height: 16),
      Text(
        context.tr(
          'Use any valid email and a password of 4+ characters. Demo check-ins reset when the app restarts.',
        ),
        style: const TextStyle(fontSize: 12, color: Brand.muted),
      ),
    ];
  }
}

/// Leaves a door screen: back if it was pushed, else to the home shell.
void leaveDoor(BuildContext context) =>
    context.canPop() ? context.pop() : context.go(AppRoutes.home);

class EventActivity extends ConsumerStatefulWidget {
  const EventActivity({required this.eventId, super.key});
  final String eventId;
  @override
  ConsumerState<EventActivity> createState() => _EventActivityState();
}

class _EventActivityState extends ConsumerState<EventActivity> {
  bool? _reversed;
  bool _today = false;
  @override
  Widget build(BuildContext context) {
    final activity = ref.watch(doorActivityProvider(widget.eventId));
    final now = DateTime.now().toUtc().add(const Duration(hours: 5));
    final entries = (activity.value ?? const <CheckInActivity>[]).where((a) {
      final at = a.at.toUtc().add(const Duration(hours: 5));
      return (_reversed == null || a.reversed == _reversed) &&
          (!_today ||
              (at.year == now.year &&
                  at.month == now.month &&
                  at.day == now.day));
    }).toList();
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              for (final entry in [
                (null, 'All'),
                (false, 'Check-in'),
                (true, 'Reversal'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(context.tr(entry.$2)),
                    selected: _reversed == entry.$1,
                    onSelected: (_) => setState(() => _reversed = entry.$1),
                  ),
                ),
              FilterChip(
                label: Text(context.tr('Today')),
                selected: _today,
                onSelected: (v) => setState(() => _today = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: entries.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.history, size: 48, color: Brand.muted),
                        const SizedBox(height: 16),
                        Text(
                          context.tr('No activity yet'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          context.tr(
                            Env.useStubData
                                ? 'Check in a demo ticket to see activity here.'
                                : 'Check-ins will appear here.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (context, index) {
                    final a = entries[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: Brand.pale,
                        child: Icon(
                          a.reversed ? Icons.undo : Icons.check,
                          color: Brand.ink,
                        ),
                      ),
                      title: Text(
                        '${context.tr(a.reversed ? 'Reversal' : 'Check-in')} · ${a.name}',
                      ),
                      subtitle: Text(
                        [
                          if (a.ticketId.isNotEmpty) a.ticketId,
                          if (a.actor.isNotEmpty) a.actor,
                          eventDate(a.at),
                        ].join('\n'),
                      ),
                      isThreeLine: true,
                    );
                  },
                ),
        ),
      ],
    );
  }
}
