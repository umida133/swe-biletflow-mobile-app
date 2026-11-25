import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/account/domain/app_notification.dart';

class NotificationsRepository {
  const NotificationsRepository(this._dio);

  final Dio _dio;

  Future<Paged<AppNotification>> list({
    int limit = 20,
    int offset = 0,
    bool? unread,
  }) => _dio.getPage(
    '/me/notifications',
    AppNotification.fromJson,
    query: {'limit': limit, 'offset': offset, 'unread': ?unread},
  );

  Future<void> markRead(String id) =>
      _dio.postVoid('/me/notifications/$id/read');
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(apiClientProvider)),
);
