import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/logging/app_logger.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';
import 'package:biletflow/features/scanner/data/ticket_repository.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';

const _logger = AppLogger('scanner');

/// Drives one scanning session, always against whichever event is currently
/// selected.
///
/// `build` watches [selectedEventProvider], so switching events re-runs it and
/// wipes the per-session scan history -- two events can never share one.
class ScannerController extends Notifier<ScanState> {
  /// Codes already handled this session. The camera re-detects the same QR
  /// many times a second; without this, each one would fire a request.
  final Set<String> _seen = <String>{};

  String? _eventId;

  @override
  ScanState build() {
    final eventId = ref.watch(selectedEventProvider)?.id;
    if (eventId != _eventId) {
      _eventId = eventId;
      _seen.clear();
    }
    return const ScanIdle();
  }

  /// Called by the camera on every detection, and by the manual-entry field.
  ///
  /// Pass [force] to re-verify a code that was already scanned this session.
  Future<void> submit(String rawCode, {bool force = false}) async {
    final code = rawCode.trim();
    final eventId = _eventId;

    if (code.isEmpty || state is ScanVerifying) {
      return;
    }
    if (eventId == null) {
      _logger.warn('Scan submitted with no event selected; ignoring.');
      return;
    }
    if (!force && _seen.contains(code)) {
      return;
    }
    _seen.add(code);

    state = ScanVerifying(code);
    try {
      final result = await ref
          .read(ticketRepositoryProvider)
          .verify(eventId: eventId, code: code);
      state = ScanCompleted(result);
    } on ApiException catch (error) {
      _logger.error('Verification failed for $code', error);
      // No verdict was reached, so let the camera retry this code rather than
      // silently ignoring it for the rest of the session.
      _seen.remove(code);
      state = ScanCompleted(
        ScanResult(
          code: code,
          outcome: ScanOutcome.failed,
          message: error.message,
        ),
      );
    }
  }

  /// Clears the last verdict and re-arms the scanner for the next ticket.
  void reset() {
    _seen.clear();
    state = const ScanIdle();
  }
}

final scannerControllerProvider =
    NotifierProvider<ScannerController, ScanState>(ScannerController.new);
