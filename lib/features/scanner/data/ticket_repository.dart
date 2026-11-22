import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/check_in/data/demo_admission_store.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';

/// Verifies tickets against the demo store, or the live API when
/// [Env.useStubData] is off. Demo codes are deliberately allowlisted; an
/// arbitrary string can never grant admission.
abstract interface class TicketRepository {
  factory TicketRepository(
    Dio dio, {
    required DemoAdmissionStore store,
    required String Function() actor,
    bool useStubData = true,
  }) => useStubData
      ? DemoTicketRepository(dio, store: store, actor: actor)
      : LiveTicketRepository(dio);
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

class LiveTicketRepository implements TicketRepository {
  const LiveTicketRepository(this._dio);

  final Dio _dio;

  /// Verifies [code] against [eventId] and checks the holder in, via
  /// POST /events/{eventId}/check-in.
  ///
  /// Throws [ApiException] when the backend cannot be reached or answers with
  /// an error.
  @override
  Future<ScanResult> verify({
    required String eventId,
    required String code,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/events/$eventId/check-in',
        data: <String, String>{'code': code},
      );
      return ScanResult.fromJson(code, response.data!);
    } on DioException catch (error) {
      throw ApiException.unwrap(error);
    }
  }
}

final ticketRepositoryProvider = Provider<TicketRepository>((ref) {
  final store = ref.watch(admissionStoreProvider.notifier);
  return TicketRepository(
    ref.watch(apiClientProvider),
    store: store,
    actor: () => store.actor,
    useStubData: Env.useStubData,
  );
});
