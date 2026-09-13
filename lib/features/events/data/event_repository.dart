import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/events/domain/event.dart';

class EventRepository {
  const EventRepository(this._dio);

  // Wired and ready; becomes used the moment the stubbed methods below
  // are swapped for their real requests.
  // ignore: unused_field
  final Dio _dio;

  /// Events the signed-in staff member is assigned to.
  ///
  /// TODO(team): replace with GET /events once the endpoint lands.
  Future<List<Event>> fetchAssignedEvents() async {
    // final response = await _dio.get<List<dynamic>>('/events');
    // return response.data!
    //     .map((e) => Event.fromJson(e as Map<String, dynamic>))
    //     .toList(growable: false);

    await Future<void>.delayed(const Duration(milliseconds: 500));
    final now = DateTime.now();
    return <Event>[
      Event(
        id: 'evt-001',
        name: 'Autumn Indie Night',
        venue: 'Hall A',
        startsAt: now.add(const Duration(hours: 3)),
        ticketsIssued: 480,
        ticketsCheckedIn: 112,
      ),
      Event(
        id: 'evt-002',
        name: 'Tech Summit — Day 2',
        venue: 'Main Auditorium',
        startsAt: now.add(const Duration(days: 1, hours: 2)),
        ticketsIssued: 1250,
        ticketsCheckedIn: 0,
      ),
      Event(
        id: 'evt-003',
        name: 'Open-Air Jazz',
        venue: 'Riverside Stage',
        startsAt: now.add(const Duration(days: 4)),
        ticketsIssued: 2100,
        ticketsCheckedIn: 0,
      ),
    ];
  }
}

final eventRepositoryProvider = Provider<EventRepository>((ref) {
  return EventRepository(ref.watch(apiClientProvider));
});
