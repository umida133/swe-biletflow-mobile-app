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
    expect(n.caseId, 'c1');
    expect(n.isRead, isFalse);
    expect(n.markedRead(DateTime.utc(2026)).isRead, isTrue);
  });
}
