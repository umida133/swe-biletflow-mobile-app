import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/account/data/support_repository.dart';
import 'package:biletflow/features/account/domain/support_models.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/features/admin/domain/csv.dart';
import 'package:biletflow/features/admin/presentation/admin_disputes_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_events_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_orders_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_promo_activity_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_reported_events_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_reports_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_settings_screen.dart';
import 'package:biletflow/features/admin/presentation/admin_users_screen.dart';

import '../../core/network/fake_http_adapter.dart';

const _user = {
  'id': '3bdb2276-81b5-4b5a-946d-894e3cd744ca',
  'email': 'admin@biletflow.kz',
  'full_name': 'Platform Admin',
  'status': 'active',
  'roles': ['platform_admin'],
  'email_verified': true,
  'suspended_reason': null,
  'created_at': '2026-11-25T12:16:51.713122Z',
};

const _settings = {
  'activation_fee_minor': 500000,
  'reservation_ttl_minutes': 10,
  'seat_hold_ttl_minutes': 10,
  'max_seat_holds_per_user': 10,
  'paid_terms_version': '2026-11',
  'currency': 'KZT',
};

const _case = {
  'id': 'c1',
  'opened_by_user_id': 'u9',
  'requester_name': 'Demo Attendee',
  'requester_email': 'attendee@biletflow.kz',
  'event_title': 'Jazz',
  'kind': 'attendee',
  'category': 'refund',
  'subject': 'Charged twice',
  'status': 'open',
  'created_at': '2026-11-25T12:00:00Z',
  'updated_at': '2026-11-25T12:00:00Z',
};

const _reported = {
  'event_id': 'e1',
  'title': 'Jazz',
  'organizer_id': 'o1',
  'organizer_name': 'Aru Events',
  'status': 'published',
  'suspended': false,
  'open_cases': 2,
  'total_cases': 3,
  'last_reported_at': '2026-11-25T12:00:00Z',
};

const _promo = {
  'id': 'r1',
  'redeemed_at': '2026-11-25T12:00:00Z',
  'released': true,
  'code': 'DEMO10',
  'campaign_id': 'k1',
  'campaign_name': 'Launch',
  'event_id': 'e1',
  'event_title': 'Jazz',
  'order_id': 'o1',
  'order_status': 'expired',
  'buyer_email': 'attendee@biletflow.kz',
  'discount_minor': 100000,
};

