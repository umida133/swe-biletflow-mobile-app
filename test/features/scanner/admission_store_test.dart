import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/check_in/data/demo_admission_store.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';

void main() {
  late ProviderContainer container;
  late DemoAdmissionStore store;
  setUp(() {
    container = ProviderContainer();
    store = container.read(admissionStoreProvider.notifier);
  });
  tearDown(() => container.dispose());
  ScanResult scan(String code, {String event = 'evt-001'}) =>
      store.verify(eventId: event, code: code);

  test('only known admission codes grant entry; arbitrary strings and links fail closed', () {
    for (final code in [
      'ABC',
      'arbitrary-valid-looking-ticket',
      'https://biletflow.kz/events/1?promo=x',
      'PROMO-DEMO',
      'CAMPAIGN-123',
      'https://evil.example/BF-1001',
    ]) {
      expect(scan(code).outcome.allowsEntry, isFalse, reason: code);
    }
    expect(scan('BF-1001').outcome, ScanOutcome.admitted);
  });
  test('all denied outcomes are distinct and leave records unchanged', () {
    expect(scan('BF-1003').outcome, ScanOutcome.alreadyUsed);
    expect(scan('BF-1004').outcome, ScanOutcome.cancelled);
    expect(scan('BF-1005').outcome, ScanOutcome.refunded);
    expect(scan('evt-002:BF-1001').outcome, ScanOutcome.wrongEvent);
    expect(scan('PROMO-DEMO').outcome, ScanOutcome.campaign);
    expect(container.read(admissionStoreProvider).activity, isEmpty);
  });
  test(
    'camera aliases and manual codes use one check-in; undo allows entry again',
    () {
      expect(scan('TCK-1001').outcome, ScanOutcome.admitted);
      expect(scan('BF-1001').outcome, ScanOutcome.alreadyUsed);
      expect(store.forEvent('evt-001').where((t) => t.checkedIn), hasLength(2));
      store.undo(
        eventId: 'evt-001',
        ticketId: 'evt-001:BF-1001',
        actor: 'lead@example.com',
      );
      expect(store.forEvent('evt-001').where((t) => t.checkedIn), hasLength(1));
      expect(scan('BF-1001').outcome, ScanOutcome.admitted);
      final activity = container.read(admissionStoreProvider).activity;
      expect(activity, hasLength(3));
      expect(activity[1].reversed, isTrue);
      expect(activity[1].actor, 'lead@example.com');
      expect(activity[1].ticketId, 'evt-001:BF-1001');
    },
  );
  test('permissions and event scoping enforced below the UI', () {
    expect(scan('BF-1001', event: 'evt-002').outcome, ScanOutcome.admitted);
    expect(
      () => store.undo(
        eventId: 'evt-002',
        ticketId: 'evt-002:BF-1001',
        actor: 'staff',
      ),
      throwsA(isA<ApiException>()),
    );
    expect(
      () => store.undo(
        eventId: 'evt-001',
        ticketId: 'evt-002:BF-1001',
        actor: 'staff',
      ),
      throwsA(isA<ApiException>()),
    );
    expect(scan('BF-1001', event: 'evt-003').outcome, ScanOutcome.failed);
    expect(scan('BF-1001', event: 'evt-004').outcome, ScanOutcome.failed);
    expect(scan('BF-1001', event: 'not-assigned').outcome, ScanOutcome.failed);
    expect(scan('BF-1001').outcome, ScanOutcome.admitted);
  });
  test(
    'connection failure never changes admission or history, and retry works',
    () {
      store.simulateConnection(available: false);
      expect(() => scan('BF-1001'), throwsA(isA<ApiException>()));
      expect(
        () => store.undo(
          eventId: 'evt-001',
          ticketId: 'evt-001:BF-1003',
          actor: 'staff',
        ),
        throwsA(isA<ApiException>()),
      );
      expect(container.read(admissionStoreProvider).activity, isEmpty);
      expect(store.forEvent('evt-001').where((t) => t.checkedIn), hasLength(1));
      store.simulateConnection(available: true);
      expect(scan('BF-1001').outcome, ScanOutcome.admitted);
    },
  );
}
