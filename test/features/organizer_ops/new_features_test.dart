import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/organizer_ops/data/ops_repository.dart';
import 'package:biletflow/features/organizer_ops/domain/ops_models.dart';
import 'package:biletflow/features/organizer_ops/presentation/campaigns_screen.dart';
import 'package:biletflow/features/organizer_ops/presentation/event_orders_screen.dart';
import 'package:biletflow/features/organizer_ops/presentation/paid_sales_screen.dart';

import '../../core/network/fake_http_adapter.dart';

const _event = {'id': 'e1', 'title': 'Jazz', 'timezone': 'Asia/Almaty'};

const _order = {
  'id': 'a1b2c3d4-0000-0000-0000-000000000000',
  'status': 'paid',
  'total_minor': 100,
  'created_at': '2026-11-25T11:59:00Z',
  'buyer_name': 'Dana Buyer',
  'buyer_email': 'dana@example.com',
  'items': [
    {'id': 'i', 'ticket_type_name': 'Standard', 'attendee_name': 'Aigerim'},
  ],
};

const _campaign = {
  'id': 'c1',
  'name': 'Launch',
  'discount_type': 'percent',
  'discount_value': 10,
  'status': 'active',
  'code': 'DEMO10',
  'qr_link': 'http://x',
  'redemption_count': 3,
  'ticket_type_ids': <String>[],
};

Map<String, Object?> _activation({required bool accepted}) => {
  'paid_sales_active': false,
  'fee_minor': 500000,
  'currency': 'KZT',
  'profile_complete': true,
  'verified': true,
  'payout_account_connected': true,
  'terms_accepted': accepted,
  'terms_version': '2026-11',
  'terms_url': 'https://web.test.invalid/terms',
};

Widget _app(Widget screen, FakeHttpAdapter adapter) => ProviderScope(
  overrides: [
    organizerOpsRepositoryProvider.overrideWithValue(
      OrganizerOpsRepository(fakeDio(adapter)),
    ),
  ],
  child: MaterialApp(home: screen),
);

void _tallScreen(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(800, 2400)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  test('orders read the buyer and prefer it over the attendee', () {
    final order = EventOrder.fromJson(_order);
    expect(order.buyerEmail, 'dana@example.com');
    expect(order.buyerLabel, 'Dana Buyer');
  });

  test('activation is not ready until the terms are accepted', () {
    expect(
      ActivationChecklist.fromJson(_activation(accepted: false)).ready,
      isFalse,
    );
    expect(
      ActivationChecklist.fromJson(_activation(accepted: true)).ready,
      isTrue,
    );
  });

  test('accepting posts the version that was shown', () async {
    final adapter = FakeHttpAdapter(
      (_) => FakeHttpAdapter.json(_activation(accepted: true)),
    );
    final result = await OrganizerOpsRepository(fakeDio(adapter))
        .acceptPaidTerms('2026-11');
    expect(adapter.requests.single.path, '/organizers/me/paid-terms/accept');
    expect(adapter.requests.single.data, {'version': '2026-11'});
    expect(result.termsAccepted, isTrue);
  });

  test('campaign update sends code and discount', () async {
    final adapter = FakeHttpAdapter((_) => FakeHttpAdapter.json(_campaign));
    await OrganizerOpsRepository(fakeDio(adapter)).updateCampaign(
      'c1',
      const CampaignDraft(
        name: 'Launch',
        discountType: 'fixed',
        discountValue: 5000,
        code: 'NEWCODE',
      ),
    );
    final body = adapter.requests.single.data as Map<String, dynamic>;
    expect(body['code'], 'NEWCODE');
    expect(body['discount_type'], 'fixed');
    expect(body['discount_value'], 5000);
  });

  testWidgets('accepting the terms enables activation', (tester) async {
    _tallScreen(tester);
    var accepted = false;
    final adapter = FakeHttpAdapter((o) {
      if (o.path == '/events/e1') return FakeHttpAdapter.json(_event);
      if (o.path == '/organizers/me/paid-terms/accept') accepted = true;
      return FakeHttpAdapter.json(_activation(accepted: accepted));
    });
    await tester.pumpWidget(
      _app(const PaidSalesScreen(eventId: 'e1'), adapter),
    );
    await tester.pumpAndSettle();
    expect(find.text('Terms version: 2026-11'), findsOneWidget);
    expect(find.text('Read the paid-event terms'), findsOneWidget);
    expect(find.text('Complete all requirements to activate.'), findsOneWidget);
    OutlinedButton accept() =>
        tester.widget(find.widgetWithText(OutlinedButton, 'Accept terms'));
    expect(accept().onPressed, isNull);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text('Accept terms'));
    await tester.pumpAndSettle();
    expect(accepted, isTrue);
    expect(find.text('Accept terms'), findsNothing);
    expect(find.text('Complete all requirements to activate.'), findsNothing);
  });

  testWidgets('order card and detail show the buyer', (tester) async {
    _tallScreen(tester);
    final adapter = FakeHttpAdapter(
      (o) => FakeHttpAdapter.json(
        o.path == '/events/e1'
            ? _event
            : {
                'items': [_order],
                'total': 1,
              },
      ),
    );
    await tester.pumpWidget(
      _app(const EventOrdersScreen(eventId: 'e1'), adapter),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dana Buyer'), findsOneWidget);
    expect(find.text('dana@example.com'), findsOneWidget);
    await tester.tap(find.text('Dana Buyer'));
    await tester.pumpAndSettle();
    expect(find.text('Buyer email'), findsOneWidget);
    expect(find.text('dana@example.com'), findsNWidgets(2));
  });

  testWidgets(
    'editing a campaign allows code and discount and shows why a save '
    'was refused',
    (tester) async {
      _tallScreen(tester);
      final adapter = FakeHttpAdapter((o) {
        if (o.path == '/events/e1') return FakeHttpAdapter.json(_event);
        if (o.path == '/events/e1/ticket-types') {
          return FakeHttpAdapter.json(<Object>[]);
        }
        if (o.method == 'PATCH') {
          return FakeHttpAdapter.json({
            'error': {
              'code': 'promo_code_taken',
              'message': 'This promo code is already in use',
            },
          }, statusCode: 409);
        }
        return FakeHttpAdapter.json([_campaign]);
      });
      await tester.pumpWidget(
        _app(const CampaignsScreen(eventId: 'e1'), adapter),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(
        find.text('Orders already placed keep their discount.'),
        findsOneWidget,
      );
      Finder field(String label) => find.widgetWithText(TextFormField, label);
      await tester.enterText(field('Promo code'), '');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('Use 4 to 32 letters or digits.'), findsOneWidget);
      await tester.enterText(field('Promo code'), 'taken1');
      await tester.enterText(field('Discount (1-100 %)'), '25');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      final patch = adapter.requests.singleWhere(
        (RequestOptions r) => r.method == 'PATCH',
      );
      expect((patch.data as Map<String, dynamic>)['code'], 'TAKEN1');
      expect((patch.data as Map<String, dynamic>)['discount_value'], 25);
      expect(find.text('This promo code is already in use'), findsOneWidget);
      expect(find.text('Edit campaign'), findsOneWidget);
    },
  );
}
