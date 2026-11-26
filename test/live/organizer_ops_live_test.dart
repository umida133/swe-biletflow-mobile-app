import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/organizer_ops/data/ops_repository.dart';
import 'package:biletflow/features/organizer_ops/domain/ops_models.dart';

const base = String.fromEnvironment('LIVE_API');

/// Contract test against a running backend:
/// `flutter test test/live/organizer_ops_live_test.dart --dart-define=LIVE_API=http://localhost:8000`
void main() {
  if (base.isEmpty) {
    test(
      'live API',
      () {},
      skip: 'Set --dart-define=LIVE_API=http://localhost:8000',
    );
    return;
  }

  late OrganizerOpsRepository repo;
  late String eventId;

  setUpAll(() async {
    HttpOverrides.global = null;
    final dio = Dio(BaseOptions(baseUrl: '$base/api/v1'));
    final login = await dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: {'email': 'organizer@biletflow.kz', 'password': 'demo12345'},
    );
    dio.options.headers['Authorization'] =
        'Bearer ${login.data!['access_token']}';
    // Searched, so that events made by other tests cannot push it off page 1.
    final events = await dio.get<Map<String, dynamic>>(
      '/organizers/me/events',
      queryParameters: {'q': 'Almaty Jazz Night'},
    );
    eventId =
        (events.data!['items'] as List<dynamic>)
                .cast<Map<String, dynamic>>()
                .firstWhere((e) => e['title'] == 'Almaty Jazz Night')['id']
            as String;
    repo = OrganizerOpsRepository(dio);
  });

  test('reads event, orders, attendees, timeline', () async {
    final event = await repo.event(eventId);
    expect(event.title, 'Almaty Jazz Night');
    expect(event.timezone, isNotNull);
    expect(await repo.ticketTypes(eventId), isNotEmpty);
    final orders = await repo.orders(eventId, status: 'paid');
    expect(orders.total, greaterThanOrEqualTo(0));
    for (final order in orders.items) {
      expect(order.buyerName, isNotEmpty);
      expect(order.buyerEmail, contains('@'));
    }
    final attendees = await repo.attendees(eventId, query: 'a');
    expect(attendees.total, greaterThanOrEqualTo(0));
    final csv = await repo.attendeesCsv(eventId);
    expect(csv, startsWith('attendee_name'));
    expect((await repo.timeline(eventId)).limit, greaterThan(0));
  });

  test('accepts the current paid-event terms (idempotent)', () async {
    final before = await repo.checklist();
    expect(before.termsVersion, isNotEmpty);
    final accepted = await repo.acceptPaidTerms(before.termsVersion);
    expect(accepted.termsAccepted, isTrue);
    final again = await repo.acceptPaidTerms(before.termsVersion);
    expect(again.termsAccepted, isTrue);
    await expectLater(
      repo.acceptPaidTerms('1900-01'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.code,
          'code',
          'terms_version_outdated',
        ),
      ),
    );
  });

  test('reads staff, campaigns with QR, activation', () async {
    final staff = await repo.staff(eventId);
    expect(staff.map((s) => s.email), contains('eventadmin@biletflow.kz'));
    final campaigns = await repo.campaigns(eventId);
    final demo = campaigns.firstWhere((c) => c.code == 'DEMO10');
    expect(demo.isPercent, isTrue);
    final qr = await repo.campaignQr(demo.id);
    expect(qr.take(4), [0x89, 0x50, 0x4E, 0x47]);
    final activation = await repo.activation(eventId);
    expect(activation.paidSalesActive, isTrue);
    expect(activation.checklist.ready, isTrue);
  });

  test('reads organizer profile, checklist and payout accounts', () async {
    final profile = await repo.profile();
    expect(profile, isNotNull);
    expect(profile!.isVerified, isTrue);
    expect((await repo.checklist()).ready, isTrue);
    expect(await repo.payoutAccounts(), isNotEmpty);
  });

  test('campaign write cycle and staff errors', () async {
    final code = 'LIVE${DateTime.now().millisecondsSinceEpoch % 100000}';
    final created = await repo.createCampaign(
      eventId,
      CampaignDraft(
        name: 'Live test',
        discountType: 'percent',
        discountValue: 5,
        code: code,
      ),
    );
    expect(created.code, code);
    final disabled = await repo.setCampaignEnabled(created.id, enabled: false);
    expect(disabled.isActive, isFalse);
    final enabled = await repo.setCampaignEnabled(created.id, enabled: true);
    expect(enabled.isActive, isTrue);
    final updated = await repo.updateCampaign(
      created.id,
      CampaignDraft(
        name: 'Live renamed',
        discountType: 'percent',
        discountValue: 5,
        code: code,
      ),
    );
    expect(updated.name, 'Live renamed');
    final repriced = await repo.updateCampaign(
      created.id,
      CampaignDraft(
        name: 'Live renamed',
        discountType: 'fixed',
        discountValue: 50000,
        code: '${code}X',
      ),
    );
    expect(repriced.code, '${code}X');
    expect(repriced.discountType, 'fixed');
    expect(repriced.discountValue, 50000);
    await expectLater(
      repo.updateCampaign(
        created.id,
        const CampaignDraft(
          name: 'Live renamed',
          discountType: 'fixed',
          discountValue: 50000,
          code: 'DEMO10',
        ),
      ),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'promo_code_taken'),
      ),
    );
    await repo.setCampaignEnabled(created.id, enabled: false);

    await expectLater(
      repo.addStaff(eventId, 'nobody-here@example.com'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 404)),
    );
    // Idempotent: the seeded assignment stays in place.
    final again = await repo.addStaff(eventId, 'eventadmin@biletflow.kz');
    expect(again.email, 'eventadmin@biletflow.kz');
  }, timeout: const Timeout(Duration(seconds: 60)));
}
