import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/organizer/domain/analytics_query.dart';
import 'package:biletflow/features/organizer/domain/cover_image.dart';
import 'package:biletflow/features/organizer/domain/organizer_models.dart';

/// Server-side filter for the organizer event list.
class EventFilter {
  const EventFilter({this.status, this.lifecycle});

  final String? status;
  final String? lifecycle;

  @override
  bool operator ==(Object other) =>
      other is EventFilter &&
      other.status == status &&
      other.lifecycle == lifecycle;

  @override
  int get hashCode => Object.hash(status, lifecycle);
}

class OrganizerEventsRepository {
  OrganizerEventsRepository(this._dio);

  final Dio _dio;

  Future<OrganizerSummary> summary() async => OrganizerSummary.fromJson(
    await _dio.getMap('/organizers/me/analytics/summary'),
  );

  /// Whether the signed-in user already has an organizer profile.
  Future<bool> hasProfile() async {
    try {
      await _dio.getMap('/organizers/me');
      return true;
    } on ApiException catch (error) {
      if (error.statusCode == 404) return false;
      rethrow;
    }
  }

  /// [query] is matched by the server against the title and the venue name.
  Future<Paged<OrganizerEventSummary>> myEvents({
    EventFilter filter = const EventFilter(),
    String? query,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/organizers/me/events',
    OrganizerEventSummary.fromJson,
    query: withoutNulls({
      'event_status': filter.status,
      'lifecycle': filter.lifecycle,
      'q': (query == null || query.trim().isEmpty) ? null : query.trim(),
      'limit': limit,
      'offset': offset,
    }),
  );

  Future<OrganizerEvent> get(String id) async =>
      OrganizerEvent.fromJson(await _dio.getMap('/events/$id'));

  Future<EventAnalytics> analytics(
    String id, {
    AnalyticsQuery query = const AnalyticsQuery(),
  }) async => EventAnalytics.fromJson(
    await _dio.getMap(
      '/events/$id/analytics',
      query: withoutNulls(query.queryParams),
    ),
  );

  Map<String, dynamic> _body(EventDraft d) => {
    'title': d.title,
    'description': d.description,
    'category': d.category,
    'location_name': d.locationName,
    'location_address': d.locationAddress,
    'starts_at': isoUtc(d.startsAt),
    'ends_at': isoUtc(d.endsAt),
    'timezone': d.timezone,
    'visibility': d.visibility,
    'capacity': d.capacity,
    'seating_mode': d.seatingMode,
    'venue_id': d.venueId,
    'refund_policy': d.refundPolicy,
    'registration_opens_at': d.registrationOpensAt == null
        ? null
        : isoUtc(d.registrationOpensAt!),
    'registration_closes_at': d.registrationClosesAt == null
        ? null
        : isoUtc(d.registrationClosesAt!),
  };

  Future<OrganizerEvent> create(EventDraft draft) async =>
      OrganizerEvent.fromJson(
        await _dio.postMap('/events', body: _body(draft)),
      );

  Future<OrganizerEvent> update(String id, EventDraft draft) async =>
      OrganizerEvent.fromJson(
        await _dio.patchMap('/events/$id', body: _body(draft)),
      );

  Future<OrganizerEvent> uploadCover(
    String id,
    Uint8List bytes,
    CoverFormat format,
  ) async {
    // A sent multipart body cannot be replayed after a token refresh, so let
    // an ordinary request renew an expired token first.
    await get(id);
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        bytes,
        filename: 'cover.${format.extension}',
        contentType: DioMediaType('image', format.subtype),
      ),
    });
    return OrganizerEvent.fromJson(
      await _dio.postMap('/events/$id/cover', body: form),
    );
  }

  Future<OrganizerEvent> removeCover(String id) => guardApi(() async {
    final r = await _dio.delete<Map<String, dynamic>>('/events/$id/cover');
    return OrganizerEvent.fromJson(r.data!);
  });

  Future<OrganizerEvent> publish(String id) async =>
      OrganizerEvent.fromJson(await _dio.postMap('/events/$id/publish'));

  Future<OrganizerEvent> unpublish(String id) async =>
      OrganizerEvent.fromJson(await _dio.postMap('/events/$id/unpublish'));

  Future<OrganizerEvent> cancel(String id, {String? reason}) async =>
      OrganizerEvent.fromJson(
        await _dio.postMap(
          '/events/$id/cancel',
          body: withoutNulls({'reason': reason}),
        ),
      );

  Future<OrganizerEvent> duplicate(String id) async =>
      OrganizerEvent.fromJson(await _dio.postMap('/events/$id/duplicate'));
}

final organizerEventsRepositoryProvider = Provider<OrganizerEventsRepository>(
  (ref) => OrganizerEventsRepository(ref.watch(apiClientProvider)),
);
