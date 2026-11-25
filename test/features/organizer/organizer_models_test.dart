import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/organizer/domain/event_validation.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';
import 'package:biletflow/features/organizer/domain/ticket_type_validation.dart';
import 'package:biletflow/features/organizer/presentation/zone_time.dart';

const eventJson = <String, Object?>{
  'id': '706fc52e-f2ab-423c-b360-bede6e3fa21e',
  'organizer': {'id': 'o1', 'display_name': 'Aru Events'},
  'title': 'Almaty Jazz Night',
  'description': 'Demo event.',
  'category': 'music',
  'location_name': 'Kazakh National Philharmonic',
  'location_address': 'Kaldayakov St 35, Almaty',
  'starts_at': '2026-12-09T13:00:00Z',
  'ends_at': '2026-12-09T16:00:00Z',
  'timezone': 'Asia/Almaty',
  'visibility': 'public',
  'capacity': 300,
  'seating_mode': 'general_admission',
  'status': 'published',
  'lifecycle': 'upcoming',
  'paid_sales_active': true,
  'registration_opens_at': null,
  'registration_closes_at': null,
  'published_at': '2026-11-25T12:16:51Z',
  'cancelled_at': null,
  'is_suspended': false,
};

const ticketTypeJson = <String, Object?>{
  'id': '318c76e9',
  'event_id': 'e1',
  'name': 'Standard',
  'description': null,
  'kind': 'paid',
  'price_minor': 1000000,
  'currency': 'KZT',
  'quantity_total': 200,
  'quantity_available': 195,
  'max_per_order': 6,
  'sales_start_at': null,
  'sales_end_at': '2026-12-09T10:00:00Z',
  'is_hidden': false,
  'on_sale': true,
  'sellable': false,
  'quantity_sold': 4,
  'quantity_reserved': 1,
  'quantity_refunded': 0,
  'quantity_checked_in': 2,
};

