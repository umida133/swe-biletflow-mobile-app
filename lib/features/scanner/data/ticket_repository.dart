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

  /// Checks in the scanned [code] for [eventId] via `POST /checkin`.
  ///
  /// The server decides everything. It answers 200 for an admitted ticket and
  /// 409/422 with the verdict in `error.code` + `error.details` for the
  /// rejections (already used, cancelled, wrong event, invalid, campaign).
  /// Anything else (no network, 403, 5xx) throws [ApiException].
  @override
  Future<ScanResult> verify({
    required String eventId,
    required String code,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/checkin',
        data: <String, String>{
          'event_id': eventId,
          'qr_payload': code,
          'device_info': 'BiletFlow mobile',
        },
      );
      final body = response.data!;
      return ScanResult.fromCheckIn(
        code,
        result: body['result'] as String? ?? 'valid',
        message: body['message'] as String? ?? '',
        ticket: body['ticket'] as Map<String, dynamic>?,
      );
    } on DioException catch (error) {
      final failure = ApiException.unwrap(error);
      final details = failure.details;
      final result = details is Map
          ? details['result'] as String?
          : failure.code;
      if (result != null && ScanResult.verdictCodes.contains(result)) {
        return ScanResult.fromCheckIn(
          code,
          result: result,
          message: failure.message,
          ticket: details is Map
              ? details['ticket'] as Map<String, dynamic>?
              : null,
        );
      }
      throw failure;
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
