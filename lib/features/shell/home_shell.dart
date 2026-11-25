import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/account/presentation/account_screen.dart';
import 'package:biletflow/features/account/presentation/notifications_providers.dart';
import 'package:biletflow/features/admin/presentation/admin_home_screen.dart';
import 'package:biletflow/features/attendee/presentation/discover_screen.dart';
import 'package:biletflow/features/attendee/presentation/my_tickets_screen.dart';
import 'package:biletflow/features/auth/presentation/auth_controller.dart';
import 'package:biletflow/features/events/presentation/event_selection_screen.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';
import 'package:biletflow/features/organizer/presentation/organizer_home_screen.dart';

/// The destinations of the home shell. Which of them a user sees depends on
/// who they are: everyone browses and holds tickets; Event Admins (assigned to
/// events) also get the door tools, organizers their dashboard, platform
/// admins the moderation area.
enum HomeTab {
  discover('discover', 'Discover', Icons.explore_outlined, Icons.explore),
  tickets(
    'tickets',
    'My tickets',
    Icons.confirmation_number_outlined,
    Icons.confirmation_number,
  ),
  checkIn(
    'checkin',
    'Check-in',
    Icons.qr_code_scanner_outlined,
    Icons.qr_code_scanner,
  ),
  organizer(
    'organizer',
    'Organize',
    Icons.event_note_outlined,
    Icons.event_note,
  ),
  admin(
    'admin',
    'Admin',
    Icons.admin_panel_settings_outlined,
    Icons.admin_panel_settings,
  ),
  account('account', 'Account', Icons.person_outline, Icons.person);

  const HomeTab(this.key, this.label, this.icon, this.selectedIcon);

  final String key;
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  static HomeTab? fromKey(String? key) {
    for (final t in HomeTab.values) {
      if (t.key == key) return t;
    }
    return null;
  }
}

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({this.initialTab, super.key});

  /// Query value of `/home?tab=`; ignored when the user lacks that tab.
  final String? initialTab;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  HomeTab _current = HomeTab.discover;
  final Set<HomeTab> _opened = {HomeTab.discover};

  @override
  void initState() {
    super.initState();
    final wanted = HomeTab.fromKey(widget.initialTab);
    if (wanted != null) {
      _current = wanted;
      _opened.add(wanted);
    }
  }

  @override
  void didUpdateWidget(covariant HomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wanted = HomeTab.fromKey(widget.initialTab);
    if (wanted != null && widget.initialTab != oldWidget.initialTab) {
      _select(wanted);
    }
  }

  void _select(HomeTab tab) => setState(() {
    _current = tab;
    _opened.add(tab);
  });

  List<HomeTab> _tabsFor({required bool organizer, required bool admin}) {
    final assigned = ref.watch(eventsControllerProvider).value;
    return [
      HomeTab.discover,
      HomeTab.tickets,
      if (assigned != null && assigned.isNotEmpty) HomeTab.checkIn,
      if (organizer) HomeTab.organizer,
      if (admin) HomeTab.admin,
      HomeTab.account,
    ];
  }

  Widget _page(HomeTab tab) => switch (tab) {
    HomeTab.discover => const DiscoverScreen(),
    HomeTab.tickets => const MyTicketsScreen(),
    HomeTab.checkIn => const EventSelectionScreen(embedded: true),
    HomeTab.organizer => const OrganizerHomeScreen(),
    HomeTab.admin => const AdminHomeScreen(),
    HomeTab.account => const AccountScreen(),
  };

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).user;
    final tabs = _tabsFor(
      organizer: user?.isOrganizer ?? false,
      admin: user?.isPlatformAdmin ?? false,
    );
    // A tab can disappear (e.g. assignments change): fall back to the first.
    final selected = tabs.contains(_current) ? _current : tabs.first;
    final unread = ref.watch(unreadNotificationsProvider).value ?? 0;
    return Scaffold(
      body: IndexedStack(
        index: tabs.indexOf(selected),
        children: [
          for (final tab in tabs)
            KeyedSubtree(
              key: ValueKey(tab),
              child: _opened.contains(tab)
                  ? _page(tab)
                  : const SizedBox.shrink(),
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tabs.indexOf(selected),
        onDestinationSelected: (i) => _select(tabs[i]),
        destinations: [
          for (final tab in tabs)
            NavigationDestination(
              icon: _icon(tab, tab.icon, unread),
              selectedIcon: _icon(tab, tab.selectedIcon, unread),
              label: context.tr(tab.label),
            ),
        ],
      ),
    );
  }

  Widget _icon(HomeTab tab, IconData icon, int unread) =>
      tab == HomeTab.account && unread > 0
      ? Badge(label: Text('$unread'), child: Icon(icon))
      : Icon(icon);
}
