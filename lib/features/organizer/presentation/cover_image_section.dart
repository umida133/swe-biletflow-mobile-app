import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/features/organizer/data/organizer_events_repository.dart';
import 'package:biletflow/features/organizer/domain/cover_image.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';
import 'package:biletflow/features/organizer/presentation/organizer_providers.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// A cover picture; a placeholder stands in when it cannot be loaded.
class CoverImage extends StatelessWidget {
  const CoverImage({required this.url, this.height = 180, super.key});

  final String url;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(Brand.radiusSm),
    child: Image.network(
      url,
      height: height,
      width: double.infinity,
      fit: BoxFit.cover,
      semanticLabel: context.tr('Cover image'),
      errorBuilder: (context, error, stack) => Container(
        height: height,
        width: double.infinity,
        color: Brand.pale,
        child: const Icon(Icons.broken_image_outlined, color: Brand.muted),
      ),
    ),
  );
}

/// The event's cover with upload, replace and remove actions. Cancelled events
/// cannot be changed, so they only show the picture.
class CoverImageSection extends ConsumerStatefulWidget {
  const CoverImageSection({required this.event, super.key});

  final OrganizerEvent event;

  @override
  ConsumerState<CoverImageSection> createState() => _CoverImageSectionState();
}

class _CoverImageSectionState extends ConsumerState<CoverImageSection>
    with AutomaticKeepAliveClientMixin {
  bool _busy = false;

  // Scrolling away must not drop an upload that is still running.
  @override
  bool get wantKeepAlive => _busy;

  void _setBusy(bool busy) {
    setState(() => _busy = busy);
    updateKeepAlive();
  }

  Future<void> _upload() async {
    _setBusy(true);
    try {
      final bytes = await ref.read(coverPickerProvider)();
      if (bytes == null || !mounted) return;
      final problem = coverImageProblem(bytes);
      if (problem != null) {
        showMessage(context, problem);
        return;
      }
      await ref
          .read(organizerEventsRepositoryProvider)
          .uploadCover(widget.event.id, bytes, coverFormatOf(bytes)!);
      if (!mounted) return;
      ref.invalidate(organizerEventProvider(widget.event.id));
      showMessage(context, 'Cover image updated.');
    } on Object catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) _setBusy(false);
    }
  }

  Future<void> _remove() async {
    final ok = await confirmDialog(
      context,
      title: 'Remove the cover image?',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !mounted) return;
    _setBusy(true);
    try {
      await ref
          .read(organizerEventsRepositoryProvider)
          .removeCover(widget.event.id);
      if (!mounted) return;
      ref.invalidate(organizerEventProvider(widget.event.id));
      showMessage(context, 'Cover image removed.');
    } on Object catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) _setBusy(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final url = widget.event.coverImageUrl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (url != null) CoverImage(url: url),
        if (!widget.event.isCancelled) ...[
          if (url != null) const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : _upload,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.image_outlined),
                label: Text(
                  context.tr(url == null ? 'Add cover image' : 'Replace image'),
                ),
              ),
              if (url != null)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Brand.danger),
                  onPressed: _busy ? null : _remove,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(context.tr('Remove image')),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            context.tr('JPEG, PNG or WebP, up to 5 MB.'),
            style: const TextStyle(color: Brand.muted, fontSize: 13),
          ),
        ],
      ],
    );
  }
}
