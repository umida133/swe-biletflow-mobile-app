import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/features/check_in/data/demo_admission_store.dart';
import 'package:biletflow/features/check_in/domain/admission_ticket.dart';
import 'package:biletflow/features/events/presentation/event_attendees.dart';
import 'package:biletflow/features/events/presentation/events_controller.dart';
import 'package:biletflow/features/events/presentation/event_selection_screen.dart';
import 'package:biletflow/features/scanner/domain/scan_result.dart';
import 'package:biletflow/features/scanner/presentation/scanner_controller.dart';

String scanHeadline(ScanOutcome outcome) => switch (outcome) {
  ScanOutcome.admitted => 'Admitted',
  ScanOutcome.alreadyUsed => 'Already used',
  ScanOutcome.invalid => 'Invalid ticket',
  ScanOutcome.wrongEvent => 'Wrong event',
  ScanOutcome.cancelled => 'Cancelled',
  ScanOutcome.refunded => 'Refunded',
  ScanOutcome.campaign => 'Campaign QR rejected',
  ScanOutcome.offline => 'No connection',
  ScanOutcome.failed => 'Verification unavailable',
};

/// The check itself did not finish, so the ticket got no verdict.
bool _checkIncomplete(ScanOutcome outcome) =>
    outcome == ScanOutcome.offline || outcome == ScanOutcome.failed;

