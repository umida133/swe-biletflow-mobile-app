import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/check_in/data/door_repository.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';

import '../../core/network/fake_http_adapter.dart';

void main() {
  test(
    'manual check-in posts the ticket id and parses the admission',
    () async {
      final adapter = FakeHttpAdapter(
        (_) => FakeHttpAdapter.json({
          'result': 'valid',
          'message': 'Checked in',
          'ticket': {
            'ticket_id': 't1',
            'attendee_name': 'Aigerim',
            'ticket_type_name': 'VIP',
            'checked_in_at': '2026-11-26T10:00:00Z',
          },
        }),
      );
      final result = await LiveDoorRepository(fakeDio(adapter))
          .checkInByTicket('e1', 't1');

      final request = adapter.requests.single;
      expect(request.path, '/checkin/by-ticket');
      expect(request.data, {
        'event_id': 'e1',
        'ticket_id': 't1',
        'device_info': 'BiletFlow mobile',
      });
      expect(result.outcome, ScanOutcome.admitted);
      expect(result.holderName, 'Aigerim');
    },
  );

  test('manual check-in of a used ticket is a verdict, not an error', () async {
    final adapter = FakeHttpAdapter(
      (_) => FakeHttpAdapter.json({
        'error': {
          'code': 'already_checked_in',
          'message': 'Ticket already checked in',
          'details': {
            'result': 'already_checked_in',
            'ticket': {
              'ticket_id': 't1',
              'attendee_name': 'Aigerim',
              'ticket_type_name': 'VIP',
            },
          },
        },
      }, statusCode: 409),
    );
    final result = await LiveDoorRepository(fakeDio(adapter))
        .checkInByTicket('e1', 't1');
    expect(result.outcome, ScanOutcome.alreadyUsed);
  });

  test(
    'a closed check-in window is a failed result with a clear message',
    () async {
      final adapter = FakeHttpAdapter(
        (_) => FakeHttpAdapter.json({
          'error': {
            'code': 'check_in_closed',
            'message': 'Check-in is closed for this event',
          },
        }, statusCode: 409),
      );
      final result = await LiveDoorRepository(fakeDio(adapter))
          .checkInByTicket('e1', 't1');
      expect(result.outcome, ScanOutcome.failed);
      expect(result.message, 'Check-in is not open for this event.');
    },
  );

  test('a server error still throws', () async {
    final adapter = FakeHttpAdapter(
      (_) => FakeHttpAdapter.json({}, statusCode: 503),
    );
    await expectLater(
      LiveDoorRepository(fakeDio(adapter)).checkInByTicket('e1', 't1'),
      throwsA(isA<ApiException>()),
    );
  });

  test('the feed maps check-ins and undos with the staff name', () async {
    final adapter = FakeHttpAdapter(
      (_) => FakeHttpAdapter.json([
        {
          'ticket_id': 't1',
          'attendee_name': 'Aigerim',
          'actor_name': 'Door Staff',
          'at': '2026-11-26T10:05:00Z',
          'action': 'reverse',
        },
        {
          'ticket_id': 't1',
          'attendee_name': 'Aigerim',
          'actor_name': 'Door Staff',
          'at': '2026-11-26T10:00:00Z',
          'action': 'check_in',
        },
      ]),
    );
    final feed = await LiveDoorRepository(fakeDio(adapter)).feed('e1');
    expect(adapter.requests.single.path, '/events/e1/check-ins');
    expect(adapter.requests.single.queryParameters['limit'], 200);
    expect(feed.map((a) => a.reversed), [true, false]);
    expect(feed.first.actor, 'Door Staff');
    expect(feed.first.at, DateTime.utc(2026, 11, 26, 10, 5));
  });
}
