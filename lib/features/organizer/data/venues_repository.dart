import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/organizer/domain/venue_models.dart';

/// The predefined halls an assigned-seating event can use (read only).
class VenuesRepository {
  VenuesRepository(this._dio);

  final Dio _dio;

  /// [query] is matched against the hall name and city.
  Future<Paged<VenueSummary>> list({
    String? query,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/venues',
    VenueSummary.fromJson,
    query: withoutNulls({
      'q': (query == null || query.trim().isEmpty) ? null : query.trim(),
      'limit': limit,
      'offset': offset,
    }),
  );

  Future<VenueDetail> get(String id) async =>
      VenueDetail.fromJson(await _dio.getMap('/venues/$id'));
}

final venuesRepositoryProvider = Provider<VenuesRepository>(
  (ref) => VenuesRepository(ref.watch(apiClientProvider)),
);