class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({required this.eventId, super.key});
  final String eventId;
  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen>
    with WidgetsBindingObserver {
  final _camera = MobileScannerController(
    autoStart: false,
    detectionSpeed: DetectionSpeed.normal,
    formats: const [BarcodeFormat.qrCode],
  );
  final _manual = TextEditingController();

  /// Live tickets whose check-in was undone from this screen.
  final Set<String> _undone = {};
  bool _cameraFailed = false;
  bool _starting = false;
  bool _foreground = true;
  String? _manualError;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // A fresh visit to the Scan tab never shows an old verdict.
      ref.read(scannerControllerProvider.notifier).reset();
      unawaited(_start());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      unawaited(_stop());
    } else if (ref.read(scannerControllerProvider) is ScanIdle) {
      unawaited(_start());
    }
  }

  Future<void> _start() async {
    if (_starting || !mounted || !_foreground) return;
    _starting = true;
    try {
      await _camera.start();
      if (!mounted || !_foreground) {
        await _camera.stop();
        return;
      }
      setState(() => _cameraFailed = false);
    } on Object {
      if (mounted) setState(() => _cameraFailed = true);
    } finally {
      _starting = false;
    }
  }

  Future<void> _stop() async {
    try {
      await _camera.stop();
    } on Object {
      /* Camera may not have initialized on a simulator. */
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _manual.dispose();
    unawaited(_camera.dispose());
    super.dispose();
  }

  Future<void> _submit(String code) async {
    if (!mounted || ref.read(scannerControllerProvider) is ScanVerifying) {
      return;
    }
    if (code.trim().isEmpty) {
      setState(() => _manualError = context.tr('Ticket code is required.'));
      return;
    }
    setState(() {
      _manualError = null;
      _undone.clear();
    });
    FocusScope.of(context).unfocus();
    unawaited(_stop());
    await ref
        .read(scannerControllerProvider.notifier)
        .submit(code, force: true);
  }

  void _next() {
    _manual.clear();
    setState(() {
      _manualError = null;
      _undone.clear();
    });
    ref.read(scannerControllerProvider.notifier).reset();
    unawaited(_start());
  }

  @override
  Widget build(BuildContext context) {
    final scan = ref.watch(scannerControllerProvider);
    ref.listen<ScanState>(scannerControllerProvider, (_, next) {
      if (next is ScanCompleted) {
        unawaited(_stop());
        unawaited(
          next.result.outcome.allowsEntry
              ? HapticFeedback.lightImpact()
              : HapticFeedback.vibrate(),
        );
      }
    });
    final idle = scan is ScanIdle;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          context.tr('Ready to scan'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          context.tr('Position the ticket QR code inside the frame.'),
          style: const TextStyle(color: Brand.muted),
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            height: 240,
            child: ColoredBox(
              color: Brand.ink,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MobileScanner(
                    controller: _camera,
                    onDetect: (capture) {
                      if (!idle || !_foreground) return;
                      for (final barcode in capture.barcodes) {
                        final code = barcode.rawValue;
                        if (code != null && code.isNotEmpty) {
                          unawaited(_submit(code));
                          break;
                        }
                      }
                    },
                    errorBuilder: (_, _) => _cameraError(),
                  ),
                  if (_cameraFailed) _cameraError(),
                  if (!_cameraFailed && idle)
                    IgnorePointer(
                      child: Center(
                        child: Container(
                          width: 180,
                          height: 180,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Brand.warmOrange,
                              width: 3,
                            ),
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),
                    ),
                  if (!idle)
                    ColoredBox(
                      color: Brand.ink,
                      child: Center(
                        child: Icon(
                          scan is ScanVerifying
                              ? Icons.hourglass_top
                              : Icons.qr_code_2,
                          color: Colors.white,
                          size: 64,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        ValueListenableBuilder<MobileScannerState>(
          valueListenable: _camera,
          builder: (context, camera, _) => Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: context.tr('Toggle torch'),
                onPressed:
                    idle &&
                        camera.isRunning &&
                        camera.torchState != TorchState.unavailable
                    ? () async {
                        try {
                          await _camera.toggleTorch();
                        } on Object {
                          /* Unsupported hardware. */
                        }
                      }
                    : null,
                icon: Icon(
                  camera.torchState == TorchState.on
                      ? Icons.flash_on
                      : Icons.flash_off,
                ),
              ),
              IconButton(
                tooltip: context.tr('Switch camera'),
                onPressed: idle && camera.isRunning
                    ? () async {
                        try {
                          await _camera.switchCamera();
                        } on Object {
                          /* Simulator may not expose a second camera. */
                        }
                      }
                    : null,
                icon: const Icon(Icons.cameraswitch_outlined),
              ),
            ],
          ),
        ),
        if (scan is ScanVerifying) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
          Text(context.tr('Verifying…')),
        ],
        if (scan is ScanCompleted) _result(scan.result),
        if (idle) ...[
          const SizedBox(height: 12),
          Text(
            context.tr('Manual entry'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _manual,
            autocorrect: false,
            textInputAction: TextInputAction.go,
            decoration: InputDecoration(
              labelText: context.tr(
                Env.useStubData
                    ? 'Ticket code'
                    : 'Full QR text (starts with T1.)',
              ),
              errorText: _manualError,
              hintText: 'BF-1001',
              prefixIcon: const Icon(Icons.confirmation_number_outlined),
            ),
            onSubmitted: _submit,
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => _submit(_manual.text),
            child: Text(context.tr('Verify code')),
          ),
        ],
      ],
    );
  }

  Widget _cameraError() => ColoredBox(
    color: Brand.ink,
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              color: Colors.white,
              size: 32,
            ),
            const SizedBox(height: 8),
            Text(
              context.tr(
                'Camera unavailable. Use manual entry or retry camera access.',
              ),
              style: const TextStyle(color: Colors.white),
              textAlign: TextAlign.center,
            ),
            Text(
              context.tr(
                'If camera access is denied, enable it in system settings.',
              ),
              style: const TextStyle(color: Colors.white, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            TextButton(
              onPressed: _start,
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: Text(context.tr('Retry camera')),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _result(ScanResult result) {
    final demo = Env.useStubData;
    final event = ref.watch(selectedEventProvider);
    // The ticket this verdict admitted: from the demo store, or built from the
    // server's answer (its id lets us undo through the API).
    AdmissionTicket? ticket;
    if (demo) {
      final matches = ref
          .watch(admissionStoreProvider)
          .tickets
          .where(
            (t) =>
                t.eventId == widget.eventId &&
                (t.id.split(':').last == result.code.toUpperCase() ||
                    (result.code.toUpperCase() == 'TCK-1001' &&
                        t.id.endsWith('BF-1001')) ||
                    t.id == result.code),
          );
      ticket = matches.isEmpty ? null : matches.first;
    } else if (result.outcome.allowsEntry && result.ticketId != null) {
      ticket = AdmissionTicket(
        id: result.ticketId!,
        eventId: widget.eventId,
        name: result.holderName ?? '',
        email: '',
        type: result.ticketType ?? '',
        checkedInAt: result.checkedInAt,
      );
    }
    final reversed =
        result.outcome.allowsEntry &&
        ticket != null &&
        (demo ? !ticket.checkedIn : _undone.contains(ticket.id));
    final canUndo = demo
        ? ref.read(admissionStoreProvider.notifier).canUndo(widget.eventId)
        : (event?.canUndo ?? false);
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    reversed
                        ? Icons.undo
                        : result.outcome.allowsEntry
                        ? Icons.check_circle
                        : result.outcome == ScanOutcome.offline
                        ? Icons.wifi_off
                        : Icons.block,
                    size: 40,
                    color: result.outcome.allowsEntry
                        ? Brand.success
                        : Brand.reject,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.tr(
                      reversed
                          ? 'Check-in reversed'
                          : scanHeadline(result.outcome),
                    ),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(
                    context.tr(
                      reversed
                          ? 'Not checked in'
                          : result.outcome.allowsEntry
                          ? (demo
                                ? 'Demo check-in recorded'
                                : 'Check-in recorded')
                          : _checkIncomplete(result.outcome)
                          ? 'No admission recorded'
                          : 'Do not admit',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  SelectableText(result.code),
                  if (result.holderName != null) Text(result.holderName!),
                  if (result.ticketType != null) Text(result.ticketType!),
                  if (result.seat != null)
                    Text('${context.tr('Seat')}: ${result.seat}'),
                  if (result.checkedInAt != null && !reversed)
                    Text(eventDate(result.checkedInAt!)),
                  if (_checkIncomplete(result.outcome))
                    Text(context.tr(result.message)),
                  if (!demo &&
                      result.outcome == ScanOutcome.invalid &&
                      !result.code.startsWith('T1.'))
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        context.tr(
                          'This looks like the short ticket code. Check-in needs the full QR text, which starts with T1.',
                        ),
                        style: const TextStyle(color: Brand.muted),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _next,
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(context.tr('Scan next ticket')),
          ),
          if (result.outcome.allowsEntry &&
              ticket != null &&
              !reversed &&
              canUndo)
            TextButton.icon(
              onPressed: () async {
                final t = ticket!;
                if (await reverseTicket(context, ref, t) && mounted) {
                  setState(() => _undone.add(t.id));
                }
              },
              icon: const Icon(Icons.undo),
              label: Text(context.tr('Undo')),
            ),
        ],
      ),
    );
  }
}