void main() {
  test('OrganizerEvent parses the backend EventRead', () {
    final e = OrganizerEvent.fromJson(eventJson);
    expect(e.title, 'Almaty Jazz Night');
    expect(e.isPublished, isTrue);
    expect(e.capacity, 300);
    expect(e.startsAt, DateTime.utc(2026, 12, 9, 13));
    expect(e.organizerName, 'Aru Events');
    expect(e.isAssigned, isFalse);
  });

  test('OrganizerEventSummary and summary parse', () {
    final s = OrganizerEventSummary.fromJson({
      'id': 'x',
      'title': 'Tech',
      'category': 'tech',
      'location_name': null,
      'starts_at': '2026-12-19T13:00:00Z',
      'ends_at': '2026-12-19T17:00:00Z',
      'timezone': 'Asia/Almaty',
      'status': 'draft',
      'lifecycle': 'upcoming',
      'visibility': 'public',
      'min_price_minor': 0,
      'currency': 'KZT',
    });
    expect(s.status, 'draft');
    expect(s.minPriceMinor, 0);
    final sum = OrganizerSummary.fromJson({
      'events_total': 2,
      'events_upcoming': 2,
      'tickets_sold': 5,
      'revenue': {
        'currency': 'KZT',
        'gross_minor': 100,
        'discounts_minor': 0,
        'refunds_minor': 0,
        'net_minor': 100,
      },
    });
    expect(sum.ticketsSold, 5);
    expect(sum.revenue.netMinor, 100);
  });

  test('EventAnalytics parses nested blocks', () {
    final a = EventAnalytics.fromJson({
      'capacity': {
        'capacity': 300,
        'sold': 3,
        'reserved': 1,
        'remaining': 296,
        'sold_percent': 1.0,
      },
      'revenue': {'gross_minor': 500, 'net_minor': 400},
      'by_ticket_type': [
        {
          'ticket_type_id': 't1',
          'name': 'VIP',
          'sold': 3,
          'revenue_minor': 500,
          'refunded': 0,
          'checked_in': 1,
        },
      ],
      'attendance': {'issued': 3, 'checked_in': 1, 'checked_in_percent': 33.3},
    });
    expect(a.remaining, 296);
    expect(a.byTicketType.single.name, 'VIP');
    expect(a.revenue.netMinor, 400);
    expect(a.checkedIn, 1);
  });

  test('OrganizerTicketType parses organizer counters', () {
    final t = OrganizerTicketType.fromJson(ticketTypeJson);
    expect(t.isPaid, isTrue);
    expect(t.sold, 4);
    expect(t.reserved, 1);
    expect(t.sellable, isFalse);
    expect(t.salesEndAt, DateTime.utc(2026, 12, 9, 10));
  });

  group('zone time', () {
    test('wall clock converts to instants and back', () {
      final wall = DateTime.utc(2026, 12, 9, 18);
      final instant = wallToInstant(wall, 'Asia/Almaty');
      expect(instant, DateTime.utc(2026, 12, 9, 13));
      expect(instantToWall(instant, 'Asia/Almaty'), wall);
      expect(
        wallToInstant(wall, 'Europe/Moscow'),
        DateTime.utc(2026, 12, 9, 15),
      );
    });
  });

  group('validateEventForm', () {
    final now = DateTime.utc(2026, 11, 25);
    EventFormValues values({
      String title = 'Jazz',
      String? category = 'music',
      String venue = 'Hall',
      DateTime? starts,
      DateTime? ends,
      String capacity = '100',
      DateTime? opens,
      DateTime? closes,
    }) => EventFormValues(
      title: title,
      description: '',
      category: category,
      locationName: venue,
      locationAddress: '',
      startsAt: starts ?? DateTime.utc(2026, 12, 1, 18),
      endsAt: ends ?? DateTime.utc(2026, 12, 1, 20),
      timezone: 'Asia/Almaty',
      capacity: capacity,
      registrationOpensAt: opens,
      registrationClosesAt: closes,
    );

    test('accepts a valid form', () {
      expect(validateEventForm(values(), creating: true, now: now), isEmpty);
    });

    test('flags required and range errors', () {
      final errors = validateEventForm(
        values(title: ' ', category: null, venue: '', capacity: '0'),
        creating: true,
        now: now,
      );
      expect(
        errors.keys,
        containsAll(['title', 'category', 'locationName', 'capacity']),
      );
    });

    test('end must follow start; past start only blocks creation', () {
      final past = values(
        starts: DateTime.utc(2026, 1, 1, 10),
        ends: DateTime.utc(2026, 1, 1, 9),
      );
      expect(
        validateEventForm(past, creating: true, now: now).keys,
        containsAll(['startsAt', 'endsAt']),
      );
      expect(validateEventForm(past, creating: false, now: now).keys, [
        'endsAt',
      ]);
    });

    test('registration closes after it opens and before the event ends', () {
      final errors = validateEventForm(
        values(
          opens: DateTime.utc(2026, 12, 1, 10),
          closes: DateTime.utc(2026, 12, 1, 9),
        ),
        creating: true,
        now: now,
      );
      expect(errors['registrationClosesAt'], contains('after it opens'));
      final late = validateEventForm(
        values(closes: DateTime.utc(2026, 12, 1, 21)),
        creating: true,
        now: now,
      );
      expect(late['registrationClosesAt'], contains('before the event ends'));
    });
  });

  group('validateTicketTypeForm', () {
    TicketTypeFormValues v({
      String kind = 'free',
      String price = '',
      String quantity = '10',
      DateTime? start,
      DateTime? end,
    }) => TicketTypeFormValues(
      name: 'GA',
      kind: kind,
      price: price,
      quantity: quantity,
      maxPerOrder: '4',
      salesStart: start,
      salesEnd: end,
    );

    test('free needs no price, paid needs price > 0', () {
      expect(validateTicketTypeForm(v()), isEmpty);
      expect(validateTicketTypeForm(v(kind: 'paid')).keys, ['price']);
      expect(
        validateTicketTypeForm(v(kind: 'paid', price: '1 500,50')),
        isEmpty,
      );
      expect(priceMinor('paid', '1 500,50'), 150050);
      expect(priceMinor('free', '99'), 0);
    });

    test('quantity floor and sales window', () {
      expect(validateTicketTypeForm(v(quantity: '3'), minQuantity: 5).keys, [
        'quantity',
      ]);
      final t = DateTime.utc(2026, 12, 1);
      expect(validateTicketTypeForm(v(start: t, end: t)).keys, ['salesEnd']);
    });
  });
}
