import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/events/domain/event.dart';

/// Events the signed-in staff member can scan for.
abstract interface class EventRepository {
  factory EventRepository(Dio dio, {bool useStubData = true}) =>
      useStubData ? const DemoEventRepository() : LiveEventRepository(dio);

  Future<List<Event>> fetchAssignedEvents();
}

class LiveEventRepository implements EventRepository {
  const LiveEventRepository(this._dio);

  final Dio _dio;

  /// `GET /me/assigned-events`: events where this user is an Event Admin.
  @override
  Future<List<Event>> fetchAssignedEvents() async => [
    for (final json in await _dio.getList('/me/assigned-events'))
      Event.fromJson(json),
  ];
}

class DemoEventRepository implements EventRepository {
  const DemoEventRepository();

  @override
  Future<List<Event>> fetchAssignedEvents() async {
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
        canUndo: false,
      ),
      Event(
        id: 'evt-003',
        name: 'Open-Air Jazz',
        venue: 'Riverside Stage',
        startsAt: now.subtract(const Duration(days: 4)),
        phase: EventPhase.completed,
        ticketsIssued: 5,
        ticketsCheckedIn: 1,
        canCheckIn: false,
        canUndo: false,
      ),
      Event(
        id: 'evt-004',
        name: 'Campus Makers Meetup',
        venue: 'Student Hub · Almaty',
        startsAt: now.add(const Duration(days: 3)),
        phase: EventPhase.cancelled,
        ticketsIssued: 5,
        ticketsCheckedIn: 1,
        canCheckIn: false,
        canUndo: false,
      ),
    ];
  }
}

final eventRepositoryProvider = Provider<EventRepository>((ref) {
  return EventRepository(
    ref.watch(apiClientProvider),
    useStubData: Env.useStubData,
  );
});
