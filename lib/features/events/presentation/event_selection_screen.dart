import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/features/check_in/data/demo_admission_store.dart';
import 'package:biletflow/features/check_in/data/door_repository.dart';
import 'package:biletflow/features/events/domain/event.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';
import 'package:biletflow/shared/widgets/demo_banner.dart';

String phaseLabel(EventPhase phase) => switch (phase) {
  EventPhase.active => 'Active',
  EventPhase.upcoming => 'Upcoming',
  EventPhase.completed => 'Completed',
  EventPhase.cancelled => 'Cancelled',
};

/// Date and time in the event's own zone (Almaty when none is known).
String eventDate(DateTime date, [String? timezone]) =>
    formatDateTime(date, timezone);

class EventSelectionScreen extends ConsumerStatefulWidget {
  /// [embedded] is true inside the home shell, where the shell already offers
  /// account and sign-out.
  const EventSelectionScreen({this.embedded = false, super.key});

  final bool embedded;
  @override
  ConsumerState<EventSelectionScreen> createState() =>
      _EventSelectionScreenState();
}

class _EventSelectionScreenState extends ConsumerState<EventSelectionScreen> {
  String _query = '';
  EventPhase? _phase;
  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(authControllerProvider.select((s) => s.errorMessage), (
      _,
      next,
    ) {
      if (next != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.tr(next))));
      }
    });
    final events = ref.watch(eventsControllerProvider);
    final admissions = ref.watch(admissionStoreProvider);
    final user = ref.watch(authControllerProvider).user;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Select event')),
        actions: [
          IconButton(
            tooltip: context.tr('Reload'),
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.read(eventsControllerProvider.notifier).refresh(),
          ),
          if (!widget.embedded) ...[
            IconButton(
              tooltip: context.tr('Account'),
              icon: const Icon(Icons.account_circle_outlined),
              onPressed: _account,
            ),
            IconButton(
              tooltip: context.tr('Sign out'),
              icon: const Icon(Icons.logout),
              onPressed: () async {
                await ref.read(authControllerProvider.notifier).signOut();
              },
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () =>
              ref.read(eventsControllerProvider.notifier).refresh(),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (Env.useStubData) const DemoBanner(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('Your events'),
                            style: Theme.of(context).textTheme.headlineLarge,
                          ),
                          Text(
                            context.tr(
                              'Only events assigned to you appear here.',
                            ),
                            style: const TextStyle(color: Brand.muted),
                          ),
                          if (user != null && !widget.embedded)
                            Text(
                              '${context.tr('Signed in as')} ${user.email}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Brand.muted,
                              ),
                            ),
                          const SizedBox(height: 20),
                          TextField(
                            onChanged: (v) =>
                                setState(() => _query = v.toLowerCase().trim()),
                            decoration: InputDecoration(
                              hintText: context.tr('Search events'),
                              prefixIcon: const Icon(Icons.search),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          for (final phase in [null, ...EventPhase.values])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(
                                  context.tr(
                                    phase == null ? 'All' : phaseLabel(phase),
                                  ),
                                ),
                                selected: _phase == phase,
                                onSelected: (_) =>
                                    setState(() => _phase = phase),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
              events.when(
                loading: () => const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: FilledButton(
                      onPressed: () =>
                          ref.read(eventsControllerProvider.notifier).refresh(),
                      child: Text(context.tr('Try again')),
                    ),
                  ),
                ),
                data: (all) {
                  final data = all
                      .where(
                        (e) =>
                            (_phase == null || e.phase == _phase) &&
                            '${e.name} ${e.venue}'.toLowerCase().contains(
                              _query,
                            ),
                      )
                      .toList();
                  if (data.isEmpty) {
                    return SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            context.tr(
                              all.isEmpty
                                  ? 'No events assigned to you.'
                                  : 'No matching events',
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    sliver: SliverList.separated(
                      itemCount: data.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (context, i) {
                        final event = data[i];
                        final demoTickets = admissions.tickets
                            .where((t) => t.eventId == event.id)
                            .toList();
                        // Live totals (refreshed after every scan); the event
                        // payload is only the numbers from when the list loaded.
                        final live = Env.useStubData
                            ? null
                            : ref.watch(doorStatsProvider(event.id)).value;
                        final total = Env.useStubData
                            ? demoTickets.length
                            : live?.issued ?? event.ticketsIssued;
                        final checked = Env.useStubData
                            ? demoTickets.where((t) => t.checkedIn).length
                            : live?.checkedIn ?? event.ticketsCheckedIn;
                        return Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () {
                              ref
                                  .read(selectedEventProvider.notifier)
                                  .select(event);
                              context.push(AppRoutes.checkInEvent(event.id));
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 8,
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Brand.pale,
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.local_activity_outlined,
                                          color: Brand.ink,
                                        ),
                                      ),
                                      Chip(
                                        label: Text(
                                          context.tr(phaseLabel(event.phase)),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    event.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    event.venue,
                                    style: const TextStyle(color: Brand.muted),
                                  ),
                                  Text(
                                    eventDate(event.startsAt),
                                    style: const TextStyle(
                                      color: Brand.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  LinearProgressIndicator(
                                    value: total == 0 ? 0 : checked / total,
                                    minHeight: 6,
                                    borderRadius: BorderRadius.circular(8),
                                    backgroundColor: Brand.pale,
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '$checked / $total ${context.tr('Checked in')}',
                                        ),
                                      ),
                                      const Icon(Icons.arrow_forward, size: 20),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _account() {
    final user = ref.read(authControllerProvider).user;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('Account'),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: Brand.pale,
                    child: Icon(Icons.person_outline),
                  ),
                  title: Text(user?.name ?? ''),
                  subtitle: Text(user?.email ?? ''),
                ),
                Text(context.tr('Event admin')),
                const Divider(height: 32),
                Wrap(
                  spacing: 16,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(context.tr('Language')),
                    const LanguagePicker(),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  context.tr(
                    'Use any valid email and a password of 4+ characters. Demo check-ins reset when the app restarts.',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
