import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/attendee/domain/seat_models.dart';

class SeatingRepository {
  const SeatingRepository(this._dio);

  final Dio _dio;

  Future<SeatMap> seatMap(String eventId) async =>
      SeatMap.fromJson(await _dio.getMap('/events/$eventId/seatmap'));

  /// Holds [seatIds] for the signed-in user; the order is preserved.
  Future<List<SeatHold>> hold(String eventId, List<String> seatIds) async {
    final holds = await guardApi(() async {
      final r = await _dio.post<List<dynamic>>(
        '/events/$eventId/seat-holds',
        data: {'seat_ids': seatIds},
      );
      return [
        for (final j in r.data ?? const [])
          SeatHold.fromJson(j as Map<String, dynamic>),
      ];
    });
    final bySeat = {for (final h in holds) h.seatId: h};
    return [for (final id in seatIds) ?bySeat[id]];
  }

  Future<void> release(String holdId) => _dio.deleteVoid('/seat-holds/$holdId');
}

final seatingRepositoryProvider = Provider<SeatingRepository>(
  (ref) => SeatingRepository(ref.watch(apiClientProvider)),
);
