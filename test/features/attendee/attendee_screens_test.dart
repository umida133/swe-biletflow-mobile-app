import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/attendee/data/catalog_repository.dart';
import 'package:biletflow/features/attendee/data/orders_repository.dart';
import 'package:biletflow/features/attendee/data/tickets_repository.dart';
import 'package:biletflow/features/attendee/domain/checkout_draft.dart';
import 'package:biletflow/features/attendee/presentation/checkout_screen.dart';
import 'package:biletflow/features/attendee/presentation/discover_screen.dart';
import 'package:biletflow/features/attendee/presentation/order_detail_screen.dart';
import 'package:biletflow/features/attendee/presentation/public_event_screen.dart';
import 'package:biletflow/features/attendee/presentation/ticket_detail_screen.dart';

import '../../core/network/fake_http_adapter.dart';
import '../../test_env.dart';
import 'attendee_models_test.dart';

Widget host(Widget child, List<Override> overrides) => ProviderScope(
  overrides: overrides,
  child: MaterialApp(home: child),
);

FakeHttpAdapter api(Map<String, Object> routes) => FakeHttpAdapter((o) {
  final body = routes[o.path];
  return body == null
      ? FakeHttpAdapter.json({
          'error': {'code': 'nf', 'message': 'nope'},
        }, statusCode: 404)
      : FakeHttpAdapter.json(body);
});

