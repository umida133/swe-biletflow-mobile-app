import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/organizer/data/organizer_events_repository.dart';
import 'package:biletflow/features/organizer/data/ticket_types_repository.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';

const base = String.fromEnvironment('LIVE_API');

void main() {
  HttpOverrides.global = null;

  group(
    'organizer live contract',
    () {
      late Dio dio;
      late OrganizerEventsRepository events;
      late TicketTypesRepository types;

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

          final published = page.items.firstWhere(
            (e) => e.status == 'published',
          );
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
    },
    skip: base.isEmpty
        ? 'set --dart-define=LIVE_API=http://localhost:8000'
        : false,
  );
}
