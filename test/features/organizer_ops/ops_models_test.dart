import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/organizer_ops/domain/ops_models.dart';

void main() {
  test('Campaign parses the live payload', () {
    final c = Campaign.fromJson(<String, dynamic>{
      'id': 'b4ff3807-3de2-464c-ac21-de89ff6ad6c2',
      'event_id': '706fc52e-f2ab-423c-b360-bede6e3fa21e',
      'name': 'Launch -10%',
      'discount_type': 'percent',
      'discount_value': 10,
      'starts_at': null,
      'ends_at': null,
      'max_redemptions': 100,
      'redemption_count': 0,
      'remaining': 100,
      'status': 'active',
      'ticket_type_ids': ['318c76e9-8c7d-4848-865e-a5e1a53797bd'],
      'code': 'DEMO10',
      'qr_link': 'http://localhost:3000/events/x?c=demo-campaign-token',
      'created_at': '2026-11-25T12:16:51.713122Z',
    });
    expect(c.code, 'DEMO10');
    expect(c.isPercent, isTrue);
    expect(c.isActive, isTrue);
    expect(c.startsAt, isNull);
    expect(c.ticketTypeIds, hasLength(1));
    expect(c.remaining, 100);
  });

  test('StaffMember and ActivationStatus parse', () {
    final s = StaffMember.fromJson(<String, dynamic>{
      'user_id': '5255e821-125c-448c-8fd3-9b648c092e11',
      'full_name': 'Door Staff',
      'email': 'eventadmin@biletflow.kz',
      'role': 'event_admin',
      'assigned_at': '2026-11-25T12:16:51.713122Z',
    });
    expect(s.email, 'eventadmin@biletflow.kz');
    expect(s.assignedAt, isNotNull);

    final a = ActivationStatus.fromJson(<String, dynamic>{
      'event_id': 'e',
      'paid_sales_active': false,
      'fee_minor': 500000,
      'currency': 'KZT',
      'profile_complete': true,
      'verified': false,
      'payout_account_connected': true,
      'activation_payment': {
        'status': 'failed',
        'amount_minor': 500000,
        'currency': 'KZT',
        'is_simulated': true,
        'failure_reason': 'Card declined',
      },
    });
    expect(a.checklist.ready, isFalse);
    expect(a.payment!.status, 'failed');
    expect(a.payment!.isSimulated, isTrue);
  });

  test('EventOrder derives number, buyer and refundability', () {
    final o = EventOrder.fromJson(<String, dynamic>{
      'id': 'a1b2c3d4-0000-0000-0000-000000000000',
      'event_id': 'e',
      'event_title': 'Jazz',
      'buyer_user_id': 'u',
      'status': 'paid',
      'currency': 'KZT',
      'subtotal_minor': 1000000,
      'discount_minor': 100000,
      'fees_minor': 0,
      'total_minor': 900000,
      'promo_code': 'DEMO10',
      'paid_at': '2026-11-25T12:00:00Z',
      'created_at': '2026-11-25T11:59:00Z',
      'items': [
        {
          'id': 'i',
          'ticket_type_id': 't',
          'ticket_type_name': 'Standard',
          'unit_price_minor': 1000000,
          'section': 'A',
          'row_label': '3',
          'seat_number': '7',
          'attendee_name': 'Aigerim',
          'attendee_email': 'a@x.kz',
          'ticket_id': 'tk',
        },
      ],
    });
    expect(o.number, '#A1B2C3D4');
    expect(o.buyerLabel, 'Aigerim');
    expect(o.refundable, isTrue);
    expect(o.isFree, isFalse);
    expect(o.items.single.seatLabel((s) => s), 'Sec A · Row 3 · Seat 7');
  });

  test('AttendeeRow, TimelineEntry and profile parse', () {
    final a = AttendeeRow.fromJson(<String, dynamic>{
      'ticket_id': 't',
      'ticket_code': 'BF-ABC123',
      'attendee_name': 'Aigerim',
      'attendee_email': 'a@x.kz',
      'ticket_type_name': 'Standard',
      'ticket_status': 'checked_in',
      'order_id': 'o',
      'section': null,
      'row_label': null,
      'seat_number': null,
      'checked_in_at': '2026-12-09T13:05:00Z',
    });
    expect(a.status, 'checked_in');
    expect(a.seatLabel((s) => s), isNull);
    expect(a.checkedInAt, DateTime.utc(2026, 12, 9, 13, 5));

    final t = TimelineEntry.fromJson(<String, dynamic>{
      'id': 'x',
      'occurred_at': '2026-11-25T12:00:00Z',
      'action_type': 'order.paid',
      'entity_type': 'order',
      'entity_id': 'o',
      'description': 'Order paid',
      'actor_id': null,
      'actor_name': null,
      'metadata': <String, dynamic>{},
    });
    expect(t.actorName, isNull);

    final p = OrganizerProfile.fromJson(<String, dynamic>{
      'id': 'p',
      'user_id': 'u',
      'display_name': 'Aru Events',
      'contact_email': 'organizer@biletflow.kz',
      'contact_phone': '+77010000000',
      'verification_status': 'verified',
      'created_at': '2026-11-25T12:16:51.713122Z',
    });
    expect(p.isVerified, isTrue);
  });
}
