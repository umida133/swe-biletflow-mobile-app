import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/core/router/app_routes.dart';
import 'package:biletflow/features/attendee/data/catalog_repository.dart';
import 'package:biletflow/features/attendee/data/tickets_repository.dart';
import 'package:biletflow/features/attendee/domain/event_models.dart';
import 'package:biletflow/features/attendee/domain/ticket_models.dart';
import 'package:biletflow/features/attendee/presentation/widgets/calendar_buttons.dart';
import 'package:biletflow/features/attendee/presentation/widgets/status_pills.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

final ticketProvider = FutureProvider.autoDispose.family<Ticket, String>(
  (ref, id) => ref.watch(ticketsRepositoryProvider).get(id),
);

/// Calendar links of a ticket's event; the ticket itself carries none.
final _ticketCalendarProvider = FutureProvider.autoDispose
    .family<CalendarLinks, String>(
      (ref, eventId) async =>
          (await ref.watch(catalogRepositoryProvider).event(eventId))
              .calendarLinks,
    );

/// A ticket with its entry QR drawn locally from `qr_payload`.
class TicketDetailScreen extends ConsumerWidget {
  const TicketDetailScreen({required this.ticketId, super.key});

  final String ticketId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ticket = ref.watch(ticketProvider(ticketId));
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Ticket'))),
      body: AsyncBody<Ticket>(
        value: ticket,
        onRetry: () => ref.invalidate(ticketProvider(ticketId)),
        builder: (context, t) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(ticketProvider(ticketId)),
          child: _TicketBody(ticket: t),
        ),
      ),
    );
  }
}

class _TicketBody extends ConsumerStatefulWidget {
  const _TicketBody({required this.ticket});

  final Ticket ticket;

  @override
  ConsumerState<_TicketBody> createState() => _TicketBodyState();
}

class _TicketBodyState extends ConsumerState<_TicketBody> {
  bool _busy = false;

  Ticket get ticket => widget.ticket;

