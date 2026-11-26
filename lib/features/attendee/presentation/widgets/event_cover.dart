import 'package:flutter/material.dart';

import 'package:biletflow/core/design/app_theme.dart';

/// An event's cover image in a fixed 16:9 box, so nothing moves while it
/// loads. A placeholder stands in until then, and stays if loading fails.
class EventCover extends StatelessWidget {
  const EventCover(this.url, {super.key});

  final String url;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 16 / 9,
    child: Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      excludeFromSemantics: true,
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const _Placeholder(
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
      errorBuilder: (context, _, _) => const _Placeholder(
        child: Icon(Icons.image_not_supported_outlined, color: Brand.muted),
      ),
    ),
  );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Brand.pale,
    child: Center(child: child),
  );
}
