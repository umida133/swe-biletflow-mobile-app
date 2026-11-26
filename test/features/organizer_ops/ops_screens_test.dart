import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/organizer_ops/data/ops_repository.dart';
import 'package:biletflow/features/organizer_ops/presentation/campaigns_screen.dart';
import 'package:biletflow/features/organizer_ops/presentation/event_orders_screen.dart';
import 'package:biletflow/features/organizer_ops/presentation/event_staff_screen.dart';
import 'package:biletflow/features/organizer_ops/presentation/paid_sales_screen.dart';

import '../../core/network/fake_http_adapter.dart';

Widget _app(Widget screen, FakeHttpAdapter holder) {
  return ProviderScope(
    overrides: [
      organizerOpsRepositoryProvider.overrideWithValue(
        OrganizerOpsRepository(fakeDio(holder)),
      ),
    ],
    child: MaterialApp(home: screen),
  );
}

void main() {
  const event = {
    'id': 'e1',
    'title': 'Almaty Jazz Night',
    'timezone': 'Asia/Almaty',
  };

  testWidgets('orders screen lists orders and filters by status', (
    tester,
  ) async {
    final adapter = FakeHttpAdapter((o) {
      if (o.path == '/events/e1') return FakeHttpAdapter.json(event);
      return FakeHttpAdapter.json({
        'items': [
          {
            'id': 'a1b2c3d4-0000-0000-0000-000000000000',
            'status': 'paid',
            'currency': 'KZT',
            'subtotal_minor': 1000000,
            'discount_minor': 0,
            'fees_minor': 0,
            'total_minor': 1000000,
            'created_at': '2026-11-25T11:59:00Z',
            'items': [
              {
                'id': 'i',
                'ticket_type_name': 'Standard',
                'unit_price_minor': 1000000,
                'attendee_name': 'Aigerim',
              },
            ],
          },
        ],
        'total': 1,
        'limit': 20,
        'offset': 0,
      });
    });
    await tester.pumpWidget(
      _app(const EventOrdersScreen(eventId: 'e1'), adapter),
    );
    await tester.pumpAndSettle();
    expect(find.text('Aigerim'), findsOneWidget);
    expect(find.text('Paid'), findsWidgets);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Refunded'));
    await tester.pumpAndSettle();
    expect(adapter.requests.last.queryParameters['order_status'], 'refunded');
  });

  testWidgets('staff screen shows a clear message for an unknown email', (
    tester,
  ) async {
    final adapter = FakeHttpAdapter((o) {
      if (o.path == '/events/e1') return FakeHttpAdapter.json(event);
      if (o.method == 'POST') {
        return FakeHttpAdapter.json({
          'error': {'code': 'user_not_found', 'message': 'nope'},
        }, statusCode: 404);
      }
      return FakeHttpAdapter.json(<Object>[]);
    });
    await tester.pumpWidget(
      _app(const EventStaffScreen(eventId: 'e1'), adapter),
    );
    await tester.pumpAndSettle();
    expect(find.text('No check-in staff yet'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ghost@x.kz');
    await tester.tap(find.text('Add staff'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No BiletFlow account'), findsOneWidget);
  });

  testWidgets('campaigns screen shows code, discount and the promo-only note', (
    tester,
  ) async {
    final adapter = FakeHttpAdapter((o) {
      if (o.path == '/events/e1') return FakeHttpAdapter.json(event);
      if (o.path == '/events/e1/ticket-types') {
        return FakeHttpAdapter.json(<Object>[]);
      }
      return FakeHttpAdapter.json([
        {
          'id': 'c1',
          'name': 'Launch -10%',
          'discount_type': 'percent',
          'discount_value': 10,
          'status': 'active',
          'code': 'DEMO10',
          'qr_link': 'http://x',
          'max_redemptions': 100,
          'redemption_count': 3,
          'ticket_type_ids': <String>[],
        },
      ]);
    });
    await tester.pumpWidget(
      _app(const CampaignsScreen(eventId: 'e1'), adapter),
    );
    await tester.pumpAndSettle();
    expect(find.text('DEMO10'), findsOneWidget);
    expect(find.text('-10%'), findsOneWidget);
    expect(find.text('3 / 100 redeemed'), findsOneWidget);
    expect(find.textContaining('never admits entry'), findsOneWidget);
  });

  testWidgets('paid sales disables activation while requirements are unmet', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(800, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final adapter = FakeHttpAdapter((o) {
      if (o.path == '/events/e1') return FakeHttpAdapter.json(event);
      return FakeHttpAdapter.json({
        'event_id': 'e1',
        'paid_sales_active': false,
        'fee_minor': 500000,
        'currency': 'KZT',
        'profile_complete': true,
        'verified': false,
        'payout_account_connected': false,
        'activation_payment': null,
      });
    });
    await tester.pumpWidget(
      _app(const PaidSalesScreen(eventId: 'e1'), adapter),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Complete all requirements to activate.', skipOffstage: false),
      findsOneWidget,
    );
    expect(find.text('Missing', skipOffstage: false), findsNWidgets(3));
    expect(
      find.textContaining('simulated', skipOffstage: false),
      findsOneWidget,
    );
  });
}
