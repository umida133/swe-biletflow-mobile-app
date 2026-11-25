import 'package:flutter/foundation.dart';

import 'package:biletflow/core/network/api_call.dart';

/// Loads a paged backend list and appends further pages on demand.
class PagedController<T> extends ChangeNotifier {
  PagedController(this._fetch);

  final Future<Paged<T>> Function(int offset) _fetch;

  List<T> items = const [];
  bool loading = false;
  bool loadingMore = false;
  bool hasMore = false;
  Object? error;
  bool _disposed = false;
  int _generation = 0;

  Future<void> refresh() async {
    final generation = ++_generation;
    loadingMore = false;
    loading = items.isEmpty;
    error = null;
    notifyListeners();
    try {
      final page = await _fetch(0);
      if (generation != _generation) return;
      items = page.items;
      hasMore = page.hasMore;
    } on Object catch (e) {
      if (generation != _generation) return;
      error = e;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (loadingMore || !hasMore) return;
    final generation = _generation;
    loadingMore = true;
    notifyListeners();
    try {
      final page = await _fetch(items.length);
      if (generation != _generation) return;
      items = [...items, ...page.items];
      hasMore = page.hasMore && page.items.isNotEmpty;
    } on Object catch (e) {
      if (generation != _generation) return;
      error = e;
    }
    loadingMore = false;
    notifyListeners();
  }

  /// Replaces one item in place (e.g. after marking it read).
  void replace(bool Function(T) test, T Function(T) update) {
    items = [for (final i in items) test(i) ? update(i) : i];
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
