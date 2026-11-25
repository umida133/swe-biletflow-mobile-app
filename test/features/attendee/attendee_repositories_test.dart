import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/attendee/data/catalog_repository.dart';
import 'package:biletflow/features/attendee/data/orders_repository.dart';
import 'package:biletflow/features/attendee/data/seating_repository.dart';
import 'package:biletflow/features/attendee/data/tickets_repository.dart';
import 'package:biletflow/features/attendee/domain/order_models.dart';

import '../../core/network/fake_http_adapter.dart';
import 'attendee_models_test.dart';

void main() {
  test('catalog sends q, category and paging', () async {
    final a = FakeHttpAdapter(
      (_) => FakeHttpAdapter.json({
        'items': <Object>[],
        'total': 0,
        'limit': 20,
        'offset': 0,
      }),
    );
    await CatalogRepository(fakeDio(a))
        .events(query: ' jazz ', category: 'music', offset: 20);
    final r = a.requests.single;
    expect(r.path, '/events');
    expect(r.queryParameters, {
      'limit': 20,
      'offset': 20,
      'q': 'jazz',
      'category': 'music',
    });
  });

  test('promo validation posts event, code and lines', () async {
    final a = FakeHttpAdapter(
      (_) => FakeHttpAdapter.json({
        'valid': true,
        'subtotal_minor': 100,
        'discount_minor': 10,
        'total_minor': 90,
        'currency': 'KZT',
      }),
    );
    final q = await CatalogRepository(fakeDio(a))
        .validatePromo(eventId: 'e', code: 'DEMO10', quantities: {'t1': 2});
    expect(q.totalMinor, 90);
    expect(a.requests.single.data, {
      'event_id': 'e',
      'code': 'DEMO10',
      'items': [
        {'ticket_type_id': 't1', 'quantity': 2},
      ],
    });
  });

  test('order creation body leaves out empty optional fields', () async {
    final a = FakeHttpAdapter(
      (_) => FakeHttpAdapter.json(orderJson, statusCode: 201),
    );
    await OrdersRepository(fakeDio(a)).create(
      eventId: 'e',
      quantities: {'t1': 1},
      attendees: const [AttendeeInput(fullName: 'A B', email: 'a@b.kz')],
    );
    final r = a.requests.single;
    expect(r.path, '/orders');
    expect(r.data, {
      'event_id': 'e',
      'items': [
        {'ticket_type_id': 't1', 'quantity': 1},
      ],
      'attendees': [
        {'full_name': 'A B', 'email': 'a@b.kz'},
      ],
    });
  });

  test('pay sends the simulation choice', () async {
    final a = FakeHttpAdapter(
      (_) => FakeHttpAdapter.json({
        'status': 'failed',
        'failure_reason': 'declined',
        'is_simulated': true,
      }),
    );
    final result = await OrdersRepository(fakeDio(a)).pay('o1', succeed: false);
    expect(a.requests.single.path, '/orders/o1/pay');
    expect(a.requests.single.data, {'simulate': 'fail'});
    expect(result.succeeded, isFalse);
  });

  test('tickets list filters upcoming only when asked', () async {
    final a = FakeHttpAdapter(
      (_) => FakeHttpAdapter.json({
        'items': [ticketJson],
        'total': 1,
        'limit': 20,
        'offset': 0,
      }),
    );
    final page = await TicketsRepository(fakeDio(a)).mine(upcomingOnly: true);
    expect(page.items.single.ticketCode, 'ef5ThwK4qW6lWJUL');
    expect(a.requests.single.queryParameters['upcoming'], true);
  });

  test('seat holds keep the requested order', () async {
    final a = FakeHttpAdapter(
      (_) => FakeHttpAdapter.json([
        {'id': 'h2', 'seat_id': 's2', 'expires_at': '2026-12-01T10:10:00Z'},
        {'id': 'h1', 'seat_id': 's1', 'expires_at': '2026-12-01T10:10:00Z'},
      ], statusCode: 201),
    );
    final holds = await SeatingRepository(fakeDio(a)).hold('e', ['s1', 's2']);
    expect([for (final h in holds) h.id], ['h1', 'h2']);
    expect(a.requests.single.data, {
      'seat_ids': ['s1', 's2'],
    });
  });
}
