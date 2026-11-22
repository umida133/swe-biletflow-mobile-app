import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/network/api_exception.dart';

/// Renders the three states of an [AsyncValue] consistently.
///
/// Saves every screen from re-implementing the same loading spinner / error
/// text / retry button triad.
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({
    required this.value,
    required this.builder,
    this.onRetry,
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(BuildContext context, T data) builder;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return value.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stackTrace) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (error is ApiException && error.isOffline)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Icon(Icons.wifi_off, size: 40),
              ),
            Text(
              error is ApiException ? error.message : '$error',
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...<Widget>[
              const SizedBox(height: 12),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ],
        ),
      ),
      data: (data) => builder(context, data),
    );
  }
}
