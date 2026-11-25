import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/attendee/data/catalog_repository.dart';
import 'package:biletflow/features/attendee/data/orders_repository.dart';
import 'package:biletflow/features/attendee/data/tickets_repository.dart';
import 'package:biletflow/features/attendee/domain/order_models.dart';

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
      final paid = types.firstWhere((t) => !t.isFree);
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

    test('errors surface as ApiException', () async {
      await expectLater(
        OrdersRepository(dio).get('00000000-0000-0000-0000-000000000000'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
      );
    });
  }, skip: base.isEmpty);
}
