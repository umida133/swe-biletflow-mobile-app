import 'package:dio/dio.dart';

import 'package:biletflow/core/network/api_exception.dart';

/// Runs [run] and turns any [DioException] into the [ApiException] the UI
/// understands. Every repository method goes through this.
Future<T> guardApi<T>(Future<T> Function() run) async {
  try {
    return await run();
  } on DioException catch (error) {
    throw ApiException.unwrap(error);
  }
}

/// A backend list envelope: `{items, total, limit, offset}`.
class Paged<T> {
  const Paged({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  factory Paged.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parse,
  ) => Paged<T>(
    items: [
      for (final item in (json['items'] as List<dynamic>? ?? const []))
        parse(item as Map<String, dynamic>),
    ],
    total: json['total'] as int? ?? 0,
    limit: json['limit'] as int? ?? 0,
    offset: json['offset'] as int? ?? 0,
  );

  final List<T> items;
  final int total;
  final int limit;
  final int offset;

  bool get hasMore => offset + items.length < total;
}

/// Thin JSON helpers on top of [Dio]; all errors surface as [ApiException].
extension ApiDio on Dio {
  Future<Map<String, dynamic>> getMap(
    String path, {
    Map<String, dynamic>? query,
  }) => guardApi(() async {
    final r = await get<Map<String, dynamic>>(path, queryParameters: query);
    return r.data ?? const {};
  });

  Future<List<Map<String, dynamic>>> getList(
    String path, {
    Map<String, dynamic>? query,
  }) => guardApi(() async {
    final r = await get<List<dynamic>>(path, queryParameters: query);
    return [for (final e in r.data ?? const []) e as Map<String, dynamic>];
  });

  Future<Paged<T>> getPage<T>(
    String path,
    T Function(Map<String, dynamic>) parse, {
    Map<String, dynamic>? query,
  }) async => Paged.fromJson(await getMap(path, query: query), parse);

  Future<Map<String, dynamic>> postMap(String path, {Object? body}) =>
      guardApi(() async {
        final r = await post<Map<String, dynamic>>(path, data: body);
        return r.data ?? const {};
      });

  Future<Map<String, dynamic>> patchMap(String path, {Object? body}) =>
      guardApi(() async {
        final r = await patch<Map<String, dynamic>>(path, data: body);
        return r.data ?? const {};
      });

  /// POST/DELETE calls that answer 204 or whose body is not needed.
  Future<void> postVoid(String path, {Object? body}) =>
      guardApi(() => post<dynamic>(path, data: body));

  Future<void> deleteVoid(String path) => guardApi(() => delete<dynamic>(path));

  /// Binary download, e.g. a QR image or a PDF.
  Future<List<int>> getBytes(String path) => guardApi(() async {
    final r = await get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
    );
    return r.data ?? const [];
  });
}

/// Drops null values so PATCH bodies only carry what the user changed.
Map<String, dynamic> withoutNulls(Map<String, Object?> source) => {
  for (final e in source.entries)
    if (e.value != null) e.key: e.value,
};
