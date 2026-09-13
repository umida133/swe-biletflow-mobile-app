import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';
import 'package:biletflow/features/scanner/presentation/scanner_controller.dart';

/// Step 3 of the flow: point the camera at a ticket.
///
/// Layout is intentionally plain -- a camera preview, the current verdict as
/// text, and a manual-entry field so the flow is testable on a simulator with
/// no camera.
class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({required this.eventId, super.key});

  /// Taken from the route path, so the screen works when opened via deep link
  /// before [selectedEventProvider] has been populated.
  final String eventId;

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  final MobileScannerController _cameraController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const <BarcodeFormat>[BarcodeFormat.qrCode, BarcodeFormat.code128],
  );
  final TextEditingController _manualController = TextEditingController();

  @override
  void dispose() {
    _manualController.dispose();
    _cameraController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    final code = capture.barcodes
        .map((barcode) => barcode.rawValue)
        .firstWhere(
          (value) => value != null && value.isNotEmpty,
          orElse: () => null,
        );
    if (code != null) {
      ref.read(scannerControllerProvider.notifier).submit(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scanState = ref.watch(scannerControllerProvider);
    final event = ref.watch(selectedEventProvider);
    final title = event?.name ?? 'Event ${widget.eventId}';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go(AppRoutes.events),
        ),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.flashlight_on),
            tooltip: 'Toggle torch',
            onPressed: _cameraController.toggleTorch,
          ),
          IconButton(
            icon: const Icon(Icons.cameraswitch),
            tooltip: 'Switch camera',
            onPressed: _cameraController.switchCamera,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 260,
            child: MobileScanner(
              controller: _cameraController,
              onDetect: _onDetect,
              errorBuilder: (context, error) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Camera unavailable: ${error.errorCode.name}.\n'
                    'Use manual entry below.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _ScanStateView(state: scanState),
                  const SizedBox(height: 24),
                  const Text('Manual entry (for testing without a camera)'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _manualController,
                    decoration: const InputDecoration(
                      labelText: 'Ticket code',
                      hintText: 'e.g. TCK-1001, TCK-USED, TCK-OTHER',
                    ),
                    onSubmitted: _submitManual,
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () => _submitManual(_manualController.text),
                    child: const Text('Verify code'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () {
                      _manualController.clear();
                      ref.read(scannerControllerProvider.notifier).reset();
                    },
                    child: const Text('Reset scanner'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _submitManual(String value) {
    // `force` so the same code can be re-tested repeatedly during development.
    ref.read(scannerControllerProvider.notifier).submit(value, force: true);
  }
}

/// Renders the scanner verdict as plain text -- colour/iconography is a
/// styling decision the team can make later.
class _ScanStateView extends StatelessWidget {
  const _ScanStateView({required this.state});

  final ScanState state;

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      ScanIdle() => const Text('Ready — point the camera at a ticket.'),
      ScanVerifying(:final code) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Verifying $code…'),
          const SizedBox(height: 8),
          const LinearProgressIndicator(),
        ],
      ),
      ScanCompleted(:final result) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(_headline(result.outcome)),
          const SizedBox(height: 4),
          Text(result.message),
          Text('Code: ${result.code}'),
          if (result.holderName != null) Text('Holder: ${result.holderName}'),
          if (result.ticketType != null) Text('Type: ${result.ticketType}'),
          if (result.checkedInAt != null)
            Text('Checked in: ${result.checkedInAt!.toLocal()}'),
        ],
      ),
    };
  }

  static String _headline(ScanOutcome outcome) => switch (outcome) {
    ScanOutcome.admitted => 'ADMITTED',
    ScanOutcome.alreadyUsed => 'ALREADY USED',
    ScanOutcome.invalid => 'INVALID TICKET',
    ScanOutcome.wrongEvent => 'WRONG EVENT',
    ScanOutcome.failed => 'CHECK FAILED',
  };
}
