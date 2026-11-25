import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/csv.dart';

const base = String.fromEnvironment('LIVE_API');

void main() {
  HttpOverrides.global = null;

  test('admin endpoints parse real responses', () async {
    final anon = Dio(BaseOptions(baseUrl: '$base/api/v1'));
    final login = await anon.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'email': 'admin@biletflow.kz', 'password': 'demo12345'},
    );
    final dio = Dio(
      BaseOptions(
        baseUrl: '$base/api/v1',
        headers: {'Authorization': 'Bearer ${login.data!['access_token']}'},
      ),
    );
    final repo = AdminRepository(dio);

    final users = await repo.users();
    expect(users.items, isNotEmpty);
    final detail = await repo.user(users.items.first.id);
    expect(detail.email, users.items.first.email);
    expect((await repo.users(q: 'admin')).items, isNotEmpty);
    expect(
      (await repo.users(status: 'suspended')).total,
      greaterThanOrEqualTo(0),
    );

    expect((await repo.events()).items, isNotEmpty);
    await repo.events(q: 'a', status: 'draft', suspended: false);
    await repo.orders();
    await repo.payments();
    await repo.payments(purpose: 'activation_fee');
    await repo.activations();

    final settings = await repo.settings();
    final saved = await repo.updateSettings(
      activationFeeMinor: settings.activationFeeMinor,
    );
    expect(saved.activationFeeMinor, settings.activationFeeMinor);

    for (final report in adminReportNames) {
      final rows = parseCsv(await repo.reportCsv(report));
      expect(rows, isNotEmpty, reason: report);
    }
  }, skip: base.isEmpty ? 'set --dart-define=LIVE_API' : false);
}
