import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/organizer/domain/analytics_query.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Every block of [EventAnalytics]: capacity, revenue, sales over time,
/// attendance, and the ticket type and campaign breakdowns.
class AnalyticsPanel extends StatelessWidget {
  const AnalyticsPanel({
    required this.analytics,
    required this.timezone,
    required this.bucket,
    required this.onBucketChanged,
    super.key,
  });

  final EventAnalytics analytics;
  final String timezone;
  final SalesBucket bucket;
  final ValueChanged<SalesBucket> onBucketChanged;

  @override
  Widget build(BuildContext context) {
    final a = analytics;
    final cur = a.revenue.currency;
    String money(int v) => formatMoney(v, currency: cur, free: '0 ₸');
    final textTheme = Theme.of(context).textTheme;
    final maxSold = a.byTicketType.fold<int>(
      1,
      (m, t) => t.sold > m ? t.sold : m,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${a.sold} / ${a.capacity} ${context.tr('tickets sold')}',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Bar(fraction: a.capacity == 0 ? 0 : a.sold / a.capacity),
              const SizedBox(height: 8),
              Text(
                '${a.soldPercent.toStringAsFixed(1)}% ${context.tr('sold')} · ${context.tr('Reserved')}: ${a.reserved} · ${context.tr('Remaining')}: ${a.remaining}',
                style: const TextStyle(color: Brand.muted),
              ),
            ],
          ),
        ),
        InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr('Revenue'),
                      style: textTheme.titleMedium,
                    ),
                  ),
                  if (a.revenue.isSimulated)
                    StatusPill(context.tr('Simulated'), tone: PillTone.warning),
                ],
              ),
              InfoRow(context.tr('Gross'), money(a.revenue.grossMinor)),
              InfoRow(context.tr('Discounts'), money(a.revenue.discountsMinor)),
              InfoRow(context.tr('Refunds'), money(a.revenue.refundsMinor)),
              InfoRow(context.tr('Net'), money(a.revenue.netMinor)),
              if (a.revenue.isSimulated)
                Text(
                  context.tr('Test money: no real payments are processed.'),
                  style: const TextStyle(color: Brand.muted, fontSize: 12),
                ),
            ],
          ),
        ),
        InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('Sales over time'), style: textTheme.titleMedium),
              const SizedBox(height: 8),
              SegmentedButton<SalesBucket>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: SalesBucket.day,
                    label: Text(context.tr('By day')),
                  ),
                  ButtonSegment(
                    value: SalesBucket.hour,
                    label: Text(context.tr('By hour')),
                  ),
                ],
                selected: {bucket},
                onSelectionChanged: (s) => onBucketChanged(s.single),
              ),
              const SizedBox(height: 12),
              SalesChart(
                points: a.salesOverTime,
                bucket: bucket,
                timezone: timezone,
              ),
            ],
          ),
        ),
        InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('Check-in'), style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Bar(fraction: a.issued == 0 ? 0 : a.checkedIn / a.issued),
              const SizedBox(height: 8),
              Text(
                '${a.checkedIn} / ${a.issued} ${context.tr('checked in')} (${a.checkedInPercent.toStringAsFixed(0)}%)',
                style: const TextStyle(color: Brand.muted),
              ),
              if (a.noShowPercent != null)
                Text(
                  '${context.tr('No-shows')}: ${a.noShowPercent!.toStringAsFixed(0)}%',
                  style: const TextStyle(color: Brand.muted),
                ),
            ],
          ),
        ),
        if (a.byTicketType.isNotEmpty)
          InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('Sales by ticket type'),
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                for (final t in a.byTicketType)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(t.name)),
                            Text(
                              '${t.sold} · ${money(t.revenueMinor)}',
                              style: const TextStyle(color: Brand.muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Bar(fraction: t.sold / maxSold),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (a.byCampaign.isNotEmpty)
          InfoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('Sales by campaign'),
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                for (final c in a.byCampaign)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${c.name} · ${c.code}'),
                        Text(
                          '${context.tr('Redemptions')}: ${c.redemptions} · ${context.tr('Discounts')}: ${money(c.discountMinor)} · ${context.tr('Revenue')}: ${money(c.revenueMinor)}',
                          style: const TextStyle(
                            color: Brand.muted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Tickets per [bucket] as bars drawn on a canvas, with axis labels and a
/// text summary for screen readers.
class SalesChart extends StatelessWidget {
  const SalesChart({
    required this.points,
    required this.bucket,
    required this.timezone,
    super.key,
  });

  final List<SalesPoint> points;
  final SalesBucket bucket;
  final String timezone;

  String _label(SalesPoint p) {
    final day = formatDate(p.bucketStart, timezone).substring(0, 5);
    return bucket == SalesBucket.hour
        ? '$day ${formatTime(p.bucketStart, timezone)}'
        : day;
  }

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return Text(
        context.tr('No sales in this period.'),
        style: const TextStyle(color: Brand.muted),
      );
    }
    final total = points.fold<int>(0, (s, p) => s + p.tickets);
    final peak = points.reduce((a, b) => b.tickets > a.tickets ? b : a);
    final summary =
        '$total ${context.tr('tickets sold')} · ${context.tr('Peak')}: ${peak.tickets} (${_label(peak)})';
    const axisStyle = TextStyle(color: Brand.muted, fontSize: 11);
    return Semantics(
      container: true,
      label: '${context.tr('Sales over time')}: $summary',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(summary, style: const TextStyle(color: Brand.muted)),
            const SizedBox(height: 8),
            SizedBox(
              height: 140,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 32,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('${peak.tickets}', style: axisStyle),
                        const Text('0', style: axisStyle),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: CustomPaint(
                      painter: _BarsPainter(
                        values: [for (final p in points) p.tickets],
                        max: peak.tickets,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 38),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_label(points.first), style: axisStyle),
                  if (points.length > 1)
                    Text(_label(points.last), style: axisStyle),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  const _BarsPainter({required this.values, required this.max});

  final List<int> values;
  final int max;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = Brand.border
      ..strokeWidth = 1;
    canvas
      ..drawLine(Offset.zero, Offset(size.width, 0), grid)
      ..drawLine(Offset(0, size.height), Offset(size.width, size.height), grid);
    if (max <= 0) return;
    final slot = size.width / values.length;
    final barWidth = math.max(2.0, slot * 0.7);
    final paint = Paint()..color = Brand.accentStrong;
    for (var i = 0; i < values.length; i++) {
      final h = size.height * values[i] / max;
      if (h <= 0) continue;
      final x = slot * i + (slot - barWidth) / 2;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, size.height - h, barWidth, h),
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.max != max || !listEquals(old.values, values);
}

/// A horizontal progress bar drawn with containers.
class Bar extends StatelessWidget {
  const Bar({required this.fraction, super.key});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    final f = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 10,
        color: Brand.pale,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: f,
          child: Container(
            decoration: const BoxDecoration(gradient: Brand.gradient),
          ),
        ),
      ),
    );
  }
}
