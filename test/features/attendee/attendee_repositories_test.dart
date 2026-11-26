import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/attendee/domain/date_filter.dart';
import 'package:biletflow/features/attendee/presentation/widgets/calendar_buttons.dart';

import 'package:biletflow/features/attendee/data/catalog_repository.dart';
import 'package:biletflow/features/attendee/data/orders_repository.dart';
import 'package:biletflow/features/attendee/data/seating_repository.dart';
import 'package:biletflow/features/attendee/data/tickets_repository.dart';
import 'package:biletflow/features/attendee/domain/order_models.dart';

import '../../core/network/fake_http_adapter.dart';
import 'attendee_models_test.dart';

void main() {
  test('catalog sends date range and include_past as UTC instants', () async {
    final a = FakeHttpAdapter(
      (_) => FakeHttpAdapter.json({
        'items': <Object>[],
        'total': 0,
        'limit': 20,
        'offset': 0,
      }),
    );
    await CatalogRepository(fakeDio(a)).events(
      dateFrom: DateTime.utc(2026, 11, 26, 19),
      dateTo: DateTime.utc(2026, 11, 27, 19),
      includePast: true,
    );
    expect(a.requests.single.queryParameters, {
      'limit': 20,
      'offset': 0,
      'date_from': '2026-11-26T19:00:00.000Z',
      'date_to': '2026-11-27T19:00:00.000Z',
      'include_past': true,
    });
  });

  test('date filters follow the Asia/Almaty calendar (UTC+5)', () {
    // 2026-11-26 21:00Z is already Friday 27 Nov 02:00 in Almaty.
    final now = DateTime.utc(2026, 11, 26, 21);
    final today = dateRangeFor(DateFilter.today, now)!;
    expect(today.from, DateTime.utc(2026, 11, 26, 19));
    expect(today.to, DateTime.utc(2026, 11, 27, 19));
    final week = dateRangeFor(DateFilter.week, now)!;
    expect(week.from, DateTime.utc(2026, 11, 22, 19)); // Monday 23rd
    expect(week.to, DateTime.utc(2026, 11, 29, 19));
    final month = dateRangeFor(DateFilter.month, now)!;
    expect(month.from, DateTime.utc(2026, 10, 31, 19));
    expect(month.to, DateTime.utc(2026, 11, 30, 19));
    expect(dateRangeFor(DateFilter.any, now), isNull);
  });

  test('loopback calendar links are pointed at the configured server', () {
    const base = 'http://10.0.2.2:8000';
    expect(
      rewriteLoopbackUrl(
        'http://localhost:8000/api/v1/events/e/calendar.ics',
        base,
      ),
      'http://10.0.2.2:8000/api/v1/events/e/calendar.ics',
    );
    expect(
      rewriteLoopbackUrl(
        'http://127.0.0.1:9000/x?a=1',
        'https://api.example.kz',
      ),
      'https://api.example.kz/x?a=1',
    );
    // Already the right host, or a public host: untouched.
    expect(
      rewriteLoopbackUrl('http://localhost:8000/a', 'http://localhost:8000'),
      'http://localhost:8000/a',
    );
    expect(
      rewriteLoopbackUrl('https://calendar.google.com/render?x=1', base),
      'https://calendar.google.com/render?x=1',
    );
  });

  test('ticket pdf requests the pdf endpoint as bytes', () async {
    final a = FakeHttpAdapter((_) => FakeHttpAdapter.json({'x': 1}));
    try {
      await TicketsRepository(fakeDio(a)).pdf('t1');
    } on Object {
      // The fake adapter answers JSON; only the request matters here.
    }
    expect(a.requests.single.path, '/tickets/t1/pdf');
  });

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
