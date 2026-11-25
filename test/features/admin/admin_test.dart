import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';
import 'package:biletflow/features/admin/domain/csv.dart';
import 'package:biletflow/features/admin/presentation/admin_events_screen.dart';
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
      final settings = PlatformSettings.fromJson({
        'activation_fee_minor': 500000,
        'currency': 'KZT',
      });
      expect(settings.activationFeeMinor, 500000);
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
        'items': <Object?>[<String, Object?>{}, <String, Object?>{}],
      });
      expect(o.ticketCount, 2);
      expect(o.totalMinor, 1000);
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

    test('updateSettings patches the fee', () async {
      final adapter = FakeHttpAdapter(
        (o) => FakeHttpAdapter.json({
          'activation_fee_minor': 100,
          'currency': 'KZT',
        }),
      );
      await AdminRepository(fakeDio(adapter))
          .updateSettings(activationFeeMinor: 100);
      expect(adapter.requests.single.method, 'PATCH');
      expect(adapter.requests.single.data, {'activation_fee_minor': 100});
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

    testWidgets('settings rejects non-numeric fee and saves a valid one', (
      t,
    ) async {
      final adapter = FakeHttpAdapter((o) {
        final fee = o.method == 'PATCH' ? 700000 : 500000;
        return FakeHttpAdapter.json({
          'activation_fee_minor': fee,
          'currency': 'KZT',
        });
      });
      await t.pumpWidget(_app(const AdminSettingsScreen(), adapter));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField), '12x');
      await t.tap(find.text('Save settings'));
      await t.pump();
      expect(
        find.text('Enter an amount in tenge, for example 1500.00.'),
        findsOneWidget,
      );
      await t.enterText(find.byType(TextFormField), '7000');
      await t.tap(find.text('Save settings'));
      await t.pumpAndSettle();
      final patch = adapter.requests.firstWhere((r) => r.method == 'PATCH');
      expect(patch.data, {'activation_fee_minor': 700000});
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
