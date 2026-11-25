import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/organizer/data/organizer_events_repository.dart';
import 'package:biletflow/features/organizer/data/ticket_types_repository.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';

import '../../core/network/fake_http_adapter.dart';
import 'organizer_models_test.dart' show eventJson, ticketTypeJson;

void main() {
  test('myEvents sends the status filter and paging', () async {
    final adapter = FakeHttpAdapter(
      (o) => FakeHttpAdapter.json({
        'items': <Object>[],
        'total': 0,
        'limit': 20,
        'offset': 20,
      }),
    );
    final repo = OrganizerEventsRepository(fakeDio(adapter));
    await repo.myEvents(filter: const EventFilter(status: 'draft'), offset: 20);
    final r = adapter.requests.single;
    expect(r.path, '/organizers/me/events');
    expect(r.queryParameters, {
      'event_status': 'draft',
      'limit': 20,
      'offset': 20,
    });
  });

  test('hasProfile is false on 404 and rethrows other errors', () async {
    var status = 404;
    final adapter = FakeHttpAdapter(
      (o) => FakeHttpAdapter.json({
        'error': {'code': 'not_found', 'message': 'No profile'},
      }, statusCode: status),
    );
    final repo = OrganizerEventsRepository(fakeDio(adapter));
    expect(await repo.hasProfile(), isFalse);
    status = 500;
    expect(repo.hasProfile(), throwsA(isA<ApiException>()));
  });

  test('create posts UTC instants and snake_case fields', () async {
    final adapter = FakeHttpAdapter(
      (o) => FakeHttpAdapter.json(eventJson, statusCode: 201),
    );
    final repo = OrganizerEventsRepository(fakeDio(adapter));
    final saved = await repo.create(
      EventDraft(
        title: 'Jazz',
        description: null,
        category: 'music',
        locationName: 'Hall',
        locationAddress: null,
        startsAt: DateTime.utc(2026, 12, 9, 13),
        endsAt: DateTime.utc(2026, 12, 9, 16),
        timezone: 'Asia/Almaty',
        visibility: 'public',
        capacity: 300,
        seatingMode: 'general_admission',
      ),
    );
    final r = adapter.requests.single;
    expect(r.method, 'POST');
    expect(r.path, '/events');
    final body = r.data as Map<String, dynamic>;
    expect(body['starts_at'], '2026-12-09T13:00:00.000Z');
    expect(body['capacity'], 300);
    expect(body['seating_mode'], 'general_admission');
    expect(saved.id, eventJson['id']);
  });

  test('lifecycle endpoints hit the right paths', () async {
    final adapter = FakeHttpAdapter((o) => FakeHttpAdapter.json(eventJson));
    final repo = OrganizerEventsRepository(fakeDio(adapter));
    await repo.publish('e1');
    await repo.unpublish('e1');
    await repo.cancel('e1', reason: 'Weather');
    await repo.duplicate('e1');
    expect(adapter.requests.map((r) => '${r.method} ${r.path}'), [
      'POST /events/e1/publish',
      'POST /events/e1/unpublish',
      'POST /events/e1/cancel',
      'POST /events/e1/duplicate',
    ]);
    expect(adapter.requests[2].data, {'reason': 'Weather'});
  });

  test('publish surfaces the backend 409 reason', () async {
    final adapter = FakeHttpAdapter(
      (o) => FakeHttpAdapter.json({
        'error': {
          'code': 'no_ticket_types',
          'message': 'Add a ticket type before publishing',
        },
      }, statusCode: 409),
    );
    final repo = OrganizerEventsRepository(fakeDio(adapter));
    await expectLater(
      repo.publish('e1'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Add a ticket type before publishing',
        ),
      ),
    );
  });

  test('ticket type requests', () async {
    final adapter = FakeHttpAdapter(
      (o) => o.method == 'DELETE'
          ? FakeHttpAdapter.json(<String, Object?>{}, statusCode: 204)
          : o.method == 'GET'
          ? FakeHttpAdapter.json([ticketTypeJson])
          : FakeHttpAdapter.json(ticketTypeJson),
    );
    final repo = TicketTypesRepository(fakeDio(adapter));
    final list = await repo.list('e1');
    expect(list.single.name, 'Standard');
    final draft = TicketTypeDraft(
      name: 'VIP',
      description: null,
      kind: 'paid',
      priceMinor: 500000,
      quantityTotal: 10,
      maxPerOrder: 2,
      salesStartAt: null,
      salesEndAt: DateTime.utc(2026, 12, 1),
      isHidden: true,
    );
    await repo.create('e1', draft);
    await repo.update('t1', draft);
    await repo.setHidden('t1', hidden: true);
    await repo.setHidden('t1', hidden: false);
    await repo.delete('t1');
    expect(adapter.requests.map((r) => '${r.method} ${r.path}'), [
      'GET /events/e1/ticket-types',
      'POST /events/e1/ticket-types',
      'PATCH /ticket-types/t1',
      'POST /ticket-types/t1/hide',
      'POST /ticket-types/t1/unhide',
      'DELETE /ticket-types/t1',
    ]);
    final create = adapter.requests[1].data as Map<String, dynamic>;
    expect(create['kind'], 'paid');
    expect(create['price_minor'], 500000);
    expect(create['is_hidden'], isTrue);
    final patch = adapter.requests[2].data as Map<String, dynamic>;
    expect(patch.containsKey('kind'), isFalse);
    expect(patch['sales_end_at'], '2026-12-01T00:00:00.000Z');
  });
}
