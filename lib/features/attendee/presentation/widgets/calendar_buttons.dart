import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/attendee/domain/event_models.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// "Add to calendar" links from the event's `calendar_links`.
class CalendarButtons extends StatelessWidget {
  const CalendarButtons({required this.links, super.key});

  final CalendarLinks links;

  Future<void> _open(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    final ok =
        uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      showMessage(context, 'Could not open the link.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) return const SizedBox.shrink();
    Widget button(String label, String? url, IconData icon) => url == null
        ? const SizedBox.shrink()
        : OutlinedButton.icon(
            onPressed: () => _open(context, url),
            icon: Icon(icon, size: 18),
            label: Text(context.tr(label)),
          );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        button('Google Calendar', links.google, Icons.event_outlined),
        button('Outlook', links.outlook, Icons.event_available_outlined),
        button('Download .ics', links.ics, Icons.download_outlined),
      ],
    );
  }
}
