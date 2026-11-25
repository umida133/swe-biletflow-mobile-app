import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/attendee/domain/order_models.dart';

/// Order lifecycle: create, pay, register, cancel, list.
class OrdersRepository {
  const OrdersRepository(this._dio);

  final Dio _dio;

  /// `POST /orders`. The server prices the order and reserves the tickets.
  Future<Order> create({
    required String eventId,
    required Map<String, int> quantities,
    required List<AttendeeInput> attendees,
    String? promoCode,
    List<String> seatHoldIds = const [],
  }) async => Order.fromJson(
    await _dio.postMap(
      '/orders',
      body: withoutNulls({
        'event_id': eventId,
        'items': [
          for (final e in quantities.entries)
            {'ticket_type_id': e.key, 'quantity': e.value},
        ],
        'attendees': [for (final a in attendees) a.toJson()],
        'promo_code': promoCode,
        'seat_hold_ids': seatHoldIds.isEmpty ? null : seatHoldIds,
      }),
    ),
  );

  Future<Order> get(String id) async =>
      Order.fromJson(await _dio.getMap('/orders/$id'));

  Future<Paged<Order>> mine({int limit = 20, int offset = 0}) => _dio.getPage(
    '/me/orders',
    Order.fromJson,
    query: {'limit': limit, 'offset': offset},
  );

  Future<Order> registerFree(String id) async =>
      Order.fromJson(await _dio.postMap('/orders/$id/register-free'));

  /// Simulated payment; [succeed] false makes the gateway decline.
  Future<PaymentResult> pay(String id, {required bool succeed}) async =>
      PaymentResult.fromJson(
        await _dio.postMap(
          '/orders/$id/pay',
          body: {'simulate': succeed ? 'success' : 'fail'},
        ),
      );

  Future<Order> cancelPending(String id) async =>
      Order.fromJson(await _dio.postMap('/orders/$id/cancel'));

  Future<Order> cancelRegistration(String id) async =>
      Order.fromJson(await _dio.postMap('/orders/$id/cancel-registration'));
}

final ordersRepositoryProvider = Provider<OrdersRepository>(
  (ref) => OrdersRepository(ref.watch(apiClientProvider)),
);
