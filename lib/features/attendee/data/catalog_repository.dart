import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/attendee/domain/event_models.dart';

/// Public catalog: events, ticket types and promo quotes.
class CatalogRepository {
  const CatalogRepository(this._dio);

  final Dio _dio;

  Future<Paged<EventSummary>> events({
    String? query,
    String? category,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/events',
    EventSummary.fromJson,
    query: {
      'limit': limit,
      'offset': offset,
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      'category': ?category,
    },
  );

  Future<EventDetail> event(String id) async =>
      EventDetail.fromJson(await _dio.getMap('/events/$id'));

  Future<List<TicketType>> ticketTypes(String eventId) async => [
    for (final j in await _dio.getList('/events/$eventId/ticket-types'))
      TicketType.fromJson(j),
  ];

  /// `POST /promo/validate`. Rejections come back as `valid: false` with an
  /// `error_code`, not as an HTTP error.
  Future<PromoQuote> validatePromo({
    required String eventId,
    required String code,
    required Map<String, int> quantities,
  }) async => PromoQuote.fromJson(
    await _dio.postMap(
      '/promo/validate',
      body: {
        'event_id': eventId,
        'code': code,
        'items': [
          for (final e in quantities.entries)
            {'ticket_type_id': e.key, 'quantity': e.value},
        ],
      },
    ),
  );
}

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => CatalogRepository(ref.watch(apiClientProvider)),
);
