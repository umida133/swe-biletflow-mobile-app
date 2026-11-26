import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/account/data/notifications_repository.dart';
import 'package:biletflow/features/account/data/support_repository.dart';
import 'package:biletflow/features/account/domain/support_models.dart';
import 'package:biletflow/features/auth/data/auth_repository.dart';

const base = String.fromEnvironment('LIVE_API');

void main() {
  HttpOverrides.global = null;

  test('account, notifications and support against the live API', () async {
    final dio = Dio(BaseOptions(baseUrl: '$base/api/v1'));
    final auth = LiveAuthRepository(dio);
    final session = await auth.signIn(
      email: 'attendee@biletflow.kz',
      password: 'demo12345',
    );
    dio.options.headers['Authorization'] = 'Bearer ${session.accessToken}';

    final notifications = await NotificationsRepository(dio).list();
    expect(notifications.total, greaterThanOrEqualTo(0));

    final support = SupportRepository(dio);
    final created = await support.open(
      kind: 'attendee',
      category: SupportCategory.account,
      subject: 'Live contract test',
      message: 'Created by account_live_test',
    );
    expect(created.status, SupportStatus.open);
    final posted = await support.post(created.id, 'Follow-up message');
    expect(posted.body, 'Follow-up message');
    final detail = await support.get(created.id);
    expect(detail.requesterEmail, 'attendee@biletflow.kz');
    expect(detail.requesterName, isNotEmpty);

    // A staff reply creates an in-app notification that links to the case.
    final admin = Dio(BaseOptions(baseUrl: '$base/api/v1'));
    final adminSession = await LiveAuthRepository(admin)
        .signIn(email: 'admin@biletflow.kz', password: 'demo12345');
    admin.options.headers['Authorization'] =
        'Bearer ${adminSession.accessToken}';
    await SupportRepository(admin).post(created.id, 'Staff reply');
    final reply = (await NotificationsRepository(
      dio,
    ).list()).items.firstWhere((n) => n.payload['case_id'] == created.id);
    expect(reply.payload['app_link'], 'biletflow://app/support/${created.id}');
    expect(reply.route, '/home/support/${created.id}');
    expect(detail.messages.map((m) => m.body), contains('Follow-up message'));
    expect((await support.messages(created.id)).length, 3);
    final current = await support.get(created.id);
    final list = await support.list(status: current.status);
    expect(list.items.any((c) => c.id == created.id), isTrue);
    await support.markResolved(created.id);
    expect((await support.get(created.id)).isResolved, isTrue);

    await auth.requestPasswordReset('attendee@biletflow.kz');
  }, skip: base.isEmpty ? 'set --dart-define=LIVE_API' : false);
}
