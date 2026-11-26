import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/organizer/data/organizer_events_repository.dart';
import 'package:biletflow/features/organizer/data/ticket_types_repository.dart';
import 'package:biletflow/features/organizer/data/venues_repository.dart';
import 'package:biletflow/features/organizer/domain/cover_image.dart';
import 'package:biletflow/features/organizer/domain/event_validation.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';
import 'package:biletflow/features/organizer/presentation/cover_image_section.dart';
import 'package:biletflow/features/organizer/presentation/event_form_screen.dart';
import 'package:biletflow/features/organizer/presentation/organizer_event_screen.dart';
import 'package:biletflow/features/organizer/presentation/organizer_home_screen.dart';
import 'package:biletflow/features/organizer/presentation/organizer_providers.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

import '../../core/network/fake_http_adapter.dart';
import 'organizer_models_test.dart' show eventJson;

final _png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10, 0]);

const _venueSummary = <String, Object?>{
  'id': 'v1',
  'name': 'BiletFlow Hall',
  'address': 'Abay Ave 1, Almaty',
  'city': 'Almaty',
  'sections': 1,
  'seats_total': 2,
  'accessible_seats': 1,
  'price_categories': [
    {'name': 'economy', 'seats': 2},
  ],
};

const _venue = <String, Object?>{
  ..._venueSummary,
  'layout': [
    {
      'id': 's',
      'name': 'Parterre',
      'rows': [
        {
          'id': 'r',
          'label': 'A',
          'seats': [
            {
              'id': '1',
              'seat_number': '1',
              'price_category': 'economy',
              'is_accessible': true,
            },
            {
              'id': '2',
              'seat_number': '2',
              'price_category': 'economy',
              'is_accessible': false,
            },
          ],
        },
      ],
    },
  ],
};

Map<String, Object?> _page(List<Object> items) => {
  'items': items,
  'total': items.length,
  'limit': 20,
  'offset': 0,
};

FakeHttpAdapter _adapter({Map<String, Object?>? event}) => FakeHttpAdapter((o) {
  switch (o.path) {
    case '/organizers/me':
      return FakeHttpAdapter.json({'id': 'org'});
    case '/organizers/me/analytics/summary':
      return FakeHttpAdapter.json(<String, Object?>{});
    case '/organizers/me/events':
      return FakeHttpAdapter.json(
        _page([
          {
            'id': 'd1',
            'title': 'Tech Meetup Astana',
            'starts_at': '2026-12-19T13:00:00Z',
            'ends_at': '2026-12-19T17:00:00Z',
            'capacity': 80,
            'sold': 12,
            'cover_image_url': 'https://img.test.invalid/c.png',
          },
        ]),
      );
    case '/venues':
      return FakeHttpAdapter.json(_page([_venueSummary]));
    case '/venues/v1':
      return FakeHttpAdapter.json(_venue);
    case '/events' || '/events/e1' || '/events/e1/cover':
      return FakeHttpAdapter.json(event ?? eventJson);
    case '/events/e1/ticket-types':
      return FakeHttpAdapter.json(<Object>[]);
  }
  return FakeHttpAdapter.json(<String, Object?>{});
});

Widget _app(Widget home, FakeHttpAdapter adapter, {Uint8List? picked}) {
  final dio = fakeDio(adapter);
  return ProviderScope(
    overrides: [
      organizerEventsRepositoryProvider.overrideWithValue(
        OrganizerEventsRepository(dio),
      ),
      ticketTypesRepositoryProvider.overrideWithValue(
        TicketTypesRepository(dio),
      ),
      venuesRepositoryProvider.overrideWithValue(VenuesRepository(dio)),
      coverPickerProvider.overrideWithValue(() async => picked),
    ],
    child: MaterialApp(home: home),
  );
}