void _tall(WidgetTester t) {
  t.view.physicalSize = const Size(800, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

const _event = {
  'id': '31f835e1-e537-44ac-be81-6c35eff3ce65',
  'title': 'Tech Meetup Astana (draft)',
  'organizer_id': '88d2667c-45a0-43b4-817b-42a9c568fe37',
  'organizer_name': 'Aru Events',
  'status': 'draft',
  'starts_at': '2026-12-19T13:00:00Z',
  'paid_sales_active': false,
  'suspended_at': null,
  'suspended_reason': null,
};

Map<String, Object?> _page(List<Object?> items) => {
  'items': items,
  'total': items.length,
  'limit': 20,
  'offset': 0,
};

Widget _app(Widget home, FakeHttpAdapter adapter) => ProviderScope(
  overrides: [
    adminRepositoryProvider.overrideWithValue(
      AdminRepository(fakeDio(adapter)),
    ),
  ],
  child: MaterialApp(home: home),
);

void main() {
  group('models', () {
    test('AdminUser parses the live shape', () {
      final user = AdminUser.fromJson(_user);
      expect(user.isAdmin, isTrue);
      expect(user.isSuspended, isFalse);
      expect(user.createdAt, isNotNull);
    });

    test('AdminEvent and PlatformSettings parse', () {
      final event = AdminEvent.fromJson(_event);
      expect(event.organizerName, 'Aru Events');
      expect(event.isSuspended, isFalse);
      final settings = PlatformSettings.fromJson(_settings);
      expect(settings.activationFeeMinor, 500000);
      expect(settings.maxSeatHoldsPerUser, 10);
      expect(settings.paidTermsVersion, '2026-11');
    });

    test('AdminPayment keeps the simulated flag', () {
      final p = AdminPayment.fromJson({
        'id': 'p1',
        'order_id': null,
        'event_id': null,
        'purpose': 'activation_fee',
        'amount_minor': 500000,
        'currency': 'KZT',
        'status': 'succeeded',
        'provider_ref': 'SIM-1',
        'failure_reason': null,
        'is_simulated': true,
        'created_at': '2026-11-25T12:00:00Z',
        'completed_at': null,
      });
      expect(p.isSimulated, isTrue);
      expect(p.providerRef, 'SIM-1');
    });

    test('AdminOrder counts items', () {
      final o = AdminOrder.fromJson({
        'id': 'o1',
        'event_title': 'X',
        'status': 'paid',
        'currency': 'KZT',
        'total_minor': 1000,
        'buyer_name': 'Ann',
        'buyer_email': 'ann@x.kz',
        'items': <Object?>[<String, Object?>{}, <String, Object?>{}],
      });
      expect(o.ticketCount, 2);
      expect(o.totalMinor, 1000);
      expect(o.buyerEmail, 'ann@x.kz');
    });
  });

  group('parseCsv', () {
    test('handles quotes, commas, newlines and CRLF', () {
      final rows = parseCsv('a,b\r\n"x, y","say ""hi"""\n"l1\nl2",\n\n');
      expect(rows, [
        ['a', 'b'],
        ['x, y', 'say "hi"'],
        ['l1\nl2', ''],
      ]);
    });

    test('empty text gives no rows', () => expect(parseCsv(''), isEmpty));
  });

  group('repository', () {
    test('users sends filters and omits empty ones', () async {
      final adapter = FakeHttpAdapter(
        (o) => FakeHttpAdapter.json(_page([_user])),
      );
      final repo = AdminRepository(fakeDio(adapter));
      final page = await repo.users(q: ' ann ', role: 'organizer', offset: 20);
      expect(page.items.single.email, 'admin@biletflow.kz');
      final q = adapter.requests.single.queryParameters;
      expect(q, {'limit': 20, 'offset': 20, 'q': 'ann', 'role': 'organizer'});
    });

    test('suspend posts the reason', () async {
      final adapter = FakeHttpAdapter(
        (o) => FakeHttpAdapter.json({
          ..._event,
          'suspended_at': '2026-11-25T00:00:00Z',
        }),
      );
      final repo = AdminRepository(fakeDio(adapter));
      final event = await repo.suspendEvent('e1', 'fraud suspected');
      expect(event.isSuspended, isTrue);
      expect(adapter.requests.single.path, '/admin/events/e1/suspend');
      expect(adapter.requests.single.data, {'reason': 'fraud suspected'});
    });

    test('updateSettings patches only the given fields', () async {
      final adapter = FakeHttpAdapter((o) => FakeHttpAdapter.json(_settings));
      await AdminRepository(fakeDio(adapter))
          .updateSettings({'seat_hold_ttl_minutes': 15});
      expect(adapter.requests.single.method, 'PATCH');
      expect(adapter.requests.single.data, {'seat_hold_ttl_minutes': 15});
    });

    test('orders and payments send search, status and date range', () async {
      final adapter = FakeHttpAdapter((o) => FakeHttpAdapter.json(_page([])));
      final repo = AdminRepository(fakeDio(adapter));
      // Days are read in Almaty (UTC+5); date_to is the start of the next day.
      final period = (from: DateTime(2026, 11, 1), to: DateTime(2026, 11, 30));
      await repo.orders(q: ' ann ', status: 'paid', period: period);
      await repo.payments(q: 'SIM', status: 'failed', period: period);
      await repo.orders(q: '  ');
      final [orders, payments, plain] = adapter.requests;
      const dates = {
        'date_from': '2026-10-31T19:00:00.000Z',
        'date_to': '2026-11-30T19:00:00.000Z',
      };
      expect(orders.queryParameters, {
        'limit': 20,
        'offset': 0,
        ...dates,
        'q': 'ann',
        'order_status': 'paid',
      });
      expect(payments.queryParameters, {
        'limit': 20,
        'offset': 0,
        ...dates,
        'q': 'SIM',
        'payment_status': 'failed',
      });
      expect(plain.queryParameters, {'limit': 20, 'offset': 0});
    });

    test('monitoring lists parse and send their filters', () async {
      final adapter = FakeHttpAdapter(
        (o) => FakeHttpAdapter.json(
          _page([
            switch (o.path) {
              '/admin/reported-events' => _reported,
              '/admin/disputes' => _case,
              _ => _promo,
            },
          ]),
        ),
      );
      final repo = AdminRepository(fakeDio(adapter));
      final reported = await repo.reportedEvents(onlyOpen: false);
      expect(reported.items.single.openCases, 2);
      expect(adapter.requests.last.queryParameters['only_open'], false);
      final disputes = await repo.disputes(status: SupportStatus.inProgress);
      expect(disputes.items.single.requesterName, 'Demo Attendee');
      expect(
        adapter.requests.last.queryParameters['case_status'],
        'in_progress',
      );
      final promo = await repo.promoActivity(q: 'DEMO10');
      expect(promo.items.single.released, isTrue);
      expect(adapter.requests.last.path, '/admin/promo-activity');
      expect(adapter.requests.last.queryParameters['q'], 'DEMO10');
    });

    test('reportCsv sends the date range', () async {
      final adapter = FakeHttpAdapter(
        (o) => ResponseBody.fromString('a\n', 200),
      );
      await AdminRepository(fakeDio(adapter)).reportCsv(
        'events',
        period: (from: DateTime(2026, 12, 31), to: DateTime(2026, 12, 31)),
      );
      expect(adapter.requests.single.queryParameters, {
        'date_from': '2026-12-30T19:00:00.000Z',
        'date_to': '2026-12-31T19:00:00.000Z',
      });
    });

    test('reportCsv requests plain text', () async {
      final adapter = FakeHttpAdapter(
        (o) => ResponseBody.fromString('a,b\n1,2\n', 200),
      );
      final text = await AdminRepository(fakeDio(adapter)).reportCsv('users');
      expect(text, 'a,b\n1,2\n');
      expect(adapter.requests.single.path, '/admin/reports/users.csv');
      expect(adapter.requests.single.responseType, ResponseType.plain);
    });
  });

  group('screens', () {
    testWidgets('users list shows roles and opens the detail sheet', (t) async {
      final adapter = FakeHttpAdapter((o) {
        if (o.path == '/admin/users/${_user['id']}') {
          return FakeHttpAdapter.json(_user);
        }
        return FakeHttpAdapter.json(_page([_user]));
      });
      await t.pumpWidget(_app(const AdminUsersScreen(), adapter));
      await t.pumpAndSettle();
      expect(find.text('Platform Admin'), findsOneWidget);
      expect(find.text('Platform admin'), findsWidgets);
      await t.tap(find.text('Platform Admin'));
      await t.pumpAndSettle();
      expect(find.text('Email verified'), findsOneWidget);
      expect(find.text('Suspend'), findsOneWidget);
    });

    testWidgets('suspending an event asks for a reason first', (t) async {
      final adapter = FakeHttpAdapter((o) {
        if (o.method == 'POST') {
          return FakeHttpAdapter.json({
            ..._event,
            'suspended_at': '2026-11-25T00:00:00Z',
          });
        }
        return FakeHttpAdapter.json(_page([_event]));
      });
      await t.pumpWidget(_app(const AdminEventsScreen(), adapter));
      await t.pumpAndSettle();
      await t.tap(find.text('Suspend'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Suspend'));
      await t.pumpAndSettle();
      expect(
        find.text('Enter a reason of at least 3 characters.'),
        findsOneWidget,
      );
      await t.enterText(find.byType(TextFormField), 'spam listing');
      await t.tap(find.widgetWithText(FilledButton, 'Suspend'));
      await t.pumpAndSettle();
      final post = adapter.requests.firstWhere((r) => r.method == 'POST');
      expect(jsonEncode(post.data), '{"reason":"spam listing"}');
    });

    testWidgets('settings validate bounds and send only changed fields', (
      t,
    ) async {
      _tall(t);
      final adapter = FakeHttpAdapter(
        (o) => FakeHttpAdapter.json({
          ..._settings,
          if (o.method == 'PATCH') ...o.data as Map<String, dynamic>,
        }),
      );
      await t.pumpWidget(_app(const AdminSettingsScreen(), adapter));
      await t.pumpAndSettle();
      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(5));
      // Fee, terms version, reservation, seat hold, holds per user.
      await t.enterText(fields.at(0), '12x');
      await t.enterText(fields.at(1), 'bad version');
      await t.enterText(fields.at(2), '121');
      await t.enterText(fields.at(3), '0');
      await t.enterText(fields.at(4), '51');
      await t.tap(find.text('Save settings'));
      await t.pump();
      expect(
        find.text('Enter an amount in tenge, for example 1500.00.'),
        findsOneWidget,
      );
      expect(find.textContaining('1–32 Latin letters'), findsOneWidget);
      expect(
        find.text('Enter a whole number from 1 to 120.'),
        findsNWidgets(2),
      );
      expect(find.text('Enter a whole number from 1 to 50.'), findsOneWidget);

      await t.enterText(fields.at(0), '5000');
      await t.enterText(fields.at(1), '2026-11');
      await t.enterText(fields.at(2), '10');
      await t.enterText(fields.at(3), '120');
      await t.enterText(fields.at(4), '10');
      await t.tap(find.text('Save settings'));
      await t.pumpAndSettle();
      final patch = adapter.requests.singleWhere((r) => r.method == 'PATCH');
      expect(patch.data, {'seat_hold_ttl_minutes': 120});
    });

    testWidgets('a new terms version is confirmed before saving', (t) async {
      _tall(t);
      final adapter = FakeHttpAdapter(
        (o) => FakeHttpAdapter.json({
          ..._settings,
          if (o.method == 'PATCH') ...o.data as Map<String, dynamic>,
        }),
      );
      await t.pumpWidget(_app(const AdminSettingsScreen(), adapter));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).at(1), '2026-12');
      await t.tap(find.text('Save settings'));
      await t.pumpAndSettle();
      expect(
        find.text('Organizers will have to accept the paid-event terms again.'),
        findsOneWidget,
      );
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(adapter.requests.any((r) => r.method == 'PATCH'), isFalse);
      await t.tap(find.text('Save settings'));
      await t.pumpAndSettle();
      await t.tap(find.text('Change version'));
      await t.pumpAndSettle();
      final patch = adapter.requests.singleWhere((r) => r.method == 'PATCH');
      expect(patch.data, {'paid_terms_version': '2026-12'});
    });

    testWidgets('orders show the buyer and filter by status', (t) async {
      final adapter = FakeHttpAdapter(
        (o) => FakeHttpAdapter.json(
          _page([
            {
              'id': 'o1',
              'event_title': 'Jazz',
              'buyer_name': 'Ann Lee',
              'buyer_email': 'ann@x.kz',
              'status': 'paid',
              'items': <Object>[],
            },
          ]),
        ),
      );
      await t.pumpWidget(_app(const AdminOrdersScreen(), adapter));
      await t.pumpAndSettle();
      expect(find.text('Ann Lee'), findsOneWidget);
      expect(find.text('ann@x.kz'), findsOneWidget);
      await t.tap(find.widgetWithText(ChoiceChip, 'Refunded'));
      await t.pumpAndSettle();
      expect(adapter.requests.last.queryParameters['order_status'], 'refunded');
    });

    testWidgets('reported events open their cases and suspend sales', (
      t,
    ) async {
      _tall(t);
      final adapter = FakeHttpAdapter((o) {
        if (o.method == 'POST') {
          return FakeHttpAdapter.json({
            ..._event,
            'suspended_at': '2026-11-25T00:00:00Z',
          });
        }
        return FakeHttpAdapter.json(
          _page([o.path == '/support/cases' ? _case : _reported]),
        );
      });
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            adminRepositoryProvider.overrideWithValue(
              AdminRepository(fakeDio(adapter)),
            ),
            supportRepositoryProvider.overrideWithValue(
              SupportRepository(fakeDio(adapter)),
            ),
          ],
          child: const MaterialApp(home: AdminReportedEventsScreen()),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Open cases: 2 / 3'), findsOneWidget);

      await t.tap(find.text('Support cases'));
      await t.pumpAndSettle();
      expect(find.text('Charged twice'), findsOneWidget);
      expect(
        adapter.requests
            .firstWhere((r) => r.path == '/support/cases')
            .queryParameters['event_id'],
        'e1',
      );
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      expect(find.text('Charged twice'), findsNothing);

      await t.tap(find.text('Suspend'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField), 'fraud reports');
      await t.tap(find.widgetWithText(FilledButton, 'Suspend'));
      await t.pumpAndSettle();
      final post = adapter.requests.singleWhere((r) => r.method == 'POST');
      expect(post.path, '/admin/events/e1/suspend');
      expect(post.data, {'reason': 'fraud reports'});
    });

    testWidgets('disputes show who asked about which event', (t) async {
      final adapter = FakeHttpAdapter(
        (o) => FakeHttpAdapter.json(_page([_case])),
      );
      await t.pumpWidget(_app(const AdminDisputesScreen(), adapter));
      await t.pumpAndSettle();
      expect(find.text('Charged twice'), findsOneWidget);
      expect(find.text('Jazz'), findsOneWidget);
      expect(
        find.text('Requester: Demo Attendee · attendee@biletflow.kz'),
        findsOneWidget,
      );
    });

    testWidgets('promo activity lists code, discount and release', (t) async {
      final adapter = FakeHttpAdapter(
        (o) => FakeHttpAdapter.json(_page([_promo])),
      );
      await t.pumpWidget(_app(const AdminPromoActivityScreen(), adapter));
      await t.pumpAndSettle();
      expect(find.text('DEMO10'), findsOneWidget);
      expect(find.text('1 000 ₸'), findsOneWidget);
      expect(find.text('Released: the use no longer counts'), findsOneWidget);
    });

    testWidgets('reports preview renders parsed rows', (t) async {
      final adapter = FakeHttpAdapter(
        (o) => ResponseBody.fromString('id,name\n1,"Doe, Jane"\n', 200),
      );
      await t.pumpWidget(_app(const AdminReportsScreen(), adapter));
      await t.pumpAndSettle();
      expect(find.text('Doe, Jane'), findsOneWidget);
      expect(find.text('Copy CSV'), findsOneWidget);
    });
  });
}
