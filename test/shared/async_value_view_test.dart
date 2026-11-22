import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/shared/widgets/async_value_view.dart';

void main() {
  Future<void> pumpError(WidgetTester tester, Object error) {
    return tester.pumpWidget(
      MaterialApp(
        home: AsyncValueView<int>(
          value: AsyncValue<int>.error(error, StackTrace.empty),
          builder: (context, data) => Text('$data'),
          onRetry: () {},
        ),
      ),
    );
  }

  testWidgets('an offline error shows its message and an offline icon', (
    tester,
  ) async {
    await pumpError(
      tester,
      const ApiException(
        'Could not reach BiletFlow. Check your connection.',
        isOffline: true,
      ),
    );

    expect(
      find.text('Could not reach BiletFlow. Check your connection.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.wifi_off), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a server error shows its message without the offline icon', (
    tester,
  ) async {
    await pumpError(
      tester,
      const ApiException('BiletFlow is having trouble.', statusCode: 503),
    );

    expect(find.text('BiletFlow is having trouble.'), findsOneWidget);
    expect(find.textContaining('ApiException'), findsNothing);
    expect(find.byIcon(Icons.wifi_off), findsNothing);
  });
}