void _tallScreen(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(800, 3600)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  group('cover image rules', () {
    test('accepts JPEG, PNG and WebP by their first bytes', () {
      expect(coverFormatOf(_png), CoverFormat.png);
      expect(
        coverFormatOf(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])),
        CoverFormat.jpeg,
      );
      expect(
        coverFormatOf(
          Uint8List.fromList('RIFF\u0000\u0000\u0000\u0000WEBP'.codeUnits),
        ),
        CoverFormat.webp,
      );
      expect(coverImageProblem(_png), isNull);
    });

    test('rejects other formats and files above 5 MB', () {
      expect(
        coverImageProblem(Uint8List.fromList('GIF89a'.codeUnits)),
        'Cover image must be JPEG, PNG or WebP',
      );
      final big = Uint8List(maxCoverBytes + 1)..setAll(0, _png);
      expect(coverImageProblem(big), 'Cover image must be at most 5 MB');
      expect(coverImageProblem(big.sublist(0, maxCoverBytes)), isNull);
    });
  });

  test('upload sends a multipart "file"; remove uses DELETE', () async {
    final adapter = _adapter();
    final repo = OrganizerEventsRepository(fakeDio(adapter));
    await repo.uploadCover('e1', _png, CoverFormat.png);
    final upload = adapter.requests.last;
    expect('${upload.method} ${upload.path}', 'POST /events/e1/cover');
    final file = (upload.data as FormData).files.single;
    expect(file.key, 'file');
    expect(file.value.filename, 'cover.png');
    expect('${file.value.contentType}', 'image/png');
    await repo.removeCover('e1');
    expect(adapter.requests.last.method, 'DELETE');
    expect(adapter.requests.last.path, '/events/e1/cover');
  });

  test('event list search is sent as q, blank is left out', () async {
    final adapter = _adapter();
    final repo = OrganizerEventsRepository(fakeDio(adapter));
    await repo.myEvents(query: ' jazz ');
    expect(adapter.requests.last.queryParameters['q'], 'jazz');
    await repo.myEvents(query: '  ');
    expect(adapter.requests.last.queryParameters.containsKey('q'), isFalse);
  });

  test('venues parse and are searched server side', () async {
    final adapter = _adapter();
    final repo = VenuesRepository(fakeDio(adapter));
    final page = await repo.list(query: 'hall', offset: 20);
    expect(adapter.requests.last.queryParameters, {
      'q': 'hall',
      'limit': 20,
      'offset': 20,
    });
    expect(page.items.single.fullAddress, 'Abay Ave 1, Almaty');
    final venue = await repo.get('v1');
    expect(venue.layout.single.seatCount, 2);
    expect(venue.layout.single.rows.single.seats.first.isAccessible, isTrue);
  });

  test('event models read cover, refund policy, venue and sales', () {
    final event = OrganizerEvent.fromJson({
      ...eventJson,
      'cover_image_url': 'https://x/c.png',
      'refund_policy': 'No refunds.',
      'venue_id': 'v1',
    });
    expect(event.coverImageUrl, 'https://x/c.png');
    expect(event.refundPolicy, 'No refunds.');
    expect(event.venueId, 'v1');
    final summary = OrganizerEventSummary.fromJson({
      ...eventJson,
      'sold': 3,
      'capacity': 10,
    });
    expect((summary.sold, summary.capacity), (3, 10));
  });

  test('assigned seating needs a hall; refund policy is limited', () {
    Map<String, String> validate({String? venueId, String policy = ''}) =>
        validateEventForm(
          EventFormValues(
            title: 'T',
            description: '',
            category: 'music',
            locationName: 'Hall',
            locationAddress: '',
            startsAt: DateTime.utc(2030, 1, 1, 18),
            endsAt: DateTime.utc(2030, 1, 1, 20),
            timezone: 'Asia/Almaty',
            capacity: '10',
            seatingMode: 'assigned',
            venueId: venueId,
            refundPolicy: policy,
          ),
          creating: true,
          now: DateTime.utc(2029),
        );
    expect(validate().keys, ['venue']);
    expect(validate(venueId: 'v1'), isEmpty);
    expect(validate(venueId: 'v1', policy: 'a' * 2001).keys, ['refundPolicy']);
  });

  testWidgets('home searches the server after a pause and shows sales', (
    tester,
  ) async {
    _tallScreen(tester);
    final adapter = _adapter();
    await tester.pumpWidget(_app(const OrganizerHomeScreen(), adapter));
    await tester.pumpAndSettle();
    expect(find.text('12 / 80 tickets sold'), findsOneWidget);
    expect(find.byType(CoverImage), findsOneWidget);
    List<RequestOptions> lists() => [
      for (final r in adapter.requests)
        if (r.path == '/organizers/me/events') r,
    ];
    final before = lists().length;
    await tester.enterText(find.byType(TextField), 'te');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'tech');
    await tester.pump(const Duration(milliseconds: 100));
    expect(lists().length, before);
    await tester.pump(searchDebounce);
    await tester.pumpAndSettle();
    expect(lists().length, before + 1);
    expect(lists().last.queryParameters['q'], 'tech');
    expect(lists().last.queryParameters['offset'], 0);
  });

  testWidgets('form picks a hall, previews it and sends venue and policy', (
    tester,
  ) async {
    _tallScreen(tester);
    final adapter = _adapter(
      event: {
        ...eventJson,
        'id': 'e1',
        'starts_at': '2030-01-01T13:00:00Z',
        'ends_at': '2030-01-01T15:00:00Z',
      },
    );
    await tester.pumpWidget(
      _app(const EventFormScreen(eventId: 'e1'), adapter),
    );
    await tester.pumpAndSettle();
    // 13:00Z is 18:00 in Almaty; the field must not shift it a second time.
    expect(find.text('01.01.2030 · 18:00'), findsOneWidget);
    await tester.tap(find.text('Assigned seats'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(GradientButton));
    await tester.tap(find.byType(GradientButton));
    await tester.pumpAndSettle();
    expect(
      find.text('Choose a venue hall for assigned seating.'),
      findsOneWidget,
    );
    expect(adapter.requests.where((r) => r.method == 'PATCH'), isEmpty);

    await tester.tap(find.text('Choose a venue hall'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BiletFlow Hall'));
    await tester.pumpAndSettle();
    expect(find.text('economy: 2'), findsOneWidget);
    // The seeded capacity (300) is above the two seats of this hall.
    expect(find.textContaining('above the number of seats'), findsOneWidget);
    await tester.tap(find.text('Parterre'));
    await tester.pumpAndSettle();
    expect(find.text('Row A · economy'), findsOneWidget);
    expect(find.byIcon(Icons.accessible), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Refund policy (optional)'),
      ' Refunds until the day before. ',
    );
    // Let the earlier snack bar leave; it covers the button.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(GradientButton));
    await tester.tap(find.byType(GradientButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final patch = adapter.requests.singleWhere((r) => r.method == 'PATCH');
    final body = patch.data as Map<String, dynamic>;
    expect(body['seating_mode'], 'assigned');
    expect(body['venue_id'], 'v1');
    expect(body['refund_policy'], 'Refunds until the day before.');
    expect(body.containsKey('cover_image_key'), isFalse);
  });

  testWidgets('a new event explains when the cover can be added', (
    tester,
  ) async {
    _tallScreen(tester);
    await tester.pumpWidget(_app(const EventFormScreen(), _adapter()));
    await tester.pumpAndSettle();
    expect(find.byType(CoverImageSection), findsNothing);
    expect(find.textContaining('once the draft is created'), findsOneWidget);
  });

  testWidgets('overview shows the refund policy and uploads a cover', (
    tester,
  ) async {
    _tallScreen(tester);
    final adapter = _adapter(
      event: {...eventJson, 'id': 'e1', 'refund_policy': 'No refunds.'},
    );
    await tester.pumpWidget(
      _app(const OrganizerEventScreen(eventId: 'e1'), adapter, picked: _png),
    );
    await tester.pumpAndSettle();
    expect(find.text('No refunds.'), findsOneWidget);
    expect(find.text('Remove image'), findsNothing);
    await tester.tap(find.text('Add cover image'));
    await tester.pumpAndSettle();
    final posts = adapter.requests.where((r) => r.method == 'POST');
    expect(posts.single.path, '/events/e1/cover');
    expect(find.text('Cover image updated.'), findsOneWidget);
  });

  testWidgets('an unsupported file is refused without a request', (
    tester,
  ) async {
    _tallScreen(tester);
    final adapter = _adapter();
    await tester.pumpWidget(
      _app(
        const OrganizerEventScreen(eventId: 'e1'),
        adapter,
        picked: Uint8List.fromList('GIF89a'.codeUnits),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add cover image'));
    await tester.pumpAndSettle();
    expect(find.text('Cover image must be JPEG, PNG or WebP'), findsOneWidget);
    expect(adapter.requests.where((r) => r.method == 'POST'), isEmpty);
  });

  testWidgets('a cancelled event shows its cover without actions', (
    tester,
  ) async {
    _tallScreen(tester);
    await tester.pumpWidget(
      _app(
        const OrganizerEventScreen(eventId: 'e1'),
        _adapter(
          event: {
            ...eventJson,
            'status': 'cancelled',
            'cover_image_url': 'https://img.test.invalid/c.png',
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CoverImage), findsOneWidget);
    expect(find.text('Replace image'), findsNothing);
    expect(find.text('Remove image'), findsNothing);
  });
}
