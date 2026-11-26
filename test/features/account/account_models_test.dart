import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/account/domain/app_notification.dart';
import 'package:biletflow/features/account/domain/support_models.dart';

void main() {
  test('SupportCase.fromJson parses a live detail response', () {
    final c = SupportCase.fromJson(const {
      'id': 'b23e3069-40dc-4c49-b70a-e65401907a0e',
      'opened_by_user_id': 'cdf714b2-fa1f-4199-8139-46d2f2c945ff',
      'kind': 'attendee',
      'category': 'account',
      'subject': 'Fixture case',
      'status': 'waiting_customer',
      'event_id': null,
      'order_id': null,
      'ticket_id': null,
      'assigned_to_user_id': null,
      'created_at': '2026-11-25T12:25:53.164664Z',
      'updated_at': '2026-11-25T12:25:53.164664Z',
      'resolved_at': null,
      'messages': [
        {
          'id': '23d6d6af-031d-40e7-8db5-574accd0a483',
          'sender_user_id': 'cdf714b2-fa1f-4199-8139-46d2f2c945ff',
          'sender_name': 'Demo Attendee',
          'body': 'Hello',
          'sent_at': '2026-11-25T12:25:53.169061Z',
        },
      ],
    });
    expect(c.category, SupportCategory.account);
    expect(c.status, SupportStatus.waitingCustomer);
    expect(c.isResolved, isFalse);
    expect(c.messages.single.senderName, 'Demo Attendee');
    expect(c.copyWith(status: SupportStatus.resolved).isResolved, isTrue);
  });

  test('unknown enum values fall back instead of throwing', () {
    expect(SupportStatus.parse('???'), SupportStatus.open);
    expect(SupportCategory.parse(null), SupportCategory.technical);
  });

  AppNotification notification(Map<String, Object?> payload) =>
      AppNotification.fromJson({
        'id': 'n1',
        'type': 't',
        'payload': payload,
        'read_at': null,
        'created_at': '2026-11-25T12:00:00Z',
      });

  test('a notification opens the page of its app_link', () {
    for (final (link, route) in const [
      ('biletflow://app/orders/o-1', '/home/orders/o-1'),
      ('biletflow://app/events/e1', '/home/events/e1'),
      ('biletflow://app/events/e1?c=tok', '/home/events/e1?c=tok'),
      ('biletflow://app/support/s1', '/home/support/s1'),
      ('biletflow://app/tickets/t1', '/home/tickets/t1'),
      ('biletflow://app/me/orders', '/home/orders'),
    ]) {
      expect(notification({'app_link': link}).route, route, reason: link);
    }
  });

  test('unknown or malformed app_link paths are ignored', () {
    for (final link in const <Object?>[
      null,
      '',
      'biletflow://app/',
      'biletflow://app/admin/users',
      'biletflow://app/support/new',
      'biletflow://app/orders/a%2Fb',
      'biletflow://app/orders/%FF',
      'biletflow://app/orders/o1/extra',
      'https://app/orders/o1',
      'biletflow://other/orders/o1',
      '::::',
    ]) {
      expect(notification({'app_link': link}).route, isNull, reason: '$link');
    }
  });

  test('without a usable app_link the case or order id is used', () {
    expect(
      notification({
        'app_link': 'biletflow://app/',
        'case_id': 'c1',
        'order_id': 'o1',
      }).route,
      '/home/support/c1',
    );
    expect(notification({'order_id': 'o1'}).route, '/home/orders/o1');
    expect(notification({'event_id': 'e1'}).route, isNull);
  });

  test('SupportCase keeps requester and event title', () {
    final c = SupportCase.fromJson(const {
      'id': 'c1',
      'opened_by_user_id': 'u2',
      'requester_name': 'Demo Attendee',
      'requester_email': 'attendee@biletflow.kz',
      'event_title': 'Jazz',
      'created_at': '2026-11-25T12:00:00Z',
      'updated_at': '2026-11-25T12:00:00Z',
    });
    final copy = c.copyWith(status: SupportStatus.resolved);
    expect(copy.requesterLine, 'Demo Attendee · attendee@biletflow.kz');
    expect(copy.eventTitle, 'Jazz');
  });

  test('AppNotification exposes title, preview and case id', () {
    final n = AppNotification.fromJson(const {
      'id': 'n1',
      'type': 'support_reply',
      'channel': 'in_app',
      'payload': {
        'subject': 'New reply',
        'preview': 'We fixed it',
        'case_id': 'c1',
        'link': null,
      },
      'read_at': null,
      'sent_at': null,
      'created_at': '2026-11-25T12:00:00Z',
    });
    expect(n.title, 'New reply');
    expect(n.body, 'We fixed it');
    expect(n.route, '/home/support/c1');
    expect(n.isRead, isFalse);
    expect(n.markedRead(DateTime.utc(2026)).isRead, isTrue);
  });
}
