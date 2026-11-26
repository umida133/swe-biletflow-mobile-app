import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/features/organizer/domain/date_range_filter.dart';
import 'package:biletflow/features/organizer_ops/data/ops_repository.dart';
import 'package:biletflow/features/organizer_ops/domain/ops_models.dart';
import 'package:biletflow/features/organizer_ops/presentation/event_timeline_screen.dart';

import '../../core/network/fake_http_adapter.dart';
import '../organizer/live_fixtures.dart';

void main() {
  test('live timeline page parses', () {
    final page = Paged.fromJson(liveTimelineJson, TimelineEntry.fromJson);
    expect(page.total, 15);
    expect(page.items.first.actionType, 'order.paid');
    expect(page.items.first.actorName, 'Demo Attendee');
    expect(
      page.items.first.occurredAt,
      DateTime.utc(2026, 11, 25, 20, 57, 26, 627, 439),
    );
  });

  test('timeline sends action type, actor and date range', () async {
    final adapter = FakeHttpAdapter(
      (o) => FakeHttpAdapter.json(liveTimelineJson),
    );
    final repo = OrganizerOpsRepository(fakeDio(adapter));
    await repo.timeline('e1');
    expect(adapter.requests.last.queryParameters, {'limit': 30, 'offset': 0});

    await repo.timeline(
      'e1',
      offset: 30,
      actionType: 'ticket_type',
      actorId: 'u1',
      range: DateRangeFilter(from: DateTime.utc(2026, 11, 1)),
    );
    expect(adapter.requests.last.path, '/events/e1/timeline');
    expect(adapter.requests.last.queryParameters, {
      'limit': 30,
      'offset': 30,
      'action_type': 'ticket_type',
      'actor_id': 'u1',
      'date_from': '2026-11-01T00:00:00.000Z',
    });
  });

  testWidgets('module and date chips reload the timeline with filters', (
    tester,
  ) async {
    final adapter = FakeHttpAdapter((o) {
      if (o.path == '/events/e1') {
        return FakeHttpAdapter.json({
          'id': 'e1',
          'title': 'Almaty Jazz Night',
          'timezone': 'Asia/Almaty',
        });
      }
      return FakeHttpAdapter.json(liveTimelineJson);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          organizerOpsRepositoryProvider.overrideWithValue(
            OrganizerOpsRepository(fakeDio(adapter)),
          ),
        ],
        child: const MaterialApp(home: EventTimelineScreen(eventId: 'e1')),
      ),
    );
    await tester.pumpAndSettle();
    Map<String, dynamic> last() => adapter.requests
        .lastWhere((r) => r.path == '/events/e1/timeline')
        .queryParameters;
    expect(last().containsKey('action_type'), isFalse);
    expect(find.text('Free registration completed'), findsOneWidget);

    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    expect(last()['action_type'], 'order');

    await tester.tap(find.text('Last 7 days'));
    await tester.pumpAndSettle();
    expect(last()['action_type'], 'order');
    expect(last()['date_from'], isNotNull);
    expect(last()['offset'], 0);

    await tester.tap(find.text('All').first);
    await tester.pumpAndSettle();
    expect(last().containsKey('action_type'), isFalse);
    expect(last()['date_from'], isNotNull);
  });
}
