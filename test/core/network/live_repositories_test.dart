import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/attendees/data/attendee_repository.dart';
import 'package:biletflow/features/scanner/data/ticket_repository.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';

import 'fake_http_adapter.dart';

/// The real (non-stub) request paths, against a fake HTTP layer.
void main() {
  group('TicketRepository', () {
    test(
      'posts the code to the check-in endpoint and parses the verdict',
      () async {
        final adapter = FakeHttpAdapter(
          (options) => FakeHttpAdapter.json(<String, Object?>{
            'outcome': 'alreadyUsed',
            'message': 'Already checked in.',
            'holder_name': 'Timur Bekov',
            'checked_in_at': '2026-11-10T19:42:00Z',
          }),
        );
        final repository = LiveTicketRepository(fakeDio(adapter));

        final result = await repository.verify(
          eventId: 'evt-001',
          code: 'TCK-1002',
        );

        expect(adapter.requests.single.method, 'POST');
        expect(adapter.requests.single.path, '/events/evt-001/check-in');
        expect(adapter.requests.single.data, <String, String>{
          'code': 'TCK-1002',
        });
        expect(result.outcome, ScanOutcome.alreadyUsed);
        expect(result.holderName, 'Timur Bekov');
        expect(result.checkedInAt, DateTime.utc(2026, 11, 10, 19, 42));
      },
    );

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

  group('AttendeeRepository', () {
    test('queries the attendees endpoint and parses the list', () async {
      final adapter = FakeHttpAdapter(
        (options) => FakeHttpAdapter.json(<Object?>[
          <String, Object?>{
            'ticket_code': 'TCK-1002',
            'name': 'Timur Bekov',
            'ticket_type': 'VIP',
            'checked_in': true,
          },
        ]),
      );
      final repository = AttendeeRepository(
        fakeDio(adapter),
        useStubData: false,
      );

      final attendees = await repository.search(
        eventId: 'evt-001',
        query: 'timur',
      );

      expect(adapter.requests.single.path, '/events/evt-001/attendees');
      expect(adapter.requests.single.queryParameters, <String, String>{
        'q': 'timur',
      });
      expect(attendees.single.name, 'Timur Bekov');
      expect(attendees.single.checkedIn, isTrue);
    });

    test('a timeout becomes an offline ApiException', () async {
      final adapter = FakeHttpAdapter(
        (options) => throw DioException.connectionTimeout(
          requestOptions: options,
          timeout: const Duration(seconds: 15),
        ),
      );
      final repository = AttendeeRepository(
        fakeDio(adapter),
        useStubData: false,
      );

      await expectLater(
        repository.search(eventId: 'evt-001', query: 'timur'),
        throwsA(
          isA<ApiException>().having((e) => e.isOffline, 'isOffline', isTrue),
        ),
      );
    });
  });
}
