import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/check_in/data/demo_admission_store.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';

/// Replace this adapter with the online verification endpoint. Demo codes are
/// deliberately allowlisted; an arbitrary string can never grant admission.
abstract interface class TicketRepository {
  factory TicketRepository(
    Dio dio, {
    required DemoAdmissionStore store,
    required String Function() actor,
  }) = DemoTicketRepository;
  Future<ScanResult> verify({required String eventId, required String code});
}

class DemoTicketRepository implements TicketRepository {
  DemoTicketRepository(Dio dio, {required this.store, required this.actor});
  final DemoAdmissionStore store;
  final String Function() actor;
  @override
  Future<ScanResult> verify({
    required String eventId,
    required String code,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    return store.verify(eventId: eventId, code: code, actor: actor());
  }
}

final ticketRepositoryProvider = Provider<TicketRepository>((ref) {
  final store = ref.watch(admissionStoreProvider.notifier);
  return TicketRepository(
    ref.watch(apiClientProvider),
    store: store,
    actor: () => store.actor,
  );
});
