import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:biletflow/app.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_router.dart';
import 'package:biletflow/core/storage/token_storage.dart';
import 'package:biletflow/features/check_in/data/demo_admission_store.dart';

import '../test_env.dart';

void main() {
  setUp(loadTestEnv);
  const capture = bool.fromEnvironment('BILETFLOW_CAPTURE');
  final captureKey = GlobalKey();
  Future<void> screenshot(String name) async {
    if (!capture) return;
    final boundary =
        captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('/tmp/biletflow-$name.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  }

  Future<ProviderContainer> open(
    WidgetTester tester, {
    bool signedIn = true,
    double width = 390,
  }) async {
    if (capture) {
      await tester.runAsync(() async {
        final bytes = await File('/System/Library/Fonts/Supplemental/Arial.ttf')
            .readAsBytes();
        for (final family in ['Roboto', 'Ahem']) {
          await (FontLoader(
            family,
          )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        }
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
      });
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final storage = InMemoryTokenStorage();
    if (signedIn) await storage.writeAccessToken('demo-session');
    final container = ProviderContainer(
      overrides: [tokenStorageProvider.overrideWithValue(storage)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(key: captureKey, child: const BiletFlowApp()),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 600));
    return container;
  }

  testWidgets(
    'event workspace shares check-in, reversal, totals and activity',
    (tester) async {
      final container = await open(tester);
      await tester.runAsync(() => screenshot('events'));
      await tester.tap(find.text('Autumn Indie Night'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => screenshot('overview'));
      await tester.tap(find.text('Attendees'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'BF-1001');
      await tester.pumpAndSettle();
      await tester.runAsync(() => screenshot('attendee'));
      await tester.tap(find.text('Check in'));
      await tester.pumpAndSettle();
      expect(
        container
            .read(admissionStoreProvider)
            .tickets
            .where((t) => t.eventId == 'evt-001' && t.checkedIn),
        hasLength(2),
      );
      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);
      await tester.tap(find.text('Attendees'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'BF-1001');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Undo check-in?'), findsOneWidget);
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(
        container
            .read(admissionStoreProvider)
            .tickets
            .where((t) => t.eventId == 'evt-001' && t.checkedIn),
        hasLength(1),
      );
      await tester.tap(find.text('Activity'));
      await tester.pumpAndSettle();
      expect(find.text('Reversal · Aigerim Sadykova'), findsOneWidget);
      expect(find.text('Check-in · Aigerim Sadykova'), findsOneWidget);
      await tester.runAsync(() => screenshot('activity'));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'manual scanner works without a camera and prevents repeat entry',
    (tester) async {
      final container = await open(tester);
      container.read(routerProvider).go('/home/checkin/evt-001');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scan'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'BF-1001');
      await tester.ensureVisible(find.text('Verify code'));
      await tester.tap(find.text('Verify code'));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(find.text('Admitted'), findsOneWidget);
      await tester.ensureVisible(find.text('Scan next ticket'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scan next ticket'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'BF-1001');
      await tester.ensureVisible(find.text('Verify code'));
      await tester.tap(find.text('Verify code'));
      await tester.pumpAndSettle(const Duration(milliseconds: 500));
      expect(find.text('Already used'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('unknown event deep links fail closed', (tester) async {
    final container = await open(tester);
    container.read(routerProvider).go('/home/checkin/not-assigned');
    await tester.pumpAndSettle();
    expect(find.text('Event unavailable'), findsOneWidget);
    expect(find.text('Check in'), findsNothing);
  });
  testWidgets(
    'Kazakh and Russian login fit a narrow screen at large text size',
    (tester) async {
      final container = await open(tester, signedIn: false, width: 320);
      await tester.runAsync(() => screenshot('login'));
      tester.platformDispatcher.textScaleFactorTestValue = 1.7;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final code in ['kk', 'ru', 'en']) {
        container.read(localeProvider.notifier).set(code);
        await tester.pumpAndSettle();
        expect(find.byType(TextFormField), findsNWidgets(2));
        expect(tester.takeException(), isNull, reason: code);
      }
    },
  );
  testWidgets('read-only completed event has no check-in actions', (
    tester,
  ) async {
    final container = await open(tester);
    container.read(routerProvider).go('/home/checkin/evt-003');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Attendees'));
    await tester.pumpAndSettle();
    expect(find.text('Check in'), findsNothing);
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('localized workspace fits narrow screens with enlarged text', (
    tester,
  ) async {
    final container = await open(tester, width: 320);
    tester.platformDispatcher.textScaleFactorTestValue = 1.7;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final code in ['kk', 'ru', 'en']) {
      container.read(localeProvider.notifier).set(code);
      container.read(routerProvider).go('/home/checkin/evt-001');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: code);
      await tester.tap(find.byIcon(Icons.people_outline).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: code);
      container.read(routerProvider).go('/home');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: code);
    }
  });
}
