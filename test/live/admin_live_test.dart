import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/account/data/support_repository.dart';
import 'package:biletflow/features/account/domain/support_models.dart';
import 'package:biletflow/features/admin/data/admin_repository.dart';
import 'package:biletflow/features/admin/domain/csv.dart';
import 'package:biletflow/features/attendee/domain/event_models.dart';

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
    final orders = await repo.orders();
    final today = DateTime.now();
    final period = (from: DateTime(2020), to: today);
    final nothing = (from: DateTime(2019), to: DateTime(2019, 1, 31));
    for (final status in ['pending', 'paid', 'cancelled', 'expired']) {
      final page = await repo.orders(status: status, period: period);
      expect(page.items.every((o) => o.status == status), isTrue);
    }
    if (orders.items.isNotEmpty) {
      final email = orders.items.first.buyerEmail;
      expect(email, isNotNull);
      final found = await repo.orders(q: email, period: period);
      expect(found.items.map((o) => o.buyerEmail), everyElement(email));
      expect((await repo.orders(q: orders.items.first.id)).total, 1);
    }
    expect((await repo.orders(period: nothing)).total, 0);
    for (final status in ['initiated', 'succeeded', 'failed']) {
      final page = await repo.payments(status: status, period: period);
      expect(page.items.every((p) => p.status == status), isTrue);
    }
    expect((await repo.payments(q: 'no-such-payment-xyz')).total, 0);
    expect((await repo.payments(period: nothing)).total, 0);
    await repo.payments();
    await repo.payments(purpose: 'activation_fee');
    await repo.activations();

    // A refund case about a public event feeds reported events and disputes.
    // It is resolved at the end.
    final attendee = await anon.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'email': 'attendee@biletflow.kz', 'password': 'demo12345'},
    );
    final attendeeDio = Dio(
      BaseOptions(
        baseUrl: '$base/api/v1',
        headers: {'Authorization': 'Bearer ${attendee.data!['access_token']}'},
      ),
    );
    final event = (await attendeeDio.getPage(
      '/events',
      EventSummary.fromJson,
    )).items.first;
    final support = SupportRepository(attendeeDio);
    final subject = 'Live dispute ${today.microsecondsSinceEpoch}';
    final dispute = await support.open(
      kind: 'attendee',
      category: SupportCategory.refund,
      subject: subject,
      message: 'Created by admin_live_test',
      eventId: event.id,
    );
    try {
      final disputes = await repo.disputes(
        q: subject,
        status: SupportStatus.open,
        period: period,
      );
      final row = disputes.items.single;
      expect(row.requesterEmail, 'attendee@biletflow.kz');
      expect(row.eventTitle, event.title);
      expect((await repo.disputes(q: subject, period: nothing)).total, 0);

      final reported = await repo.reportedEvents(
        q: event.title,
        period: period,
      );
      final entry = reported.items.firstWhere((e) => e.eventId == event.id);
      expect(entry.openCases, greaterThanOrEqualTo(1));
      final cases = await SupportRepository(dio).list(eventId: event.id);
      expect(cases.items.map((c) => c.id), contains(dispute.id));
      expect(cases.items.every((c) => c.eventId == event.id), isTrue);
    } finally {
      await support.markResolved(dispute.id);
    }
    await repo.reportedEvents(onlyOpen: false);
    await repo.promoActivity();
    await repo.promoActivity(q: 'DEMO', period: period);
    expect((await repo.promoActivity(period: nothing)).total, 0);

    // Writing back the current value changes nothing on the server.
    final settings = await repo.settings();
    final saved = await repo.updateSettings({
      'reservation_ttl_minutes': settings.reservationTtlMinutes,
    });
    expect(saved.reservationTtlMinutes, settings.reservationTtlMinutes);
    expect(saved.paidTermsVersion, settings.paidTermsVersion);
    // The bounds the form enforces are the server's.
    for (final change in <Map<String, Object>>[
      {'reservation_ttl_minutes': 121},
      {'seat_hold_ttl_minutes': 0},
      {'max_seat_holds_per_user': 51},
      {'activation_fee_minor': 100000001},
      {'paid_terms_version': 'has space'},
    ]) {
      await expectLater(
        repo.updateSettings(change),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 422)),
        reason: '$change',
      );
    }

    for (final report in adminReportNames) {
      final rows = parseCsv(await repo.reportCsv(report));
      expect(rows, isNotEmpty, reason: report);
      final empty = parseCsv(await repo.reportCsv(report, period: nothing));
      expect(empty, hasLength(1), reason: '$report header only');
    }
  }, skip: base.isEmpty ? 'set --dart-define=LIVE_API' : false);
}
