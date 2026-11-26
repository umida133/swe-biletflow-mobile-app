import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/attendee/data/catalog_repository.dart';
import 'package:biletflow/features/attendee/domain/campaign_link.dart';
import 'package:biletflow/features/attendee/presentation/public_event_screen.dart';

import '../../core/network/fake_http_adapter.dart';
import '../../test_env.dart';
import 'attendee_models_test.dart';
import 'attendee_screens_test.dart' show host;

void main() {
  setUp(loadTestEnv);

  group('campaignTokenFromText', () {
    test('reads the c param of a full link', () {
      expect(
        campaignTokenFromText('https://biletflow.kz/events/e1?c=C1.abc-_9'),
        'C1.abc-_9',
      );
      expect(
        campaignTokenFromText(' https://x.kz/events/e1?a=1&c=C1.zz%2B '),
        'C1.zz+',
      );
    });
    test('accepts a raw token', () {
      expect(campaignTokenFromText('  C1.abc.def '), 'C1.abc.def');
    });
    test('rejects everything else', () {
      expect(campaignTokenFromText(''), isNull);
      expect(campaignTokenFromText('hello'), isNull);
      expect(campaignTokenFromText('https://x.kz/events/e1'), isNull);
      expect(campaignTokenFromText('https://x.kz/events/e1?c='), isNull);
      expect(campaignTokenFromText('C1.a b'), isNull);
    });
  });

  test('resolveCampaign calls /campaigns/resolve with the token', () async {
    final a = FakeHttpAdapter(
      (_) => FakeHttpAdapter.json({'event_id': 'e1', 'code': 'SPRING'}),
    );
    final link = await CatalogRepository(fakeDio(a)).resolveCampaign('C1.x');
    expect(a.requests.single.path, '/campaigns/resolve');
    expect(a.requests.single.queryParameters, {'token': 'C1.x'});
    expect(link.eventId, 'e1');
    expect(link.code, 'SPRING');
  });

  FakeHttpAdapter server({required bool known, String eventId = 'e1'}) =>
      FakeHttpAdapter((o) {
        switch (o.path) {
          case '/campaigns/resolve':
            return known
                ? FakeHttpAdapter.json({'event_id': eventId, 'code': 'SPRING'})
                : FakeHttpAdapter.json({
                    'error': {'code': 'campaign_not_found', 'message': 'no'},
                  }, statusCode: 404);
          case '/events/e1':
            return FakeHttpAdapter.json({
              ...eventJson,
              'paid_sales_active': true,
            });
          case '/events/e1/ticket-types':
            return FakeHttpAdapter.json([ticketTypeJson]);
          case '/promo/validate':
            return FakeHttpAdapter.json({
              'valid': true,
              'subtotal_minor': 100,
              'discount_minor': 10,
              'total_minor': 90,
              'currency': 'KZT',
            });
        }
        return FakeHttpAdapter.json({
          'error': {'code': 'nf', 'message': 'nope'},
        }, statusCode: 404);
      });

  Future<FakeHttpAdapter> pump(WidgetTester tester, FakeHttpAdapter a) async {
    await tester.pumpWidget(
      host(const PublicEventScreen(eventId: 'e1', campaignToken: 'C1.x'), [
        catalogRepositoryProvider.overrideWithValue(
          CatalogRepository(fakeDio(a)),
        ),
      ]),
    );
    await tester.pumpAndSettle();
    return a;
  }

  testWidgets('a valid campaign link applies its promo code', (tester) async {
    final a = await pump(tester, server(known: true));
    expect(find.textContaining('will be applied'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byIcon(Icons.add),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Promo code SPRING applied from your link'),
      -200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final v = a.requests.firstWhere((r) => r.path == '/promo/validate');
    expect((v.data as Map)['code'], 'SPRING');
  });

  testWidgets('an unknown campaign link shows an error banner', (tester) async {
    await pump(tester, server(known: false));
    expect(
      find.text('This promo link is invalid or has expired.'),
      findsOneWidget,
    );
    expect(find.text('Almaty Jazz Night'), findsOneWidget);
  });

  testWidgets('a link for another event is rejected', (tester) async {
    await pump(tester, server(known: true, eventId: 'other'));
    expect(
      find.text('This promo link is for a different event.'),
      findsOneWidget,
    );
  });
}
