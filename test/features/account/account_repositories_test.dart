import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/account/data/notifications_repository.dart';
import 'package:biletflow/features/account/data/support_repository.dart';
import 'package:biletflow/features/account/domain/support_models.dart';

import '../../core/network/fake_http_adapter.dart';

const _case = {
  'id': 'c1',
  'opened_by_user_id': 'u1',
  'kind': 'attendee',
  'category': 'refund',
  'subject': 'S',
  'status': 'open',
  'created_at': '2026-11-25T12:25:53Z',
  'updated_at': '2026-11-25T12:25:53Z',
  'messages': <Object>[],
};

void main() {
  test('notifications list and mark read request shapes', () async {
    final adapter = FakeHttpAdapter(
      (o) => o.method == 'POST'
          ? FakeHttpAdapter.json({}, statusCode: 204)
          : FakeHttpAdapter.json({
              'items': <Object>[],
              'total': 0,
              'limit': 20,
              'offset': 0,
            }),
    );
    final repo = NotificationsRepository(fakeDio(adapter));
    await repo.list(offset: 20, unread: true);
    await repo.markRead('n1');
    expect(adapter.requests[0].path, '/me/notifications');
    expect(adapter.requests[0].queryParameters, {
      'limit': 20,
      'offset': 20,
      'unread': true,
    });
    expect(adapter.requests[1].method, 'POST');
    expect(adapter.requests[1].path, '/me/notifications/n1/read');
  });

  test('support repository sends the documented bodies', () async {
    final adapter = FakeHttpAdapter(
      (o) => FakeHttpAdapter.json(
        o.path.endsWith('/messages')
            ? {
                'id': 'm1',
                'sender_user_id': 'u1',
                'sender_name': 'A',
                'body': 'hi',
                'sent_at': '2026-11-25T12:25:53Z',
              }
            : _case,
      ),
    );
    final repo = SupportRepository(fakeDio(adapter));
    await repo.open(
      kind: 'organizer',
      category: SupportCategory.refund,
      subject: ' S ',
      message: 'M',
      orderId: 'o1',
    );
    await repo.post('c1', ' hi ');
    await repo.markResolved('c1');
    await repo.list(status: SupportStatus.open);
    expect(adapter.requests[0].data, {
      'kind': 'organizer',
      'category': 'refund',
      'subject': 'S',
      'message': 'M',
      'order_id': 'o1',
    });
    expect(adapter.requests[1].path, '/support/cases/c1/messages');
    expect(adapter.requests[1].data, {'body': 'hi'});
    expect(adapter.requests[2].method, 'PATCH');
    expect(adapter.requests[2].data, {'status': 'resolved'});
    expect(adapter.requests[3].queryParameters['case_status'], 'open');
  });
}
