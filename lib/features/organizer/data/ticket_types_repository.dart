import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';

class TicketTypesRepository {
  TicketTypesRepository(this._dio);

  final Dio _dio;

  Future<List<OrganizerTicketType>> list(String eventId) async => [
    for (final json in await _dio.getList('/events/$eventId/ticket-types'))
      OrganizerTicketType.fromJson(json),
  ];

  Future<OrganizerTicketType> create(String eventId, TicketTypeDraft d) async =>
      OrganizerTicketType.fromJson(
        await _dio.postMap(
          '/events/$eventId/ticket-types',
          body: {
            'name': d.name,
            'description': d.description,
            'kind': d.kind,
            'price_minor': d.priceMinor,
            'quantity_total': d.quantityTotal,
            'max_per_order': d.maxPerOrder,
            'sales_start_at': d.salesStartAt == null
                ? null
                : isoUtc(d.salesStartAt!),
            'sales_end_at': d.salesEndAt == null ? null : isoUtc(d.salesEndAt!),
            'is_hidden': d.isHidden,
          },
        ),
      );

  /// PATCH cannot change `kind` or visibility (see [setHidden]).
  Future<OrganizerTicketType> update(String id, TicketTypeDraft d) async =>
      OrganizerTicketType.fromJson(
        await _dio.patchMap(
          '/ticket-types/$id',
          body: {
            'name': d.name,
            'description': d.description,
            'price_minor': d.priceMinor,
            'quantity_total': d.quantityTotal,
            'max_per_order': d.maxPerOrder,
            'sales_start_at': d.salesStartAt == null
                ? null
                : isoUtc(d.salesStartAt!),
            'sales_end_at': d.salesEndAt == null ? null : isoUtc(d.salesEndAt!),
          },
        ),
      );

  Future<OrganizerTicketType> setHidden(
    String id, {
    required bool hidden,
  }) async => OrganizerTicketType.fromJson(
    await _dio.postMap('/ticket-types/$id/${hidden ? 'hide' : 'unhide'}'),
  );

  Future<void> delete(String id) => _dio.deleteVoid('/ticket-types/$id');
}

final ticketTypesRepositoryProvider = Provider<TicketTypesRepository>(
  (ref) => TicketTypesRepository(ref.watch(apiClientProvider)),
);
