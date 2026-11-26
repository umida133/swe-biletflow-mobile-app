import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/attendee/data/catalog_repository.dart';
import 'package:biletflow/features/attendee/domain/campaign_link.dart';

/// Bottom sheet: paste a promo link / token or scan its QR, then open the
/// event with the campaign token attached.
class CampaignLinkSheet extends StatefulWidget {
  const CampaignLinkSheet({required this.repository, super.key});

  final CatalogRepository repository;

  @override
  State<CampaignLinkSheet> createState() => _CampaignLinkSheetState();
}

class _CampaignLinkSheetState extends State<CampaignLinkSheet> {
  final _text = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit(String raw) async {
    final token = campaignTokenFromText(raw);
    if (token == null) {
      setState(() => _error = 'This is not a valid promo link.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final link = await widget.repository.resolveCampaign(token);
      if (!mounted) return;
      final path =
          '${AppRoutes.event(link.eventId)}?c=${Uri.encodeQueryComponent(token)}';
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      unawaited(router.push(path));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.code == 'campaign_not_found' || e.statusCode == 404
            ? 'This promo link is invalid or has expired.'
            : e.message;
      });
    }
  }

  Future<void> _scan() async {
    final raw = await showDialog<String>(
      context: context,
      builder: (_) => const CampaignScanDialog(),
    );
    if (raw == null || !mounted) return;
    _text.text = raw;
    await _submit(raw);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('Promo link or QR'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            keyboardType: TextInputType.url,
            onSubmitted: _busy ? null : _submit,
            decoration: InputDecoration(
              labelText: context.tr('Promo link or code'),
              hintText: context.tr('Paste a promo link or code'),
              errorText: _error == null ? null : context.tr(_error!),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : () => _submit(_text.text),
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(context.tr('Open link')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _scan,
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(context.tr('Scan QR')),
          ),
        ],
      ),
    );
  }
}

/// Camera dialog that pops with the first QR text it reads.
class CampaignScanDialog extends StatefulWidget {
  const CampaignScanDialog({super.key});

  @override
  State<CampaignScanDialog> createState() => _CampaignScanDialogState();
}

class _CampaignScanDialogState extends State<CampaignScanDialog> {
  final _camera = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _done = false;

  @override
  void dispose() {
    unawaited(_camera.dispose());
    super.dispose();
  }

  Widget _failed(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        context.tr('Camera is not available. Paste the link instead.'),
        textAlign: TextAlign.center,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr('Scan a promo QR')),
      content: SizedBox(
        width: 280,
        height: 280,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: MobileScanner(
            controller: _camera,
            onDetect: (capture) {
              if (_done) return;
              for (final b in capture.barcodes) {
                final v = b.rawValue;
                if (v != null && v.isNotEmpty) {
                  _done = true;
                  Navigator.of(context).pop(v);
                  break;
                }
              }
            },
            errorBuilder: (_, _) => _failed(context),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.tr('Cancel')),
        ),
      ],
    );
  }
}
