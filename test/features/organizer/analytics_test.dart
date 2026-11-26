import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/organizer/data/organizer_events_repository.dart';
import 'package:biletflow/features/organizer/data/ticket_types_repository.dart';
import 'package:biletflow/features/organizer/domain/analytics_query.dart';
import 'package:biletflow/features/organizer/domain/date_range_filter.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';
import 'package:biletflow/features/organizer/presentation/analytics_filter_bar.dart';
import 'package:biletflow/features/organizer/presentation/analytics_panel.dart';
import 'package:biletflow/features/organizer/presentation/organizer_event_screen.dart';

import '../../core/network/fake_http_adapter.dart';
import 'live_fixtures.dart';
import 'organizer_models_test.dart' show eventJson, ticketTypeJson;

const _zone = 'Asia/Almaty';

void main() {
  group('EventAnalytics.fromJson (live response)', () {
    final a = EventAnalytics.fromJson(liveAnalyticsJson);

    test('capacity, revenue and attendance blocks', () {
      expect(a.capacity, 300);
      expect(a.sold, 3);
      expect(a.remaining, 297);
      expect(a.soldPercent, 1.0);
      expect(a.revenue.isSimulated, isTrue);
      expect(a.revenue.netMinor, 0);
      expect(a.issued, 3);
      expect(a.noShowPercent, isNull);
    });

    test('sales over time keeps the instant of the zoned bucket start', () {
      final p = a.salesOverTime.single;
      expect(p.tickets, 6);
      expect(p.bucketStart, DateTime.utc(2026, 11, 25, 20));
    });

    test('breakdowns', () {
      expect(a.byTicketType.map((t) => t.name), [
        'Standard',
        'VIP',
        'Student (free)',
      ]);
      expect(a.byTicketType.last.sold, 3);
      expect(a.byCampaign, hasLength(4));
      expect(a.byCampaign.first.code, 'DEMO10');
      expect(a.byCampaign.first.redemptions, 0);
    });

    test('missing optional blocks parse as empty', () {
      final empty = EventAnalytics.fromJson(const <String, dynamic>{});
      expect(empty.salesOverTime, isEmpty);
      expect(empty.byCampaign, isEmpty);
      expect(empty.revenue.isSimulated, isTrue);
    });
  });

  group('DateRangeFilter', () {
    // 2026-11-26 10:00 in Almaty (UTC+5).
    final now = DateTime.utc(2026, 11, 26, 5);

    test('last 7 days starts at local midnight six days back', () {
      final r = DateRangeFilter.lastDays(
        RangePreset.last7,
        timezone: _zone,
        now: now,
      );
      expect(r.from, DateTime.utc(2026, 11, 19, 19));
      expect(r.to, isNull);
      expect(r.queryParams, {
        'date_from': '2026-11-19T19:00:00.000Z',
        'date_to': null,
      });
    });

    test('last 30 days crosses the month boundary', () {
      final r = DateRangeFilter.lastDays(
        RangePreset.last30,
        timezone: _zone,
        now: now,
      );
      expect(r.from, DateTime.utc(2026, 10, 27, 19));
    });

    test('custom range covers the whole last day in the event zone', () {
      final r = DateRangeFilter.custom(
        startDay: DateTime(2026, 11, 1),
        endDay: DateTime(2026, 11, 30),
        timezone: _zone,
      );
      expect(r.from, DateTime.utc(2026, 10, 31, 19));
      expect(r.to, DateTime.utc(2026, 11, 30, 18, 59, 59));
      expect(r.preset, RangePreset.custom);
    });

    test('value equality', () {
      expect(const DateRangeFilter(), const DateRangeFilter());
      expect(
        DateRangeFilter.lastDays(RangePreset.last7, timezone: _zone, now: now),
        DateRangeFilter.lastDays(RangePreset.last7, timezone: _zone, now: now),
      );
    });
  });

  group('AnalyticsQuery', () {
    test('defaults send only the bucket', () {
      expect(const AnalyticsQuery().queryParams, {
        'date_from': null,
        'date_to': null,
        'ticket_type_id': null,
        'bucket': 'day',
      });
    });

    test('copies keep the other filters and compare by value', () {
      final q = const AnalyticsQuery()
          .withTicketType('t1')
          .withBucket(SalesBucket.hour);
      expect(q.ticketTypeId, 't1');
      expect(q.bucket, SalesBucket.hour);
      expect(q.withRange(const DateRangeFilter()), q);
      expect(q.withTicketType(null), isNot(q));
      expect(q.hashCode, q.withBucket(SalesBucket.hour).hashCode);
    });

    test('repository sends date range, ticket type and bucket', () async {
      final adapter = FakeHttpAdapter(
        (o) => FakeHttpAdapter.json(liveAnalyticsJson),
      );
      final repo = OrganizerEventsRepository(fakeDio(adapter));
      final query = const AnalyticsQuery(bucket: SalesBucket.hour)
          .withTicketType('t1')
          .withRange(
            DateRangeFilter.custom(
              startDay: DateTime(2026, 11, 26),
              endDay: DateTime(2026, 11, 26),
              timezone: _zone,
            ),
          );
      final a = await repo.analytics('e1', query: query);
      expect(a.sold, 3);
      final r = adapter.requests.single;
      expect(r.path, '/events/e1/analytics');
      expect(r.queryParameters, {
        'date_from': '2026-11-25T19:00:00.000Z',
        'date_to': '2026-11-26T18:59:59.000Z',
        'ticket_type_id': 't1',
        'bucket': 'hour',
      });
    });
  });

  group('widgets', () {
    setUp(() {
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      binding.platformDispatcher.views.first
        ..physicalSize = const Size(800, 4000)
        ..devicePixelRatio = 1;
      addTearDown(() {
        binding.platformDispatcher.views.first.resetPhysicalSize();
        binding.platformDispatcher.views.first.resetDevicePixelRatio();
      });
    });

    final types = [
      OrganizerTicketType.fromJson(ticketTypeJson),
      OrganizerTicketType.fromJson({
        ...ticketTypeJson,
        'id': 'vip',
        'name': 'VIP',
      }),
    ];

    testWidgets('filter bar reports range, ticket type and clears them', (
      tester,
    ) async {
      var query = const AnalyticsQuery();
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return AnalyticsFilterBar(
                  query: query,
                  timezone: _zone,
                  ticketTypes: types,
                  onChanged: (q) => update(() => query = q),
                );
              },
            ),
          ),
        ),
      );
      expect(find.text('All time'), findsOneWidget);
      expect(find.text('Custom range'), findsOneWidget);

      await tester.tap(find.text('Last 7 days'));
      await tester.pump();
      expect(query.range.preset, RangePreset.last7);
      expect(query.range.from, isNotNull);

      await tester.tap(find.byType(DropdownButtonFormField<String?>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('VIP').last);
      await tester.pumpAndSettle();
      expect(query.ticketTypeId, 'vip');
      expect(query.range.preset, RangePreset.last7);

      await tester.tap(find.text('All time'));
      await tester.pump();
      expect(query.range, const DateRangeFilter());
      expect(query.ticketTypeId, 'vip');
    });

    testWidgets('custom range chip opens the picker and applies the range', (
      tester,
    ) async {
      DateRangeFilter? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnalyticsFilterBar(
              query: const AnalyticsQuery(),
              timezone: _zone,
              ticketTypes: const [],
              onChanged: (q) => picked = q.range,
            ),
          ),
        ),
      );
      expect(find.byType(DropdownButtonFormField<String?>), findsNothing);
      await tester.tap(find.text('Custom range'));
      await tester.pumpAndSettle();
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
      final now = DateTime.now();
      await tester.tap(find.text('${now.day}').first);
      await tester.pump();
      await tester.tap(find.text('${now.day}').first);
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(picked?.preset, RangePreset.custom);
      expect(picked?.from, isNotNull);
      expect(picked?.to, isNotNull);
    });

    testWidgets('panel shows every block with a simulated-money label', (
      tester,
    ) async {
      final buckets = <SalesBucket>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AnalyticsPanel(
                analytics: EventAnalytics.fromJson(liveAnalyticsJson),
                timezone: _zone,
                bucket: SalesBucket.hour,
                onBucketChanged: buckets.add,
              ),
            ),
          ),
        ),
      );
      expect(find.text('3 / 300 tickets sold'), findsOneWidget);
      expect(find.textContaining('1.0% sold'), findsOneWidget);
      expect(find.text('Simulated'), findsOneWidget);
      expect(
        find.text('Test money: no real payments are processed.'),
        findsOneWidget,
      );
      expect(find.text('Sales over time'), findsOneWidget);
      expect(find.textContaining('6 tickets sold · Peak: 6'), findsOneWidget);
      expect(find.text('26.11 01:00'), findsOneWidget);
      expect(find.text('Sales by ticket type'), findsOneWidget);
      expect(find.text('Sales by campaign'), findsOneWidget);
      expect(find.text('Launch -10% · DEMO10'), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
      expect(
        find.bySemanticsLabel(RegExp('^Sales over time: 6 tickets sold')),
        findsOneWidget,
      );
      await tester.tap(find.text('By day'));
      expect(buckets, [SalesBucket.day]);
    });

    testWidgets('empty sales series says so instead of drawing a chart', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SalesChart(
              points: [],
              bucket: SalesBucket.day,
              timezone: _zone,
            ),
          ),
        ),
      );
      expect(find.text('No sales in this period.'), findsOneWidget);
    });

    testWidgets('event overview reloads analytics with the chosen filters', (
      tester,
    ) async {
      final adapter = FakeHttpAdapter((o) {
        switch (o.path) {
          case '/events/e1/analytics':
            return FakeHttpAdapter.json(liveAnalyticsJson);
          case '/events/e1':
            return FakeHttpAdapter.json(eventJson);
          case '/events/e1/ticket-types':
            return FakeHttpAdapter.json([ticketTypeJson]);
        }
        return FakeHttpAdapter.json({
          'error': {'code': 'not_found', 'message': 'Unexpected ${o.path}'},
        }, statusCode: 404);
      });
      final dio = fakeDio(adapter);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            organizerEventsRepositoryProvider.overrideWithValue(
              OrganizerEventsRepository(dio),
            ),
            ticketTypesRepositoryProvider.overrideWithValue(
              TicketTypesRepository(dio),
            ),
          ],
          child: const MaterialApp(home: OrganizerEventScreen(eventId: 'e1')),
        ),
      );
      await tester.pumpAndSettle();
      Iterable<RequestOptions> analyticsCalls() =>
          adapter.requests.where((r) => r.path == '/events/e1/analytics');
      expect(analyticsCalls().single.queryParameters['bucket'], 'day');

      await tester.tap(find.text('Last 30 days'));
      await tester.pumpAndSettle();
      expect(analyticsCalls(), hasLength(2));
      expect(analyticsCalls().last.queryParameters['date_from'], isNotNull);

      await tester.tap(find.text('By hour'));
      await tester.pumpAndSettle();
      expect(analyticsCalls().last.queryParameters['bucket'], 'hour');
      expect(analyticsCalls().last.queryParameters['date_from'], isNotNull);
    });
  });
}
