import 'package:flutter/material.dart';

import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/shared/widgets/ui_kit.dart';

/// Event categories offered by the form (the backend stores lowercase text).
const eventCategories = <String>['music', 'tech', 'arts', 'education', 'sport'];

const eventVisibilities = <String>['public', 'unlisted', 'private'];

String categoryLabel(BuildContext context, String? category) {
  if (category == null || category.isEmpty) return context.tr('Uncategorized');
  final lower = category.toLowerCase();
  final known = eventCategories.contains(lower);
  final cap = lower[0].toUpperCase() + lower.substring(1);
  return known ? context.tr(cap) : category;
}

String visibilityLabel(BuildContext context, String visibility) =>
    switch (visibility) {
      'unlisted' => context.tr('Unlisted'),
      'private' => context.tr('Private'),
      _ => context.tr('Public'),
    };

String visibilityHint(BuildContext context, String visibility) =>
    switch (visibility) {
      'unlisted' => context.tr('Only people with the link can see it.'),
      'private' => context.tr('Only you and your staff can see it.'),
      _ => context.tr('Listed in the catalog for everyone.'),
    };

StatusPill statusPill(BuildContext context, String status) => switch (status) {
  'published' => StatusPill(context.tr('Published'), tone: PillTone.success),
  'cancelled' => StatusPill(context.tr('Cancelled'), tone: PillTone.danger),
  _ => StatusPill(context.tr('Draft'), tone: PillTone.warning),
};

StatusPill? lifecyclePill(BuildContext context, String lifecycle) =>
    switch (lifecycle) {
      'active' => StatusPill(context.tr('Happening now'), tone: PillTone.info),
      'completed' => StatusPill(context.tr('Past'), tone: PillTone.neutral),
      'upcoming' => StatusPill(context.tr('Upcoming'), tone: PillTone.accent),
      _ => null,
    };
