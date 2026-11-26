import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/attendee/domain/ticket_models.dart';

class TicketsRepository {
  const TicketsRepository(this._dio);

  final Dio _dio;

  Future<Paged<Ticket>> mine({
    bool upcomingOnly = false,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/me/tickets',
    Ticket.fromJson,
    query: {
      'limit': limit,
      'offset': offset,
      if (upcomingOnly) 'upcoming': true,
    },
  );

  Future<Ticket> get(String id) async =>
      Ticket.fromJson(await _dio.getMap('/tickets/$id'));

  /// Print-optimised PDF of a ticket (`410` once cancelled or refunded).
  Future<List<int>> pdf(String ticketId) =>
      _dio.getBytes('/tickets/$ticketId/pdf');
}

final ticketsRepositoryProvider = Provider<TicketsRepository>(
  (ref) => TicketsRepository(ref.watch(apiClientProvider)),
);
