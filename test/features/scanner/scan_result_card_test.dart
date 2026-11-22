import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/scanner/domain/scan_result.dart';
import 'package:biletflow/features/scanner/presentation/widgets/scan_result_card.dart';

void main() {
  Future<void> pumpCard(WidgetTester tester, ScanResult result) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ScanResultCard(result: result)),
      ),
    );
  }

  for (final outcome in ScanOutcome.values) {
    testWidgets('${outcome.name} shows its headline, icon and colour', (
      tester,
    ) async {
      await pumpCard(
        tester,
        ScanResult(code: 'TCK-1001', outcome: outcome, message: 'msg'),
      );
      final style = ScanOutcomeStyle.of(outcome);

      expect(find.text(style.headline), findsOneWidget);
      expect(find.byIcon(style.icon), findsOneWidget);
      expect(tester.widget<Card>(find.byType(Card)).color, style.color);
    });
  }

  test('only an admitted ticket is shown in green', () {
    final greens = ScanOutcome.values.where(
      (o) => ScanOutcomeStyle.of(o).color == const Color(0xFF2E7D32),
    );
    expect(greens, <ScanOutcome>[ScanOutcome.admitted]);
  });

  testWidgets('shows holder details when the backend returns them', (
    tester,
  ) async {
    await pumpCard(
      tester,
      const ScanResult(
        code: 'TCK-USED',
        outcome: ScanOutcome.alreadyUsed,
        message: 'Already checked in.',
        holderName: 'A. Yilmaz',
        ticketType: 'General admission',
      ),
    );

    expect(find.text('Holder: A. Yilmaz'), findsOneWidget);
    expect(find.text('Type: General admission'), findsOneWidget);
  });
}
