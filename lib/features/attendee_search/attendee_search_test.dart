import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:biletflow/features/attendee_search/attendee.dart';
import 'package:biletflow/features/attendee_search/attendee_search_screen.dart';

Future<void> _openScreen(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: AttendeeSearchScreen(repository: FakeAttendeeRepository()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  // Let the 300 ms typing delay (debounce) fire, then wait for results.
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

void main() {
  group('FakeAttendeeRepository', () {
    test('empty query returns all attendees', () async {
      final repo = FakeAttendeeRepository();
      expect(await repo.search(''), hasLength(5));
    });

    test('checkIn marks the attendee as checked in', () async {
      final repo = FakeAttendeeRepository();
      final updated = await repo.checkIn('1');
      expect(updated.checkedIn, isTrue);
    });

    test('undoCheckIn reverses a check-in', () async {
      final repo = FakeAttendeeRepository();
      await repo.checkIn('1');
      final updated = await repo.undoCheckIn('1');
      expect(updated.checkedIn, isFalse);
    });
  });

  group('AttendeeSearchScreen', () {
    testWidgets('shows all attendees when opened', (tester) async {
      await _openScreen(tester);
      expect(find.byType(Card), findsNWidgets(5));
      expect(find.text('Aigerim Sadykova'), findsOneWidget);
    });

    testWidgets('filters by name', (tester) async {
      await _openScreen(tester);
      await _search(tester, 'ali');
      expect(find.text('Alina Petrova'), findsOneWidget);
      expect(find.text('Aigerim Sadykova'), findsNothing);
    });

    testWidgets('filters by ticket ID', (tester) async {
      await _openScreen(tester);
      await _search(tester, 'BF-1002');
      expect(find.text('Daniyar Nurlanov'), findsOneWidget);
      expect(find.byType(Card), findsOneWidget);
    });

    testWidgets('shows a message when nobody matches', (tester) async {
      await _openScreen(tester);
      await _search(tester, 'zzz');
      expect(find.text('No attendees found'), findsOneWidget);
    });

    testWidgets('check in and undo work', (tester) async {
      await _openScreen(tester);
      await _search(tester, 'BF-1001');

      await tester.tap(find.text('Check in'));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsOneWidget);
      expect(find.text('Aigerim Sadykova checked in'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Check in'), findsOneWidget);
    });

    testWidgets('cancelled ticket cannot be checked in', (tester) async {
      await _openScreen(tester);
      await _search(tester, 'BF-1004');
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.text('Check in'), findsNothing);
    });

    testWidgets('refunded ticket cannot be checked in', (tester) async {
      await _openScreen(tester);
      await _search(tester, 'BF-1005');
      expect(find.text('Refunded'), findsOneWidget);
      expect(find.text('Check in'), findsNothing);
    });
  });
}
