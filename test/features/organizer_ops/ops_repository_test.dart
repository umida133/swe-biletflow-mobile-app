import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/organizer_ops/data/ops_repository.dart';
import 'package:biletflow/features/organizer_ops/domain/ops_models.dart';

import '../../core/network/fake_http_adapter.dart';

void main() {
  late FakeHttpAdapter adapter;
  late OrganizerOpsRepository repo;
  ResponseBody Function(RequestOptions) handler = (_) =>
      FakeHttpAdapter.json({});

  setUp(() {
    handler = (_) => FakeHttpAdapter.json({});
    adapter = FakeHttpAdapter((o) => handler(o));
    repo = OrganizerOpsRepository(fakeDio(adapter));
  });

  test('orders sends the status filter as order_status', () async {
    handler = (_) => FakeHttpAdapter.json({
      'items': <Object>[],
      'total': 0,
      'limit': 20,
      'offset': 40,
    });
    await repo.orders('e1', status: 'paid', offset: 40);
    final r = adapter.requests.single;
    expect(r.path, '/events/e1/orders');
    expect(r.queryParameters, {
      'order_status': 'paid',
      'limit': 20,
      'offset': 40,
    });
  });

  test('refund posts the reason, free orders cancel registration', () async {
    await repo.refundOrder('o1', reason: 'Duplicate');
    expect(adapter.requests.last.path, '/orders/o1/refund');
    expect(adapter.requests.last.data, {'reason': 'Duplicate'});
    await repo.cancelRegistration('o2');
    expect(adapter.requests.last.path, '/orders/o2/cancel-registration');
  });

  test('attendees sends only the filters that are set', () async {
    handler = (_) => FakeHttpAdapter.json({
      'items': <Object>[],
      'total': 0,
      'limit': 30,
      'offset': 0,
    });
    await repo.attendees('e1', query: ' ai ', ticketStatus: 'valid');
    expect(adapter.requests.single.queryParameters, {
      'q': 'ai',
      'ticket_status': 'valid',
      'limit': 30,
      'offset': 0,
    });
  });

  test('attendeesCsv decodes the bytes as UTF-8', () async {
    handler = (_) => ResponseBody.fromBytes(
      utf8.encode('attendee_name\nАйгерім\n'),
      200,
      headers: {
        Headers.contentTypeHeader: ['text/csv; charset=utf-8'],
      },
    );
    expect(await repo.attendeesCsv('e1'), 'attendee_name\nАйгерім\n');
    expect(adapter.requests.single.path, '/events/e1/attendees.csv');
  });

  test('staff add/remove use the staff endpoints', () async {
    handler = (_) => FakeHttpAdapter.json({
      'user_id': 'u1',
      'full_name': 'Door Staff',
      'email': 'eventadmin@biletflow.kz',
      'role': 'event_admin',
      'assigned_at': '2026-11-25T12:16:51Z',
    }, statusCode: 201);
    await repo.addStaff('e1', ' eventadmin@biletflow.kz ');
    expect(adapter.requests.last.data, {
      'email': 'eventadmin@biletflow.kz',
      'role': 'event_admin',
    });
    handler = (_) => FakeHttpAdapter.json({}, statusCode: 204);
    await repo.removeStaff('e1', 'u1');
    expect(adapter.requests.last.method, 'DELETE');
    expect(adapter.requests.last.path, '/events/e1/staff/u1');
  });

  test('staff 404 surfaces as ApiException with status', () async {
    handler = (_) => FakeHttpAdapter.json({
      'error': {'code': 'user_not_found', 'message': 'No such user'},
    }, statusCode: 404);
    await expectLater(
      repo.addStaff('e1', 'x@y.kz'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
    );
  });

  test(
    'createCampaign omits unset fields; update sends editable fields',
    () async {
      handler = (_) => FakeHttpAdapter.json({
        'id': 'c1',
        'name': 'N',
        'discount_type': 'fixed',
        'discount_value': 50000,
        'status': 'active',
        'code': 'ABCD',
        'qr_link': '',
        'ticket_type_ids': <String>[],
      });
      await repo.createCampaign(
        'e1',
        const CampaignDraft(
          name: 'N',
          discountType: 'fixed',
          discountValue: 50000,
        ),
      );
      expect(adapter.requests.last.path, '/events/e1/campaigns');
      expect(adapter.requests.last.data, {
        'name': 'N',
        'discount_type': 'fixed',
        'discount_value': 50000,
        'ticket_type_ids': <String>[],
      });
      await repo.updateCampaign(
        'c1',
        CampaignDraft(
          name: 'N2',
          discountType: 'fixed',
          discountValue: 50000,
          endsAt: DateTime.utc(2026, 12, 1),
          maxRedemptions: 5,
        ),
      );
      expect(adapter.requests.last.method, 'PATCH');
      expect(
        (adapter.requests.last.data as Map<String, dynamic>)['ends_at'],
        '2026-12-01T00:00:00.000Z',
      );
      expect(
        (adapter.requests.last.data as Map<String, dynamic>)['starts_at'],
        isNull,
      );
      await repo.setCampaignEnabled('c1', enabled: false);
      expect(adapter.requests.last.path, '/campaigns/c1/disable');
    },
  );

  test('profile returns null on 404', () async {
    handler = (_) => FakeHttpAdapter.json({
      'error': {'code': 'not_found', 'message': 'No profile'},
    }, statusCode: 404);
    expect(await repo.profile(), isNull);
  });

  test('activate posts the simulated outcome', () async {
    handler = (_) => FakeHttpAdapter.json({
      'event_id': 'e1',
      'paid_sales_active': true,
      'fee_minor': 500000,
      'currency': 'KZT',
      'profile_complete': true,
      'verified': true,
      'payout_account_connected': true,
      'activation_payment': null,
    });
    final s = await repo.activatePaidSales('e1');
    expect(adapter.requests.single.path, '/events/e1/activate-paid-sales');
    expect(adapter.requests.single.data, {'simulate': 'success'});
    expect(s.paidSalesActive, isTrue);
  });

  test('payout account create and status update', () async {
    handler = (_) => FakeHttpAdapter.json({
      'id': 'p1',
      'provider_ref': 'sandbox_abc',
      'currency': 'KZT',
      'status': 'pending',
    });
    await repo.createPayoutAccount(' sandbox_abc ');
    expect(adapter.requests.last.data, {'provider_ref': 'sandbox_abc'});
    await repo.updatePayoutAccount('p1', 'connected');
    expect(adapter.requests.last.path, '/payout-accounts/p1');
    expect(adapter.requests.last.data, {'status': 'connected'});
  });
}
