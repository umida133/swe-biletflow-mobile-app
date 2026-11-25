import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/organizer/data/organizer_events_repository.dart';
import 'package:biletflow/features/organizer/data/ticket_types_repository.dart';
import 'package:biletflow/features/organizer/presentation/event_form_screen.dart';
import 'package:biletflow/features/organizer/presentation/organizer_event_screen.dart';
import 'package:biletflow/features/organizer/presentation/organizer_home_screen.dart';
import 'package:biletflow/features/organizer/presentation/ticket_types_screen.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

import '../../core/network/fake_http_adapter.dart';
import 'organizer_models_test.dart' show eventJson, ticketTypeJson;

const _revenue = {
  'currency': 'KZT',
  'gross_minor': 0,
  'discounts_minor': 0,
  'refunds_minor': 0,
  'net_minor': 0,
};

final _summary = {
  'events_total': 2,
  'events_upcoming': 2,
  'tickets_sold': 7,
  'revenue': _revenue,
};

final _analytics = {
  'capacity': {
    'capacity': 300,
    'sold': 7,
    'reserved': 0,
    'remaining': 293,
    'sold_percent': 2.3,
  },
  'revenue': _revenue,
  'by_ticket_type': [
    {
      'ticket_type_id': 't1',
      'name': 'Standard',
      'sold': 7,
      'revenue_minor': 0,
      'refunded': 0,
      'checked_in': 0,
    },
  ],
  'attendance': {'issued': 7, 'checked_in': 0, 'checked_in_percent': 0},
};

final _draftSummary = {
  'id': 'd1',
  'title': 'Tech Meetup Astana',
  'category': 'tech',
  'location_name': 'Astana Hub',
  'starts_at': '2026-12-19T13:00:00Z',
  'ends_at': '2026-12-19T17:00:00Z',
  'timezone': 'Asia/Almaty',
  'status': 'draft',
  'lifecycle': 'upcoming',
  'visibility': 'public',
  'min_price_minor': 0,
  'currency': 'KZT',
};

Widget _app(Widget home, FakeHttpAdapter adapter) {
  final dio = fakeDio(adapter);
  final List<Override> overrides = [
    organizerEventsRepositoryProvider.overrideWithValue(
      OrganizerEventsRepository(dio),
    ),
    ticketTypesRepositoryProvider.overrideWithValue(TicketTypesRepository(dio)),
  ];
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(home: home),
  );
}

FakeHttpAdapter _adapter({
  bool profile = true,
  Map<String, Object?>? event,
  ResponseBodyHandler? extra,
}) => FakeHttpAdapter((o) {
  final custom = extra?.call(o);
  if (custom != null) return custom;
  switch (o.path) {
    case '/organizers/me':
      return profile
          ? FakeHttpAdapter.json({'id': 'org'})
          : FakeHttpAdapter.json({
              'error': {'code': 'not_found', 'message': 'No profile'},
            }, statusCode: 404);
    case '/organizers/me/analytics/summary':
      return FakeHttpAdapter.json(_summary);
    case '/organizers/me/events':
      return FakeHttpAdapter.json({
        'items': [_draftSummary],
        'total': 1,
        'limit': 20,
        'offset': 0,
      });
    case '/events/e1/analytics':
      return FakeHttpAdapter.json(_analytics);
    case '/events/e1':
      return FakeHttpAdapter.json(event ?? eventJson);
    case '/events/e1/ticket-types':
      return FakeHttpAdapter.json([ticketTypeJson]);
  }
  return FakeHttpAdapter.json({
    'error': {'code': 'not_found', 'message': 'Unexpected ${o.path}'},
  }, statusCode: 404);
});

typedef ResponseBodyHandler = ResponseBody? Function(RequestOptions options);

void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first
      ..physicalSize = const Size(800, 3000)
      ..devicePixelRatio = 1;
    addTearDown(() {
      binding.platformDispatcher.views.first.resetPhysicalSize();
      binding.platformDispatcher.views.first.resetDevicePixelRatio();
    });
  });

  testWidgets('home shows summary numbers and event cards', (tester) async {
    await tester.pumpWidget(_app(const OrganizerHomeScreen(), _adapter()));
    await tester.pumpAndSettle();
    expect(find.text('Tickets sold'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('Tech Meetup Astana'), findsOneWidget);
    expect(find.text('Draft'), findsWidgets);
    expect(find.text('Create event'), findsOneWidget);
  });

  testWidgets('home prompts for a profile when GET /organizers/me is 404', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const OrganizerHomeScreen(), _adapter(profile: false)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Set up your organizer profile'), findsOneWidget);
    expect(find.text('Open organizer profile'), findsOneWidget);
  });

  testWidgets('event overview shows facts, analytics and publish error', (
    tester,
  ) async {
    final draft = {...eventJson, 'status': 'draft', 'published_at': null};
    final adapter = _adapter(
      event: draft,
      extra: (o) => o.path == '/events/e1/publish'
          ? FakeHttpAdapter.json({
              'error': {
                'code': 'no_ticket_types',
                'message': 'Add a ticket type before publishing',
              },
            }, statusCode: 409)
          : null,
    );
    await tester.pumpWidget(
      _app(const OrganizerEventScreen(eventId: 'e1'), adapter),
    );
    await tester.pumpAndSettle();
    expect(find.text('Almaty Jazz Night'), findsOneWidget);
    expect(find.text('7 / 300 tickets sold'), findsOneWidget);
    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Publish'));
    await tester.pumpAndSettle();
    expect(find.text('Add a ticket type before publishing'), findsOneWidget);
  });

  testWidgets('ticket types list shows counters and activation notice', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const TicketTypesScreen(eventId: 'e1'), _adapter()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Standard'), findsOneWidget);
    expect(find.text('Awaiting activation'), findsOneWidget);
    expect(find.text('Sold: 4'), findsOneWidget);
    expect(find.textContaining('paid-sales activation'), findsOneWidget);
  });

  testWidgets('event form validates before sending anything', (tester) async {
    final adapter = _adapter();
    await tester.pumpWidget(_app(const EventFormScreen(), adapter));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(GradientButton));
    await tester.tap(find.byType(GradientButton));
    await tester.pumpAndSettle();
    expect(find.text('Enter an event title.'), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);
  });
}
