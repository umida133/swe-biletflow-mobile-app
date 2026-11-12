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
        venue: 'Hall A · Almaty',
        address: 'Abay Avenue 90, Almaty',
        startsAt: now.subtract(const Duration(hours: 1)),
        ticketsIssued: 5,
        ticketsCheckedIn: 1,
      ),
      Event(
        id: 'evt-002',
        name: 'Tech Summit — Day 2',
        venue: 'Main Auditorium',
        startsAt: now.add(const Duration(days: 1, hours: 2)),
        phase: EventPhase.upcoming,
        address: 'Mangilik El Avenue 55, Astana',
        ticketsIssued: 5,
        ticketsCheckedIn: 1,
      ),
      Event(
        id: 'evt-003',
        name: 'Open-Air Jazz',
        venue: 'Riverside Stage',
        startsAt: now.subtract(const Duration(days: 4)),
        phase: EventPhase.completed,
        ticketsIssued: 5,
        ticketsCheckedIn: 1,
      ),
      Event(
        id: 'evt-004',
        name: 'Campus Makers Meetup',
        venue: 'Student Hub · Almaty',
        startsAt: now.add(const Duration(days: 3)),
        phase: EventPhase.cancelled,
        ticketsIssued: 5,
        ticketsCheckedIn: 1,
      ),
    ];
  }
}

final eventRepositoryProvider = Provider<EventRepository>((ref) {
  return EventRepository(ref.watch(apiClientProvider));
});
