import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/features/check_in/data/door_repository.dart';
import 'package:biletflow/features/events/data/event_repository.dart';
import 'package:biletflow/features/scanner/data/ticket_repository.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';

/// End-to-end door check against a real backend. Skipped unless run with
/// `--dart-define=LIVE_API=http://localhost:8000`.
const _base = String.fromEnvironment('LIVE_API');

Future<Dio> _login(String email) async {
  final dio = Dio(BaseOptions(baseUrl: '$_base/api/v1'));
  final tokens = await dio.postMap(
    '/auth/login',
    body: {'email': email, 'password': 'demo12345'},
  );
  dio.options.headers['Authorization'] = 'Bearer ${tokens['access_token']}';
  return dio;
}

void main() {
  setUpAll(() => HttpOverrides.global = null);

  test('order a free ticket, scan it, reject the repeat, undo', () async {
    final attendee = await _login('attendee@biletflow.kz');
    final door = await _login('eventadmin@biletflow.kz');

    // Door staff see their assigned events.
    final events = await LiveEventRepository(door).fetchAssignedEvents();
    expect(events, isNotEmpty);
    final event = events.first;
    expect(event.canCheckIn, isTrue);

    // An attendee gets a free ticket for that event.
    final types = await attendee.getList('/events/${event.id}/ticket-types');
    final free = types.firstWhere((t) => t['kind'] == 'free');
    final order = await attendee.postMap(
      '/orders',
      body: {
        'event_id': event.id,
        'items': [
          {'ticket_type_id': free['id'], 'quantity': 1},
        ],
        'attendees': [
          {'full_name': 'Live Test', 'email': 'attendee@biletflow.kz'},
        ],
      },
    );
    await attendee.postMap('/orders/${order['id']}/register-free');
    final tickets = await attendee.getMap('/me/tickets', query: {'limit': 100});
    final ticket = (tickets['items'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .firstWhere(
          (t) =>
              (t['event'] as Map)['id'] == event.id && t['status'] == 'valid',
        );
    final payload = ticket['qr_payload'] as String;

    final repo = LiveTicketRepository(door);
    final first = await repo.verify(eventId: event.id, code: payload);
    expect(first.outcome, ScanOutcome.admitted);
    expect(first.holderName, isNotEmpty);

    final again = await repo.verify(eventId: event.id, code: payload);
    expect(again.outcome, ScanOutcome.alreadyUsed);

    final bad = await repo.verify(eventId: event.id, code: 'T1.nope.nope');
    expect(bad.outcome, ScanOutcome.invalid);
    final promo = await repo.verify(
      eventId: event.id,
      code: 'https://biletflow.kz/c?c=C1.abc.def',
    );
    expect(promo.outcome, ScanOutcome.campaign);

    final doorRepo = LiveDoorRepository(door);
    final stats = await doorRepo.stats(event.id);
    expect(stats.checkedIn, greaterThanOrEqualTo(1));
    final attendees = await doorRepo.attendees(event.id);
    final mine = attendees.firstWhere((a) => a.id == first.ticketId);
    expect(mine.checkedIn, isTrue);

    await doorRepo.reverse(first.ticketId!);
    final after = await doorRepo.attendees(event.id);
    expect(after.firstWhere((a) => a.id == first.ticketId).checkedIn, isFalse);
  }, skip: _base.isEmpty ? 'set --dart-define=LIVE_API to run' : false);
}
