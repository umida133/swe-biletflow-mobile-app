import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/organizer/data/organizer_events_repository.dart';
import 'package:biletflow/features/organizer/data/ticket_types_repository.dart';
import 'package:biletflow/features/organizer/data/venues_repository.dart';
import 'package:biletflow/features/organizer/domain/cover_image.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';

const base = String.fromEnvironment('LIVE_API');

/// A valid 1x1 PNG.
final tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhWMjWgAAAABJRU5ErkJggg==',
);

void main() {
  HttpOverrides.global = null;

  group(
    'organizer live contract',
    () {
      late Dio dio;
      late OrganizerEventsRepository events;
      late TicketTypesRepository types;
      late VenuesRepository venues;

      setUpAll(() async {
        dio = Dio(BaseOptions(baseUrl: '$base/api/v1'));
        final login = await dio.post<Map<String, dynamic>>(
          '/auth/login',
          data: {'email': 'organizer@biletflow.kz', 'password': 'demo12345'},
        );
        dio.options.headers['Authorization'] =
            'Bearer ${login.data!['access_token']}';
        events = OrganizerEventsRepository(dio);
        types = TicketTypesRepository(dio);
        venues = VenuesRepository(dio);
      });

      test(
        'reads profile, summary, events, analytics and ticket types',
        () async {
          expect(await events.hasProfile(), isTrue);
          final summary = await events.summary();
          expect(summary.eventsTotal, greaterThan(0));

          final page = await events.myEvents();
          expect(page.items, isNotEmpty);
          final drafts = await events.myEvents(
            filter: const EventFilter(status: 'draft'),
          );
          expect(drafts.items.every((e) => e.status == 'draft'), isTrue);

          final published = (await events.myEvents(
            filter: const EventFilter(status: 'published'),
          )).items.first;
          final event = await events.get(published.id);
          expect(event.title, published.title);
          final analytics = await events.analytics(published.id);
          expect(analytics.capacity, event.capacity);
          final list = await types.list(published.id);
          expect(list, isNotEmpty);
          expect(list.first.quantityTotal, greaterThan(0));
        },
      );

      test(
        'creates a draft event and ticket type, edits, then cancels',
        () async {
          final start = DateTime.now().toUtc().add(const Duration(days: 60));
          EventDraft draft(String title) => EventDraft(
            title: title,
            description: 'Created by the mobile live test',
            category: 'tech',
            locationName: 'Test Hall',
            locationAddress: 'Test street 1',
            startsAt: start,
            endsAt: start.add(const Duration(hours: 2)),
            timezone: 'Asia/Almaty',
            visibility: 'unlisted',
            capacity: 50,
            seatingMode: 'general_admission',
            registrationClosesAt: start.subtract(const Duration(hours: 1)),
          );

          final created = await events.create(draft('Live test event'));
          expect(created.isDraft, isTrue);
          final edited = await events.update(
            created.id,
            draft('Live test edited'),
          );
          expect(edited.title, 'Live test edited');
          expect(edited.visibility, 'unlisted');

          final free = await types.create(
            created.id,
            const TicketTypeDraft(
              name: 'Free pass',
              description: null,
              kind: 'free',
              priceMinor: 0,
              quantityTotal: 20,
              maxPerOrder: 2,
              salesStartAt: null,
              salesEndAt: null,
              isHidden: false,
            ),
          );
          expect(free.kind, 'free');
          final changed = await types.update(
            free.id,
            TicketTypeDraft(
              name: 'Free pass 2',
              description: 'Updated',
              kind: 'free',
              priceMinor: 0,
              quantityTotal: 25,
              maxPerOrder: 3,
              salesStartAt: null,
              salesEndAt: start,
              isHidden: false,
            ),
          );
          expect(changed.quantityTotal, 25);
          expect(
            (await types.setHidden(free.id, hidden: true)).isHidden,
            isTrue,
          );
          expect(
            (await types.setHidden(free.id, hidden: false)).isHidden,
            isFalse,
          );

          final copy = await events.duplicate(created.id);
          expect(copy.id, isNot(created.id));

          await types.delete(free.id);
          expect(await types.list(created.id), isEmpty);

          final cancelled = await events.cancel(
            created.id,
            reason: 'Live test',
          );
          expect(cancelled.isCancelled, isTrue);
          await events.cancel(copy.id);
        },
      );

      test('searches events on the server and reads sales', () async {
        final found = await events.myEvents(query: 'jazz night');
        final jazz = found.items.firstWhere(
          (e) => e.title == 'Almaty Jazz Night',
        );
        expect(jazz.capacity, greaterThan(0));
        expect(jazz.sold, inInclusiveRange(0, jazz.capacity));
        expect((await events.myEvents(query: 'no-such-event-zzz')).total, 0);
      });

      test('lists, searches and reads venue layouts', () async {
        final page = await venues.list();
        expect(page.items, isNotEmpty);
        final first = page.items.first;
        final byName = await venues.list(query: first.name);
        expect(byName.items.map((v) => v.id), contains(first.id));
        expect((await venues.list(query: 'no-such-hall-zzz')).total, 0);
        final venue = await venues.get(first.id);
        final seats = [
          for (final section in venue.layout)
            for (final row in section.rows) ...row.seats,
        ];
        expect(venue.layout.length, first.sections);
        expect(seats.length, first.seatsTotal);
        expect(
          seats.where((s) => s.isAccessible).length,
          first.accessibleSeats,
        );
      });

      test(
        'throwaway assigned draft: venue, refund policy and cover',
        () async {
          final venue = (await venues.list()).items.first;
          final start = DateTime.now().toUtc().add(const Duration(days: 90));
          EventDraft draft({String? refundPolicy, String? venueId}) =>
              EventDraft(
                title: 'Live cover test',
                description: null,
                category: 'arts',
                locationName: venue.name,
                locationAddress: null,
                startsAt: start,
                endsAt: start.add(const Duration(hours: 2)),
                timezone: 'Asia/Almaty',
                visibility: 'private',
                capacity: venue.seatsTotal,
                seatingMode: venueId == null ? 'general_admission' : 'assigned',
                venueId: venueId,
                refundPolicy: refundPolicy,
              );

          final created = await events.create(
            draft(
              refundPolicy: 'Full refund until 24h before.',
              venueId: venue.id,
            ),
          );
          try {
            expect(created.isAssigned, isTrue);
            expect(created.venueId, venue.id);
            expect(created.refundPolicy, 'Full refund until 24h before.');
            expect(
              (await events.get(created.id)).refundPolicy,
              'Full refund until 24h before.',
            );

            final covered = await events.uploadCover(
              created.id,
              tinyPng,
              coverFormatOf(tinyPng)!,
            );
            final url = covered.coverImageUrl;
            expect(url, isNotNull);
            // Served from the API under the host that answered; fetch it
            // through the tested base in case a public URL is configured.
            final served = await dio.get<List<int>>(
              '$base${Uri.parse(url!).path}',
              options: Options(responseType: ResponseType.bytes),
            );
            expect(served.data, tinyPng);

            // An ordinary save keeps the cover; blank values clear the rest.
            final saved = await events.update(created.id, draft());
            expect(saved.coverImageUrl, url);
            expect(saved.refundPolicy, isNull);
            expect(saved.venueId, isNull);
            expect(saved.isAssigned, isFalse);

            expect(
              (await events.removeCover(created.id)).coverImageUrl,
              isNull,
            );

            await expectLater(
              events.uploadCover(
                created.id,
                utf8.encode('GIF89a'),
                CoverFormat.png,
              ),
              throwsA(
                isA<ApiException>().having(
                  (e) => e.code,
                  'code',
                  'unsupported_image',
                ),
              ),
            );
          } finally {
            await events.cancel(created.id, reason: 'Live test');
          }
        },
        timeout: const Timeout(Duration(seconds: 60)),
      );
    },
    skip: base.isEmpty
        ? 'set --dart-define=LIVE_API=http://localhost:8000'
        : false,
  );
}
