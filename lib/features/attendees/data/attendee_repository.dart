import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/attendees/domain/attendee.dart';

class AttendeeRepository {
  const AttendeeRepository(this._dio, {this.useStubData = true});

  final Dio _dio;

  /// Serve [_stubSearch] instead of calling the backend; see
  /// [Env.useStubData].
  final bool useStubData;

  /// Finds attendees of [eventId] whose name or ticket code contains [query],
  /// via GET /events/{eventId}/attendees?q={query}.
  ///
  /// Throws [ApiException] when the backend cannot be reached or answers with
  /// an error.
  Future<List<Attendee>> search({
    required String eventId,
    required String query,
  }) async {
    if (useStubData) {
      return _stubSearch(query);
    }
    try {
      final response = await _dio.get<List<dynamic>>(
        '/events/$eventId/attendees',
        queryParameters: <String, String>{'q': query},
      );
      return response.data!
          .cast<Map<String, dynamic>>()
          .map(Attendee.fromJson)
          .toList();
    } on DioException catch (error) {
      throw ApiException.unwrap(error);
    }
  }

  /// Filters a fixed guest list so the screen is usable without a backend.
  Future<List<Attendee>> _stubSearch(String query) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));

    final needle = query.trim().toLowerCase();
    return _stubGuests
        .where(
          (a) =>
              a.name.toLowerCase().contains(needle) ||
              a.ticketCode.toLowerCase().contains(needle),
        )
        .toList();
  }
}

const List<Attendee> _stubGuests = <Attendee>[
  Attendee(
    ticketCode: 'TCK-1001',
    name: 'Aigerim Sadykova',
    ticketType: 'General admission',
  ),
  Attendee(ticketCode: 'TCK-1002', name: 'Timur Bekov', ticketType: 'VIP'),
  Attendee(
    ticketCode: 'TCK-1003',
    name: 'Dana Akhmetova',
    ticketType: 'General admission',
  ),
  Attendee(
    ticketCode: 'TCK-USED-1004',
    name: 'Arman Nurlanov',
    ticketType: 'General admission',
    checkedIn: true,
  ),
  Attendee(
    ticketCode: 'TCK-1005',
    name: 'Madina Serikova',
    ticketType: 'Student',
  ),
];

final attendeeRepositoryProvider = Provider<AttendeeRepository>((ref) {
  return AttendeeRepository(
    ref.watch(apiClientProvider),
    useStubData: Env.useStubData,
  );
});
