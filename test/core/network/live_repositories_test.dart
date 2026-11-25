import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/scanner/data/ticket_repository.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';

import 'fake_http_adapter.dart';

/// The real (non-stub) request paths, against a fake HTTP layer.
void main() {
  group('TicketRepository', () {
    test('posts the QR payload to /checkin and parses an admission', () async {
      final adapter = FakeHttpAdapter(
        (options) => FakeHttpAdapter.json(<String, Object?>{
          'result': 'valid',
          'message': 'Checked in',
          'ticket': <String, Object?>{
            'ticket_id': 'tid-1',
            'attendee_name': 'Aigerim Sadykova',
            'ticket_type_name': 'VIP',
            'section': 'A',
            'row_label': '3',
            'seat_number': '12',
            'checked_in_at': '2026-11-10T19:42:00Z',
          },
        }),
      );
      final repository = LiveTicketRepository(fakeDio(adapter));

      final result = await repository.verify(
        eventId: 'evt-1',
        code: 'T1.ABC.sig',
      );

      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.path, '/checkin');
      expect(adapter.requests.single.data, <String, String>{
        'event_id': 'evt-1',
        'qr_payload': 'T1.ABC.sig',
        'device_info': 'BiletFlow mobile',
      });
      expect(result.outcome, ScanOutcome.admitted);
      expect(result.holderName, 'Aigerim Sadykova');
      expect(result.seat, 'A / 3 / 12');
      expect(result.ticketId, 'tid-1');
    });

    test('a 409 rejection is a verdict, not an error', () async {
      final adapter = FakeHttpAdapter(
        (options) => FakeHttpAdapter.json(<String, Object?>{
          'error': <String, Object?>{
            'code': 'already_checked_in',
            'message': 'Ticket already checked in at 2026-11-10T19:42:00+00:00',
            'details': <String, Object?>{
              'result': 'already_checked_in',
              'ticket': <String, Object?>{
                'ticket_id': 'tid-1',
                'attendee_name': 'Timur Bekov',
                'ticket_type_name': 'General',
                'checked_in_at': '2026-11-10T19:42:00Z',
              },
            },
          },
        }, statusCode: 409),
      );
      final repository = LiveTicketRepository(fakeDio(adapter));

      final result = await repository.verify(eventId: 'e', code: 'x');

      expect(result.outcome, ScanOutcome.alreadyUsed);
      expect(result.holderName, 'Timur Bekov');
      expect(result.checkedInAt, DateTime.utc(2026, 11, 10, 19, 42));
    });

    test('unreadable and campaign codes map to their verdicts', () async {
      for (final (code, outcome) in [
        ('invalid_qr', ScanOutcome.invalid),
        ('campaign_qr_not_admission', ScanOutcome.campaign),
        ('wrong_event', ScanOutcome.wrongEvent),
      ]) {
        final adapter = FakeHttpAdapter(
          (options) => FakeHttpAdapter.json(<String, Object?>{
            'error': <String, Object?>{
              'code': code,
              'message': 'no',
              'details': <String, Object?>{'result': code, 'ticket': null},
            },
          }, statusCode: code == 'wrong_event' ? 409 : 422),
        );
        final result = await LiveTicketRepository(fakeDio(adapter))
            .verify(eventId: 'e', code: 'x');
        expect(result.outcome, outcome);
      }
    });

    test('a connection error becomes an offline ApiException', () async {
      final adapter = FakeHttpAdapter(
        (options) => throw DioException.connectionError(
          requestOptions: options,
          reason: 'no route to host',
        ),
      );
      final repository = LiveTicketRepository(fakeDio(adapter));

      await expectLater(
        repository.verify(eventId: 'evt-001', code: 'TCK-1002'),
        throwsA(
          isA<ApiException>().having((e) => e.isOffline, 'isOffline', isTrue),
        ),
      );
    });

    test('a server error is an ApiException but not offline', () async {
      final adapter = FakeHttpAdapter(
        (options) => FakeHttpAdapter.json(<String, Object?>{}, statusCode: 503),
      );
      final repository = LiveTicketRepository(fakeDio(adapter));

      await expectLater(
        repository.verify(eventId: 'evt-001', code: 'TCK-1002'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isOffline, 'isOffline', isFalse)
              .having((e) => e.statusCode, 'statusCode', 503),
        ),
      );
    });
  });
}