  /// Fetches the PDF, then hands it to [deliver] (share/save or print).
  Future<void> _pdf(Future<void> Function(Uint8List bytes) deliver) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = Uint8List.fromList(
        await ref.read(ticketsRepositoryProvider).pdf(ticket.id),
      );
      await deliver(bytes);
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } on Object catch (_) {
      if (mounted) showError(context, 'Could not prepare the PDF.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _pdfActions(BuildContext context) {
    if (ticket.isWithdrawn) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          context.tr('PDF is not available for cancelled or refunded tickets.'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }
    const spinner = SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () => _pdf(
                      (bytes) => Printing.sharePdf(
                        bytes: bytes,
                        filename: 'ticket-${ticket.ticketCode}.pdf',
                      ),
                    ),
              icon: _busy ? spinner : const Icon(Icons.picture_as_pdf_outlined),
              label: Text(context.tr('Download PDF')),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : () => _pdf(
                    (bytes) async => Printing.layoutPdf(
                      name: 'ticket-${ticket.ticketCode}.pdf',
                      onLayout: (_) async => bytes,
                    ),
                  ),
            icon: const Icon(Icons.print_outlined),
            label: Text(context.tr('Print')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = ticket;
    final calendar = ref.watch(_ticketCalendarProvider(t.event.id));
    final banner = switch (t.status) {
      'checked_in' => (
        'Checked in${t.checkedInAt == null ? '' : ' ${formatDateTime(t.checkedInAt!, t.event.timezone)}'}',
        'This ticket has already been used for entry.',
        PillTone.info,
      ),
      'cancelled' => (
        'This ticket was cancelled',
        'It can’t be used for entry and its QR code has been withdrawn.',
        PillTone.danger,
      ),
      'refunded' => (
        'This ticket was refunded',
        'It can’t be used for entry and its QR code has been withdrawn.',
        PillTone.danger,
      ),
      _ => null,
    };
    final dimmed = t.status != 'valid';
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(t.event.title, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 6),
        Row(
          children: [
            TicketStatusPill(t.status),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                formatDateTime(t.event.startsAt, t.event.timezone),
                style: const TextStyle(color: Brand.muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (banner != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: banner.$3 == PillTone.danger
                  ? Brand.dangerSoft
                  : Brand.infoSoft,
              borderRadius: BorderRadius.circular(Brand.radiusSm),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  banner.$1.startsWith('Checked in')
                      ? banner.$1.replaceFirst(
                          'Checked in',
                          context.tr('Checked in'),
                        )
                      : context.tr(banner.$1),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(context.tr(banner.$2)),
              ],
            ),
          ),
        Center(
          child: Opacity(
            opacity: dimmed ? 0.25 : 1,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(Brand.radiusLg),
                border: Border.all(color: Brand.border),
              ),
              child: Semantics(
                label:
                    '${context.tr('Entry QR code for ticket')} ${t.ticketCode}',
                child: QrImageView(
                  data: t.qrPayload,
                  size: 260,
                  backgroundColor: Colors.white,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          context.tr(
            'Show this at the entrance. One entry per ticket. Raise your screen brightness for faster scanning.',
          ),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        // The QR holds a long signed text. Show only its start, ending in an
        // ellipsis, so nobody mistakes the preview for the whole code.
        Center(
          child: InkWell(
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: t.qrPayload));
              if (context.mounted) showMessage(context, 'QR text copied.');
            },
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                '${t.qrPayload.substring(0, t.qrPayload.length < 14 ? t.qrPayload.length : 14)}…',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontFamily: 'monospace',
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ),
        ),
        Center(
          child: TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: t.qrPayload));
              if (context.mounted) showMessage(context, 'QR text copied.');
            },
            icon: const Icon(Icons.copy, size: 18),
            label: Text(context.tr('Copy full QR text')),
          ),
        ),
        Center(
          child: Text(
            '${context.tr('Ticket no.')} ${t.ticketCode}',
            style: theme.textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: 4),
        InfoCard(
          child: Column(
            children: [
              InfoRow(context.tr('Attendee'), t.attendeeName),
              InfoRow(context.tr('Email'), t.attendeeEmail),
              InfoRow(context.tr('Ticket type'), t.ticketTypeName),
              if (t.seatLabel(context.tr) != null)
                InfoRow(context.tr('Seat'), t.seatLabel(context.tr)!),
              InfoRow(
                context.tr('When'),
                formatDateTime(t.event.startsAt, t.event.timezone),
              ),
              if (t.event.locationName != null)
                InfoRow(
                  context.tr('Where'),
                  [
                    t.event.locationName!,
                    if (t.event.locationAddress != null)
                      t.event.locationAddress!,
                  ].join(', '),
                ),
            ],
          ),
        ),
        _pdfActions(context),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => context.push(AppRoutes.event(t.event.id)),
          icon: const Icon(Icons.event_outlined),
          label: Text(context.tr('View event')),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => context.push(AppRoutes.order(t.orderId)),
          icon: const Icon(Icons.receipt_long_outlined),
          label: Text(context.tr('View order')),
        ),
        if (!t.isWithdrawn)
          calendar.maybeWhen(
            data: (links) => links.isEmpty
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionTitle(context.tr('Add to calendar')),
                      CalendarButtons(links: links),
                    ],
                  ),
            orElse: () => const SizedBox.shrink(),
          ),
        const SizedBox(height: 12),
        Center(
          child: TextButton.icon(
            onPressed: () => context.push(
              '${AppRoutes.supportNew}?event=${t.event.id}&ticket=${t.id}'
              '&kind=attendee&about=${Uri.encodeQueryComponent(t.event.title)}',
            ),
            icon: const Icon(Icons.help_outline, size: 18),
            label: Text(context.tr('Need help?')),
          ),
        ),
      ],
    );
  }
}