void main() {
  setUp(loadTestEnv);

  testWidgets('Discover lists events with price and date', (tester) async {
    final a = api({
      '/events': {
        'items': [
          {
            'id': 'e1',
            'title': 'Almaty Jazz Night',
            'category': 'music',
            'location_name': 'Philharmonic',
            'starts_at': '2026-12-09T13:00:00Z',
            'ends_at': null,
            'timezone': 'Asia/Almaty',
            'status': 'published',
            'lifecycle': 'upcoming',
            'min_price_minor': 0,
            'currency': 'KZT',
          },
        ],
        'total': 1,
        'limit': 20,
        'offset': 0,
      },
    });
    await tester.pumpWidget(
      host(const DiscoverScreen(), [
        catalogRepositoryProvider.overrideWithValue(
          CatalogRepository(fakeDio(a)),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Almaty Jazz Night'), findsOneWidget);
    expect(find.text('09.12.2026 · 18:00'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);
  });

  testWidgets('event page explains why a paid ticket is not sellable', (
    tester,
  ) async {
    final a = api({
      '/events/e1': eventJson,
      '/events/e1/ticket-types': [
        {...ticketTypeJson, 'sellable': false},
      ],
    });
    await tester.pumpWidget(
      host(const PublicEventScreen(eventId: 'e1'), [
        catalogRepositoryProvider.overrideWithValue(
          CatalogRepository(fakeDio(a)),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Almaty Jazz Night'), findsOneWidget);
    expect(
      find.textContaining('Paid tickets are not on sale yet'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.add), findsNothing);
  });

  test('promo errors map to friendly text', () {
    expect(
      promoErrorText('promo_expired', 'x'),
      'This promo code has expired.',
    );
    expect(promoErrorText(null, 'Server says no'), 'Server says no');
  });

  testWidgets('checkout without a draft offers a way back', (tester) async {
    await tester.pumpWidget(
      host(const CheckoutScreen(eventId: 'e1'), const []),
    );
    expect(find.text('Nothing to check out'), findsOneWidget);
    expect(find.text('Back to the event'), findsOneWidget);
  });

  testWidgets('ticket detail draws the QR locally', (tester) async {
    final a = api({'/tickets/a1fe869d': ticketJson, '/events/e': eventJson});
    await tester.pumpWidget(
      host(const TicketDetailScreen(ticketId: 'a1fe869d'), [
        ticketsRepositoryProvider.overrideWithValue(
          TicketsRepository(fakeDio(a)),
        ),
        catalogRepositoryProvider.overrideWithValue(
          CatalogRepository(fakeDio(a)),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.textContaining('ef5ThwK4qW6lWJUL'), findsOneWidget);
    expect(find.textContaining('…'), findsOneWidget);
  });

  for (final (status, expected) in [('valid', true), ('cancelled', false)]) {
    testWidgets('ticket PDF button for a $status ticket', (tester) async {
      final a = api({
        '/tickets/a1fe869d': {...ticketJson, 'status': status},
        '/events/e': eventJson,
      });
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        host(const TicketDetailScreen(ticketId: 'a1fe869d'), [
          ticketsRepositoryProvider.overrideWithValue(
            TicketsRepository(fakeDio(a)),
          ),
          catalogRepositoryProvider.overrideWithValue(
            CatalogRepository(fakeDio(a)),
          ),
        ]),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Download PDF'),
        expected ? findsOneWidget : findsNothing,
      );
      expect(find.text('Print'), expected ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('order detail offers cancelling a free registration', (
    tester,
  ) async {
    final a = api({'/orders/o1': orderJson});
    await tester.pumpWidget(
      host(const OrderDetailScreen(orderId: 'o1'), [
        ordersRepositoryProvider.overrideWithValue(
          OrdersRepository(fakeDio(a)),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cancel registration'), findsOneWidget);
    expect(find.text('Request a refund'), findsNothing);
  });

  testWidgets('pending order offers Pay now', (tester) async {
    final a = api({
      '/orders/o1': {...orderJson, 'status': 'pending', 'total_minor': 5000},
    });
    await tester.pumpWidget(
      host(const OrderDetailScreen(orderId: 'o1'), [
        ordersRepositoryProvider.overrideWithValue(
          OrdersRepository(fakeDio(a)),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pay now'), findsOneWidget);
  });

  testWidgets('free paid order reads as a registration', (tester) async {
    final a = api({'/orders/o1': orderJson});
    await tester.pumpWidget(
      host(const OrderDetailScreen(orderId: 'o1'), [
        ordersRepositoryProvider.overrideWithValue(
          OrdersRepository(fakeDio(a)),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Registered'), findsOneWidget);
    expect(find.text('Registered on'), findsOneWidget);
    expect(find.text('Paid'), findsNothing);
  });

  testWidgets('event page shows a banner before registration opens', (
    tester,
  ) async {
    final a = api({
      '/events/e1': {
        ...eventJson,
        'registration_opens_at': '2099-01-01T00:00:00Z',
      },
      '/events/e1/ticket-types': [ticketTypeJson],
    });
    await tester.pumpWidget(
      host(const PublicEventScreen(eventId: 'e1'), [
        catalogRepositoryProvider.overrideWithValue(
          CatalogRepository(fakeDio(a)),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Registration opens'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsNothing);
  });

  testWidgets('a 422 puts the message on the attendee email field', (
    tester,
  ) async {
    final a = FakeHttpAdapter(
      (o) => FakeHttpAdapter.json({
        'error': {
          'code': 'validation_error',
          'message': 'Request validation failed',
          'details': [
            {
              'loc': ['body', 'attendees', 0, 'email'],
              'msg': 'value is not a valid email address',
            },
          ],
        },
      }, statusCode: 422),
    );
    await tester.pumpWidget(
      host(
        const CheckoutScreen(
          eventId: 'e1',
          draft: CheckoutDraft(
            eventId: 'e1',
            eventTitle: 'Jazz',
            lines: [
              DraftLine(
                ticketTypeId: 't1',
                name: 'GA',
                quantity: 1,
                unitPriceMinor: 1000,
              ),
            ],
          ),
        ),
        [
          ordersRepositoryProvider.overrideWithValue(
            OrdersRepository(fakeDio(a)),
          ),
        ],
      ),
    );
    await tester.enterText(find.byType(TextFormField).at(0), 'Ann');
    await tester.enterText(find.byType(TextFormField).at(1), 'ann@x.test');
    await tester.tap(find.text('Reserve tickets'));
    await tester.pumpAndSettle();
    expect(find.text('value is not a valid email address'), findsOneWidget);
  });

  test('checkout error codes map to friendly text', () {
    expect(
      checkoutErrorText(const ApiException('x', code: 'sold_out')),
      'Not enough tickets are left. Choose fewer tickets.',
    );
    expect(
      checkoutErrorText(const ApiException('x', code: 'promo_exhausted')),
      'This promo code has reached its usage limit.',
    );
    expect(checkoutErrorText(const ApiException('plain')), 'plain');
  });
}
