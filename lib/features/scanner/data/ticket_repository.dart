import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';

class TicketRepository {
  const TicketRepository(this._dio);

  // Wired and ready; becomes used the moment the stubbed methods below
  // are swapped for their real requests.
  // ignore: unused_field
  final Dio _dio;

  /// Verifies [code] against [eventId] and checks the holder in.
  ///
  /// TODO(team): replace with POST /events/{eventId}/check-in. The stub below
  /// derives a deterministic outcome from the code so the UI states are all
  /// reachable without a backend:
  ///   * a code containing "USED"    -> alreadyUsed
  ///   * a code containing "OTHER"   -> wrongEvent
  ///   * a code shorter than 6 chars -> invalid
  ///   * anything else               -> admitted
  Future<ScanResult> verify({
    required String eventId,
    required String code,
  }) async {
    // final response = await _dio.post<Map<String, dynamic>>(
    //   '/events/$eventId/check-in',
    //   data: <String, String>{'code': code},
    // );
    // return ScanResult.fromJson(code, response.data!);

    await Future<void>.delayed(const Duration(milliseconds: 450));

    final normalized = code.toUpperCase();

    if (normalized.contains('USED')) {
      return ScanResult(
        code: code,
        outcome: ScanOutcome.alreadyUsed,
        message: 'Already checked in.',
        holderName: 'A. Yilmaz',
        ticketType: 'General admission',
        checkedInAt: DateTime.now().subtract(const Duration(minutes: 18)),
      );
    }
    if (normalized.contains('OTHER')) {
      return ScanResult(
        code: code,
        outcome: ScanOutcome.wrongEvent,
        message: 'This ticket is for a different event.',
      );
    }
    if (code.trim().length < 6) {
      return ScanResult(
        code: code,
        outcome: ScanOutcome.invalid,
        message: 'Unrecognised ticket code.',
      );
    }

    return ScanResult(
      code: code,
      outcome: ScanOutcome.admitted,
      message: 'Admitted.',
      holderName: 'A. Yilmaz',
      ticketType: 'General admission',
      checkedInAt: DateTime.now(),
    );
  }
}

final ticketRepositoryProvider = Provider<TicketRepository>((ref) {
  return TicketRepository(ref.watch(apiClientProvider));
});
