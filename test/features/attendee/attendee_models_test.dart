// ignore_for_file: prefer_const_literals_to_create_immutables
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/attendee/domain/checkout_draft.dart';
import 'package:biletflow/features/attendee/domain/event_models.dart';
import 'package:biletflow/features/attendee/domain/order_models.dart';
import 'package:biletflow/features/attendee/domain/seat_models.dart';
import 'package:biletflow/features/attendee/domain/ticket_models.dart';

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
  'capacity': 300,
  'seating_mode': 'general_admission',
  'status': 'published',
  'lifecycle': 'upcoming',
  'paid_sales_active': false,
  'is_suspended': false,
  'registration_opens_at': null,
  'registration_closes_at': null,
  'calendar_links': {
    'ics': 'http://x/calendar.ics',
    'google': 'https://calendar.google.com/x',
    'outlook': 'https://outlook.live.com/x',
  },
};

const ticketTypeJson = <String, Object?>{
  'id': '318c76e9',
  'event_id': 'e',
  'name': 'Standard',
  'description': null,
  'kind': 'paid',
  'price_minor': 1000000,
  'currency': 'KZT',
  'quantity_total': 200,
  'quantity_available': 3,
  'max_per_order': 6,
  'sales_start_at': null,
  'sales_end_at': null,
  'is_hidden': false,
  'on_sale': true,
  'sellable': true,
};

const orderJson = <String, Object?>{
  'id': 'ba4c5bfa-f485-41f1-b580-e1156c198f88',
  'event_id': 'e',
  'event_title': 'Almaty Jazz Night',
  'buyer_user_id': 'u',
  'status': 'paid',
  'currency': 'KZT',
  'subtotal_minor': 0,
  'discount_minor': 0,
  'fees_minor': 0,
  'total_minor': 0,
  'promo_code': null,
  'reserved_until': null,
  'paid_at': '2026-11-25T12:28:54.549002Z',
  'created_at': '2026-11-25T12:28:54.532125Z',
  'items': [
    {
      'id': 'i1',
      'ticket_type_id': 't1',
      'ticket_type_name': 'Student (free)',
      'unit_price_minor': 0,
      'section': 'A',
      'row_label': '2',
      'seat_number': '5',
      'attendee_name': 'Demo Attendee',
      'attendee_email': 'attendee@biletflow.kz',
      'ticket_id': 'a1fe869d',
    },
  ],
};

const ticketJson = <String, Object?>{
  'id': 'a1fe869d',
  'ticket_code': 'ef5ThwK4qW6lWJUL',
  'qr_payload': 'T1.abc.sig',
  'status': 'valid',
  'issued_at': '2026-11-25T12:28:54.532125Z',
  'checked_in_at': null,
  'ticket_type_name': 'Student (free)',
  'attendee_name': 'Demo Attendee',
  'attendee_email': 'attendee@biletflow.kz',
  'section': null,
  'row_label': null,
  'seat_number': null,
  'order_id': 'ba4c5bfa',
  'event': {
    'id': 'e',
    'title': 'Almaty Jazz Night',
    'starts_at': '2026-12-09T13:00:00Z',
    'ends_at': '2026-12-09T16:00:00Z',
    'timezone': 'Asia/Almaty',
    'location_name': 'Kazakh National Philharmonic',
    'location_address': 'Kaldayakov St 35, Almaty',
  },
  'pdf_url': 'http://x/pdf',
};

