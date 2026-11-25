import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/admin/domain/admin_models.dart';

/// Report names accepted by `GET /admin/reports/{report}.csv`.
const adminReportNames = ['users', 'events', 'orders', 'payments'];

class AdminRepository {
  const AdminRepository(this._dio);

  final Dio _dio;

  Map<String, dynamic> _page(int limit, int offset) => {
    'limit': limit,
    'offset': offset,
  };

  Future<Paged<AdminUser>> users({
    String? q,
    String? role,
    String? status,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/admin/users',
    AdminUser.fromJson,
    query: {
      ..._page(limit, offset),
      ...withoutNulls({
        'q': (q ?? '').trim().isEmpty ? null : q!.trim(),
        'role': role,
        'user_status': status,
      }),
    },
  );

  Future<AdminUser> user(String id) async =>
      AdminUser.fromJson(await _dio.getMap('/admin/users/$id'));

  Future<AdminUser> suspendUser(String id, String reason) async =>
      AdminUser.fromJson(
        await _dio.postMap(
          '/admin/users/$id/suspend',
          body: {'reason': reason},
        ),
      );

  Future<AdminUser> unsuspendUser(String id) async =>
      AdminUser.fromJson(await _dio.postMap('/admin/users/$id/unsuspend'));

  Future<Paged<AdminEvent>> events({
    String? q,
    String? status,
    bool? suspended,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/admin/events',
    AdminEvent.fromJson,
    query: {
      ..._page(limit, offset),
      ...withoutNulls({
        'q': (q ?? '').trim().isEmpty ? null : q!.trim(),
        'event_status': status,
        'suspended': suspended,
      }),
    },
  );

  Future<AdminEvent> suspendEvent(String id, String reason) async =>
      AdminEvent.fromJson(
        await _dio.postMap(
          '/admin/events/$id/suspend',
          body: {'reason': reason},
        ),
      );

  Future<AdminEvent> unsuspendEvent(String id) async =>
      AdminEvent.fromJson(await _dio.postMap('/admin/events/$id/unsuspend'));

  Future<Paged<AdminOrder>> orders({
    String? eventId,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/admin/orders',
    AdminOrder.fromJson,
    query: {
      ..._page(limit, offset),
      ...withoutNulls({'event_id': eventId}),
    },
  );

  Future<Paged<AdminPayment>> payments({
    String? purpose,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/admin/payments',
    AdminPayment.fromJson,
    query: {
      ..._page(limit, offset),
      ...withoutNulls({'purpose': purpose}),
    },
  );

  Future<Paged<AdminPayment>> activations({int limit = 20, int offset = 0}) =>
      _dio.getPage(
        '/admin/activation-records',
        AdminPayment.fromJson,
        query: _page(limit, offset),
      );

  Future<PlatformSettings> settings() async =>
      PlatformSettings.fromJson(await _dio.getMap('/admin/settings'));

  Future<PlatformSettings> updateSettings({
    required int activationFeeMinor,
  }) async => PlatformSettings.fromJson(
    await _dio.patchMap(
      '/admin/settings',
      body: {'activation_fee_minor': activationFeeMinor},
    ),
  );

  /// Raw CSV text of one of [adminReportNames].
  Future<String> reportCsv(String report) => guardApi(() async {
    final r = await _dio.get<String>(
      '/admin/reports/$report.csv',
      options: Options(responseType: ResponseType.plain),
    );
    return r.data ?? '';
  });
}

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(apiClientProvider)),
);
