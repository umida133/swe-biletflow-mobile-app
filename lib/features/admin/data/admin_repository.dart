import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/account/domain/support_models.dart';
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

  /// Paging plus the optional search text and date range of the monitoring
  /// lists. [extra] holds their other filters; nulls are dropped.
  Map<String, dynamic> _filtered(
    int limit,
    int offset, {
    String? q,
    AdminPeriod? period,
    Map<String, Object?> extra = const {},
  }) => {
    ..._page(limit, offset),
    ..._periodQuery(period),
    ...withoutNulls({
      'q': (q ?? '').trim().isEmpty ? null : q!.trim(),
      ...extra,
    }),
  };

  /// The picked days are read in the default event zone, like every time the
  /// app shows. A moment sent as `date_to` is exclusive, hence the next day.
  Map<String, String> _periodQuery(AdminPeriod? period) => period == null
      ? const {}
      : {
          'date_from': isoUtc(wallToUtc(period.from)),
          'date_to': isoUtc(
            wallToUtc(
              DateTime(period.to.year, period.to.month, period.to.day + 1),
            ),
          ),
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
    String? q,
    String? status,
    AdminPeriod? period,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/admin/orders',
    AdminOrder.fromJson,
    query: _filtered(
      limit,
      offset,
      q: q,
      period: period,
      extra: {'order_status': status},
    ),
  );

  Future<Paged<AdminPayment>> payments({
    String? purpose,
    String? q,
    String? status,
    AdminPeriod? period,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/admin/payments',
    AdminPayment.fromJson,
    query: _filtered(
      limit,
      offset,
      q: q,
      period: period,
      extra: {'purpose': purpose, 'payment_status': status},
    ),
  );

  /// Events that have support cases, most open cases first.
  Future<Paged<ReportedEvent>> reportedEvents({
    String? q,
    bool onlyOpen = true,
    AdminPeriod? period,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/admin/reported-events',
    ReportedEvent.fromJson,
    query: _filtered(
      limit,
      offset,
      q: q,
      period: period,
      extra: {'only_open': onlyOpen},
    ),
  );

  /// Payment and refund support cases.
  Future<Paged<SupportCase>> disputes({
    String? q,
    SupportStatus? status,
    AdminPeriod? period,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/admin/disputes',
    SupportCase.fromJson,
    query: _filtered(
      limit,
      offset,
      q: q,
      period: period,
      extra: {'case_status': status?.api},
    ),
  );

  Future<Paged<PromoActivity>> promoActivity({
    String? q,
    AdminPeriod? period,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/admin/promo-activity',
    PromoActivity.fromJson,
    query: _filtered(limit, offset, q: q, period: period),
  );

  Future<Paged<AdminPayment>> activations({int limit = 20, int offset = 0}) =>
      _dio.getPage(
        '/admin/activation-records',
        AdminPayment.fromJson,
        query: _page(limit, offset),
      );

  Future<PlatformSettings> settings() async =>
      PlatformSettings.fromJson(await _dio.getMap('/admin/settings'));

  /// Only the fields in [changes] (`PlatformSettingsUpdate`) are updated.
  Future<PlatformSettings> updateSettings(Map<String, Object> changes) async =>
      PlatformSettings.fromJson(
        await _dio.patchMap('/admin/settings', body: changes),
      );

  /// Raw CSV text of one of [adminReportNames].
  Future<String> reportCsv(String report, {AdminPeriod? period}) =>
      guardApi(() async {
        final r = await _dio.get<String>(
          '/admin/reports/$report.csv',
          queryParameters: _periodQuery(period),
          options: Options(responseType: ResponseType.plain),
        );
        return r.data ?? '';
      });
}

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(apiClientProvider)),
);
