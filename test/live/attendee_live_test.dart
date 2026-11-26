import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/attendee/data/catalog_repository.dart';
import 'package:biletflow/features/attendee/data/orders_repository.dart';
import 'package:biletflow/features/attendee/data/seating_repository.dart';
import 'package:biletflow/features/attendee/data/tickets_repository.dart';
import 'package:biletflow/features/attendee/domain/order_models.dart';
import 'package:biletflow/features/attendee/domain/seat_models.dart';

const base = String.fromEnvironment('LIVE_API');

void main() {
  HttpOverrides.global = null;

  group('attendee against the live backend', () {
    late Dio dio;

    setUpAll(() async {
      final login = await Dio(BaseOptions(baseUrl: '$base/api/v1'))
          .post<Map<String, dynamic>>(
            '/auth/login',
            data: {'email': 'attendee@biletflow.kz', 'password': 'demo12345'},
          );
      dio = Dio(
        BaseOptions(
          baseUrl: '$base/api/v1',
          headers: {'Authorization': 'Bearer ${login.data!['access_token']}'},
        ),
      );
    });

    test('catalog, event, ticket types and promo parse', () async {
      final catalog = CatalogRepository(dio);
      final page = await catalog.events(query: 'jazz');
      expect(page.items, isNotEmpty);
      final id = page.items.first.id;
      final event = await catalog.event(id);
      expect(event.title, isNotEmpty);
      final types = await catalog.ticketTypes(id);
      expect(types, isNotEmpty);
      // The seeded DEMO10 campaign covers the Standard tickets only.
      final paid = types.firstWhere((t) => t.name == 'Standard');
      final good = await catalog.validatePromo(
        eventId: id,
        code: 'DEMO10',
        quantities: {paid.id: 1},
      );
      expect(good.valid, isTrue);
      expect(good.discountMinor, greaterThan(0));
      final bad = await catalog.validatePromo(
        eventId: id,
        code: 'NOPE-NOPE',
        quantities: {paid.id: 1},
      );
      expect(bad.valid, isFalse);
      expect(bad.errorCode, 'promo_not_found');
    });

    test('free order: create, ticket, list, cancel registration', () async {
      final catalog = CatalogRepository(dio);
      final orders = OrdersRepository(dio);
      final tickets = TicketsRepository(dio);
      final event = (await catalog.events(query: 'jazz')).items.first;
      final free = (await catalog.ticketTypes(event.id))
          .firstWhere((t) => t.isFree && t.purchasableMax > 0);

      final order = await orders.create(
        eventId: event.id,
        quantities: {free.id: 1},
        attendees: const [
          AttendeeInput(fullName: 'Live Test', email: 'attendee@biletflow.kz'),
        ],
      );
      expect(order.items, hasLength(1));
      final done = order.isPending
          ? await orders.registerFree(order.id)
          : order;
      expect(done.isPaid, isTrue);

      final fetched = await orders.get(done.id);
      expect(fetched.items.single.ticketId, isNotNull);
      final ticket = await tickets.get(fetched.items.single.ticketId!);
      expect(ticket.qrPayload, startsWith('T1.'));
      expect(ticket.status, 'valid');

      expect(
        (await tickets.mine(upcomingOnly: true)).items.map((t) => t.id),
        contains(ticket.id),
      );
      expect((await orders.mine()).items.map((o) => o.id), contains(done.id));

      final cancelled = await orders.cancelRegistration(done.id);
      expect(cancelled.status, 'cancelled');
      expect((await tickets.get(ticket.id)).isWithdrawn, isTrue);
    });

    // The organizer makes a throwaway unlisted event with assigned seating and
    // cancels it afterwards.
    test('cover, refund policy and assigned seating end to end', () async {
      final login = await Dio(BaseOptions(baseUrl: '$base/api/v1'))
          .post<Map<String, dynamic>>(
            '/auth/login',
            data: {'email': 'organizer@biletflow.kz', 'password': 'demo12345'},
          );
      final organizer = Dio(
        BaseOptions(
          baseUrl: '$base/api/v1',
          headers: {'Authorization': 'Bearer ${login.data!['access_token']}'},
        ),
      );
      final venues = await organizer.getMap('/venues');
      final venueId =
          ((venues['items'] as List).first as Map<String, dynamic>)['id'];
      final start = DateTime.now().add(const Duration(days: 400));
      final created = await organizer.postMap(
        '/events',
        body: {
          'title': 'Seating live test (mobile)',
          'starts_at': isoUtc(start),
          'ends_at': isoUtc(start.add(const Duration(hours: 2))),
          'capacity': 92,
          'venue_id': venueId,
          'seating_mode': 'assigned',
          'visibility': 'unlisted',
          'refund_policy': 'Live test refund policy',
        },
      );
      final eventId = created['id'] as String;
      try {
        await organizer.postMap(
          '/events/$eventId/ticket-types',
          body: {
            'name': 'Free seat',
            'kind': 'free',
            'price_minor': 0,
            'quantity_total': 5,
            'max_per_order': 2,
          },
        );
        // A 1×1 PNG as the cover.
        await organizer.postMap(
          '/events/$eventId/cover',
          body: FormData.fromMap({
            'file': MultipartFile.fromBytes(
              base64Decode(
                'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8'
                'z8BQDwAEhQGAhWMjWwAAAABJRU5ErkJggg==',
              ),
              filename: 'cover.png',
            ),
          }),
        );
        await organizer.postMap('/events/$eventId/publish');

        final catalog = CatalogRepository(dio);
        final event = await catalog.event(eventId);
        expect(event.isAssignedSeating, isTrue);
        expect(event.refundPolicy, 'Live test refund policy');
        final image = await Dio().get<List<int>>(
          event.coverImageUrl!,
          options: Options(responseType: ResponseType.bytes),
        );
        expect(image.headers.value('content-type'), 'image/png');

        final seating = SeatingRepository(dio);
        final map = await seating.seatMap(eventId);
        final layout =
            (await organizer.getMap('/venues/$venueId'))['layout'] as List;
        List<String> ids(List<SeatSection> sections) => [
          for (final s in sections)
            for (final r in s.rows)
              for (final seat in r.seats)
                [
                  s.name,
                  r.label,
                  seat.id,
                  seat.number,
                  seat.priceCategory,
                  seat.isAccessible,
                ].join('/'),
        ];
        expect(
          ids(map.sections),
          ids([
            for (final s in layout)
              SeatSection.fromJson(s as Map<String, dynamic>),
          ]),
        );
        final seats = [
          for (final s in map.sections)
            for (final r in s.rows) ...r.seats,
        ];
        expect(map.categories, containsAll(['economy', 'standard']));
        final seat = seats.firstWhere((s) => s.isAccessible && s.isFree);

        Future<String> status() async => [
          for (final s in (await seating.seatMap(eventId)).sections)
            for (final r in s.rows) ...r.seats,
        ].firstWhere((s) => s.id == seat.id).status;

        final released = await seating.hold(eventId, [seat.id]);
        expect(await status(), 'mine');
        await seating.release(released.single.id);
        expect(await status(), 'available');

        final holds = await seating.hold(eventId, [seat.id]);
        await expectLater(
          seating.hold(eventId, [seat.id]),
          throwsA(
            isA<ApiException>().having(
              (e) => e.code,
              'code',
              'seat_unavailable',
            ),
          ),
        );
        final type = (await catalog.ticketTypes(eventId)).single;
        final orders = OrdersRepository(dio);
        var order = await orders.create(
          eventId: eventId,
          quantities: {type.id: 1},
          attendees: const [
            AttendeeInput(
              fullName: 'Live Test',
              email: 'attendee@biletflow.kz',
            ),
          ],
          seatHoldIds: [holds.single.id],
        );
        if (order.isPending) order = await orders.registerFree(order.id);
        expect(order.items.single.seatLabel, isNotNull);
        expect(await status(), 'sold');
        await orders.cancelRegistration(order.id);
        expect(await status(), 'available');
      } finally {
        await organizer.postMap(
          '/events/$eventId/cancel',
          body: {'reason': 'live test cleanup'},
        );
      }
    });

    test('errors surface as ApiException', () async {
      await expectLater(
        OrdersRepository(dio).get('00000000-0000-0000-0000-000000000000'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
      );
    });
  }, skip: base.isEmpty);
}
