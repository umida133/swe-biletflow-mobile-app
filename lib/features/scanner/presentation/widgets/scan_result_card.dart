import 'package:flutter/material.dart';

import 'package:biletflow/features/scanner/domain/scan_result.dart';

/// The verdict for one scanned ticket, colour-coded so door staff can read it
/// at a glance: green lets the holder in, amber and red do not, grey means
/// the check itself did not complete (offline or a server problem).
class ScanResultCard extends StatelessWidget {
  const ScanResultCard({required this.result, super.key});

  final ScanResult result;

  @override
  Widget build(BuildContext context) {
    final style = ScanOutcomeStyle.of(result.outcome);
    final textTheme = Theme.of(context).textTheme;

    return Card(
      color: style.color,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(style.icon, color: Colors.white, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      style.headline,
                      style: textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              if (result.message.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(result.message),
              ],
              const SizedBox(height: 8),
              Text('Code: ${result.code}'),
              if (result.holderName != null)
                Text('Holder: ${result.holderName}'),
              if (result.ticketType != null) Text('Type: ${result.ticketType}'),
              if (result.checkedInAt != null)
                Text('Checked in: ${result.checkedInAt!.toLocal()}'),
            ],
          ),
        ),
      ),
    );
  }
}

/// Headline, icon and colour for each [ScanOutcome].
@immutable
class ScanOutcomeStyle {
  const ScanOutcomeStyle._(this.headline, this.icon, this.color);

  factory ScanOutcomeStyle.of(ScanOutcome outcome) => switch (outcome) {
    ScanOutcome.admitted => const ScanOutcomeStyle._(
      'ADMITTED',
      Icons.check_circle,
      Color(0xFF2E7D32),
    ),
    ScanOutcome.alreadyUsed => const ScanOutcomeStyle._(
      'ALREADY USED',
      Icons.history,
      Color(0xFFE65100),
    ),
    ScanOutcome.invalid => const ScanOutcomeStyle._(
      'INVALID TICKET',
      Icons.cancel,
      Color(0xFFC62828),
    ),
    ScanOutcome.wrongEvent => const ScanOutcomeStyle._(
      'WRONG EVENT',
      Icons.event_busy,
      Color(0xFFC62828),
    ),
    ScanOutcome.cancelled => const ScanOutcomeStyle._(
      'CANCELLED',
      Icons.block,
      Color(0xFFC62828),
    ),
    ScanOutcome.refunded => const ScanOutcomeStyle._(
      'REFUNDED',
      Icons.currency_exchange,
      Color(0xFFC62828),
    ),
    ScanOutcome.campaign => const ScanOutcomeStyle._(
      'NOT A TICKET',
      Icons.campaign,
      Color(0xFFC62828),
    ),
    ScanOutcome.offline => const ScanOutcomeStyle._(
      'NO CONNECTION',
      Icons.wifi_off,
      Color(0xFF546E7A),
    ),
    ScanOutcome.failed => const ScanOutcomeStyle._(
      'CHECK FAILED',
      Icons.error_outline,
      Color(0xFF546E7A),
    ),
  };

  final String headline;
  final IconData icon;
  final Color color;
}
