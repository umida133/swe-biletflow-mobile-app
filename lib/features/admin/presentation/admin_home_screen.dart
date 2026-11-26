import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart' show formatDateTime;
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/features/admin/presentation/admin_users_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_widgets.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

class _SearchResults {
  const _SearchResults(this.users, this.events);

  final List<AdminUser> users;
  final List<AdminEvent> events;
}

/// Admin dashboard: platform-wide search and links to every section.
class AdminHomeScreen extends ConsumerStatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  ConsumerState<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends ConsumerState<AdminHomeScreen> {
  _SearchResults? _results;
  Object? _error;
  bool _searching = false;
  int _generation = 0;

  Future<void> _search(String query) async {
    final q = query.trim();
    final generation = ++_generation;
    if (q.isEmpty) {
      setState(() {
        _results = null;
        _error = null;
        _searching = false;
      });
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
    });
    final repo = ref.read(adminRepositoryProvider);
    try {
      final found = await (
        repo.users(q: q, limit: 5),
        repo.events(q: q, limit: 5),
      ).wait;
      if (!mounted || generation != _generation) return;
      setState(() {
        _results = _SearchResults(found.$1.items, found.$2.items);
        _searching = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e;
        _searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections = <(String, String, IconData, String)>[
      (
        'Users',
        'Accounts, roles, suspensions',
        Icons.people_outline,
        AppRoutes.adminUsers,
      ),
      (
        'Events',
        'Moderate and suspend sales',
        Icons.event_outlined,
        AppRoutes.adminEvents,
      ),
      (
        'Support cases',
        'Escalated requests and reported events',
        Icons.support_agent_outlined,
        AppRoutes.support,
      ),
      (
        'Reported events',
        'Events with support cases',
        Icons.flag_outlined,
        AppRoutes.adminReportedEvents,
      ),
      (
        'Disputes',
        'Payment and refund cases',
        Icons.gavel_outlined,
        AppRoutes.adminDisputes,
      ),
      (
        'Promo activity',
        'Promo code uses and discounts',
        Icons.local_offer_outlined,
        AppRoutes.adminPromoActivity,
      ),
      (
        'Orders',
        'Every order on the platform',
        Icons.receipt_long_outlined,
        AppRoutes.adminOrders,
      ),
      (
        'Payments',
        'Simulated payment records',
        Icons.payments_outlined,
        AppRoutes.adminPayments,
      ),
      (
        'Activations',
        'Paid-sales activation fees',
        Icons.verified_outlined,
        AppRoutes.adminActivations,
      ),
      (
        'Settings',
        'Platform configuration',
        Icons.tune,
        AppRoutes.adminSettings,
      ),
      (
        'Reports',
        'CSV exports',
        Icons.table_chart_outlined,
        AppRoutes.adminReports,
      ),
    ];
    final results = _results;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Platform admin'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            context.tr('Search the platform'),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          AdminSearchField(
            hint: 'Name, email or event title',
            onSubmitted: _search,
          ),
          if (_searching)
            const Padding(padding: EdgeInsets.all(24), child: LoadingView())
          else if (_error != null)
            SizedBox(height: 200, child: ErrorView(error: _error!))
          else if (results != null) ...[
            SectionTitle(
              '${context.tr('Users')} (${results.users.length})',
              trailing: TextButton(
                onPressed: () => context.push(AppRoutes.adminUsers),
                child: Text(context.tr('All users')),
              ),
            ),
            if (results.users.isEmpty)
              Text(context.tr('No users found.'))
            else
              for (final user in results.users)
                AdminUserCard(
                  user: user,
                  onTap: () => showAdminUserSheet(context, user.id),
                ),
            SectionTitle(
              '${context.tr('Events')} (${results.events.length})',
              trailing: TextButton(
                onPressed: () => context.push(AppRoutes.adminEvents),
                child: Text(context.tr('All events')),
              ),
            ),
            if (results.events.isEmpty)
              Text(context.tr('No events found.'))
            else
              for (final event in results.events)
                InfoCard(
                  onTap: () => context.push(AppRoutes.adminEvents),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '${event.organizerName}'
                        '${event.startsAt == null ? '' : ' · ${formatDateTime(event.startsAt!)}'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        children: [
                          StatusPill(
                            context.tr(humanize(event.status)),
                            tone: eventStatusTone(event.status),
                          ),
                          if (event.isSuspended)
                            StatusPill(
                              context.tr('Sales suspended'),
                              tone: PillTone.danger,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
          ] else ...[
            SectionTitle(context.tr('Sections')),
            for (final (title, subtitle, icon, route) in sections)
              InfoCard(
                onTap: () => context.push(route),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Brand.pale,
                        borderRadius: BorderRadius.circular(Brand.radiusSm),
                      ),
                      child: Icon(icon, color: Brand.accentStrong),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr(title),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            context.tr(subtitle),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: Brand.muted),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
