import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/features/account/data/notifications_repository.dart';

/// Unread notification count for the shell badge, taken from the backend
/// total of the `unread=true` filter, refreshed every minute. Any failure (offline, signed out) simply
/// hides the badge.
final unreadNotificationsProvider = FutureProvider.autoDispose<int>((
  ref,
) async {
  // New replies and status changes arrive while the app is open: re-check
  // every minute.
  final timer = Timer(const Duration(minutes: 1), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  try {
    final page = await ref
        .watch(notificationsRepositoryProvider)
        .list(limit: 1, unread: true);
    return page.total;
  } on Object {
    return 0;
  }
});