void main() {
  test('EventDetail parses the public event', () {
    final e = EventDetail.fromJson(eventJson);
    expect(e.organizerName, 'Aru Events');
    expect(e.startsAt, DateTime.utc(2026, 12, 9, 13));
    expect(e.isOpenForSales, isTrue);
    expect(e.isAssignedSeating, isFalse);
    expect(e.calendarLinks.google, startsWith('https://calendar.google.com'));
    expect(
      e.locationLine,
      'Kazakh National Philharmonic, Kaldayakov St 35, Almaty',
    );
  });

  test('EventSummary reads min price and status', () {
    final s = EventSummary.fromJson({
      'id': 'x',
      'title': 'T',
      'category': 'music',
      'location_name': null,
      'starts_at': '2026-12-09T13:00:00Z',
      'ends_at': null,
      'timezone': 'Asia/Almaty',
      'status': 'cancelled',
      'lifecycle': 'cancelled',
      'min_price_minor': 0,
      'currency': 'KZT',
    });
    expect(s.minPriceMinor, 0);
    expect(s.isCancelled, isTrue);
  });

  test('TicketType caps purchasable quantity by stock and max per order', () {
    final t = TicketType.fromJson(ticketTypeJson);
    expect(t.isFree, isFalse);
    expect(t.purchasableMax, 3);
    final blocked = TicketType.fromJson({...ticketTypeJson, 'sellable': false});
    expect(blocked.purchasableMax, 0);
  });

  test('PromoQuote parses a rejection', () {
    final q = PromoQuote.fromJson({
      'valid': false,
      'error_code': 'promo_not_found',
      'message': 'Promo code not found',
      'subtotal_minor': 2000000,
      'discount_minor': 0,
      'total_minor': 2000000,
      'currency': 'KZT',
    });
    expect(q.valid, isFalse);
    expect(q.errorCode, 'promo_not_found');
  });

  test('Order and Ticket parse', () {
    final o = Order.fromJson(orderJson);
    expect(o.isPaid, isTrue);
    expect(o.isFree, isTrue);
    expect(o.number, 'BA4C5BFA');
    expect(o.items.single.seatLabel, 'A · 2 · 5');
    final t = Ticket.fromJson(ticketJson);
    expect(t.isValid, isTrue);
    expect(t.seatLabel((s) => s), isNull);
    expect(
      Ticket.fromJson({
        ...ticketJson,
        'section': 'B',
        'row_label': '3',
        'seat_number': '7',
      }).seatLabel((s) => s.toUpperCase()),
      'B, ROW 3, SEAT 7',
    );
    expect(t.event.timezone, 'Asia/Almaty');
    expect(
      Ticket.fromJson({...ticketJson, 'status': 'refunded'}).isWithdrawn,
      isTrue,
    );
  });

  test('instants without an offset are read as UTC', () {
    final o = Order.fromJson({
      ...orderJson,
      'created_at': '2026-11-25T12:00:00',
    });
    expect(o.createdAt, DateTime.utc(2026, 11, 25, 12));
  });

  test('SeatMap parses sections, rows and seats', () {
    final m = SeatMap.fromJson({
      'event_id': 'e',
      'venue_id': 'v',
      'venue_name': 'Hall',
      'sections': [
        {
          'id': 's',
          'name': 'Parterre',
          'rows': [
            {
              'id': 'r',
              'label': '1',
              'seats': [
                {
                  'id': 'a',
                  'seat_number': '1',
                  'price_category': 'vip',
                  'is_accessible': true,
                  'status': 'held',
                },
              ],
            },
          ],
        },
      ],
    });
    final seat = m.sections.single.rows.single.seats.single;
    expect(seat.isFree, isFalse);
    expect(seat.isAccessible, isTrue);
  });

  test('CheckoutDraft totals', () {
    const d = CheckoutDraft(
      eventId: 'e',
      eventTitle: 'T',
      lines: [
        DraftLine(
          ticketTypeId: 'a',
          name: 'A',
          quantity: 2,
          unitPriceMinor: 500,
        ),
      ],
      promoDiscountMinor: 100,
    );
    expect(d.ticketCount, 2);
    expect(d.estimatedTotalMinor, 900);
  });

  test('registration window is open-ended on unset bounds', () {
    final now = DateTime.utc(2026, 12, 1);
    final open = EventDetail.fromJson(eventJson);
    expect(open.isRegistrationOpen(now), isTrue);
    final later = EventDetail.fromJson({
      ...eventJson,
      'registration_opens_at': '2026-12-02T00:00:00Z',
    });
    expect(later.registrationNotOpenYet(now), isTrue);
    expect(later.isRegistrationOpen(now), isFalse);
    final closed = EventDetail.fromJson({
      ...eventJson,
      'registration_closes_at': '2026-11-30T00:00:00Z',
    });
    expect(closed.registrationClosed(now), isTrue);
  });

  test('a resumed draft groups the pending order lines', () {
    final draft = CheckoutDraft.resume(
      Order.fromJson({...orderJson, 'status': 'pending'}),
    );
    expect(draft.resumeOrder, isNotNull);
    expect(draft.lines.single.quantity, 1);
    expect(draft.eventId, 'e');
  });
}
