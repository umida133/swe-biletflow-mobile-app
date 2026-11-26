import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/format/formatters.dart';
import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/core/network/api_exception.dart';
import 'package:biletflow/features/organizer/domain/date_range_filter.dart';
import 'package:biletflow/features/organizer_ops/domain/ops_models.dart';

final organizerOpsRepositoryProvider = Provider<OrganizerOpsRepository>(
  (ref) => OrganizerOpsRepository(ref.watch(apiClientProvider)),
);

/// All organizer-side operations on an event and on the organizer account.
class OrganizerOpsRepository {
  OrganizerOpsRepository(this._dio);

  final Dio _dio;

  Future<EventBrief> event(String eventId) async =>
      EventBrief.fromJson(await _dio.getMap('/events/$eventId'));

  Future<List<TicketTypeOption>> ticketTypes(String eventId) async => [
    for (final j in await _dio.getList('/events/$eventId/ticket-types'))
      TicketTypeOption.fromJson(j),
  ];

  // ---- orders ----

  Future<Paged<EventOrder>> orders(
    String eventId, {
    String? status,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/events/$eventId/orders',
    EventOrder.fromJson,
    query: withoutNulls({
      'order_status': status,
      'limit': limit,
      'offset': offset,
    }),
  );

  Future<void> refundOrder(String orderId, {String? reason}) => _dio.postVoid(
    '/orders/$orderId/refund',
    body: withoutNulls({'reason': reason}),
  );

  /// Free registrations are cancelled rather than refunded.
  Future<void> cancelRegistration(String orderId) =>
      _dio.postVoid('/orders/$orderId/cancel-registration');

  // ---- attendees ----

  Future<Paged<AttendeeRow>> attendees(
    String eventId, {
    String? query,
    String? ticketTypeId,
    String? ticketStatus,
    int limit = 30,
    int offset = 0,
  }) => _dio.getPage(
    '/events/$eventId/attendees',
    AttendeeRow.fromJson,
    query: withoutNulls({
      'q': (query == null || query.trim().isEmpty) ? null : query.trim(),
      'ticket_type_id': ticketTypeId,
      'ticket_status': ticketStatus,
      'limit': limit,
      'offset': offset,
    }),
  );

  /// The full attendee export as CSV text.
  Future<String> attendeesCsv(String eventId) async =>
      utf8.decode(await _dio.getBytes('/events/$eventId/attendees.csv'));

  // ---- staff ----

  Future<List<StaffMember>> staff(String eventId) async => [
    for (final j in await _dio.getList('/events/$eventId/staff'))
      StaffMember.fromJson(j),
  ];

  Future<StaffMember> addStaff(String eventId, String email) async =>
      StaffMember.fromJson(
        await _dio.postMap(
          '/events/$eventId/staff',
          body: {'email': email.trim(), 'role': 'event_admin'},
        ),
      );

  Future<void> removeStaff(String eventId, String userId) =>
      _dio.deleteVoid('/events/$eventId/staff/$userId');

  // ---- campaigns ----

  Future<List<Campaign>> campaigns(String eventId) async => [
    for (final j in await _dio.getList('/events/$eventId/campaigns'))
      Campaign.fromJson(j),
  ];

  Future<Campaign> createCampaign(String eventId, CampaignDraft draft) async =>
      Campaign.fromJson(
        await _dio.postMap(
          '/events/$eventId/campaigns',
          body: withoutNulls({
            'name': draft.name,
            'discount_type': draft.discountType,
            'discount_value': draft.discountValue,
            'code': draft.code,
            'starts_at': draft.startsAt == null
                ? null
                : isoUtc(draft.startsAt!),
            'ends_at': draft.endsAt == null ? null : isoUtc(draft.endsAt!),
            'max_redemptions': draft.maxRedemptions,
            'ticket_type_ids': draft.ticketTypeIds,
          }),
        ),
      );

  /// A new [CampaignDraft.code] replaces the old one; the Campaign QR keeps
  /// working. Orders already placed keep the discount they got.
  Future<Campaign> updateCampaign(
    String id,
    CampaignDraft draft,
  ) async => Campaign.fromJson(
    await _dio.patchMap(
      '/campaigns/$id',
      body: {
        'name': draft.name,
        'discount_type': draft.discountType,
        'discount_value': draft.discountValue,
        // The backend rejects a null code; leaving it out keeps it.
        'code': ?draft.code,
        'starts_at': draft.startsAt == null ? null : isoUtc(draft.startsAt!),
        'ends_at': draft.endsAt == null ? null : isoUtc(draft.endsAt!),
        'max_redemptions': draft.maxRedemptions,
        'ticket_type_ids': draft.ticketTypeIds,
      },
    ),
  );

  Future<Campaign> setCampaignEnabled(
    String id, {
    required bool enabled,
  }) async => Campaign.fromJson(
    await _dio.postMap('/campaigns/$id/${enabled ? 'enable' : 'disable'}'),
  );

  /// PNG of the promotional QR (never admits entry).
  Future<List<int>> campaignQr(String id) =>
      _dio.getBytes('/campaigns/$id/qr.png');

  // ---- timeline ----

  /// [actionType] is an exact type (`event.published`) or a module prefix
  /// (`ticket_type` matches every `ticket_type.*`).
  Future<Paged<TimelineEntry>> timeline(
    String eventId, {
    int limit = 30,
    int offset = 0,
    String? actionType,
    String? actorId,
    DateRangeFilter range = const DateRangeFilter(),
  }) => _dio.getPage(
    '/events/$eventId/timeline',
    TimelineEntry.fromJson,
    query: withoutNulls({
      'limit': limit,
      'offset': offset,
      'action_type': actionType,
      'actor_id': actorId,
      ...range.queryParams,
    }),
  );

  // ---- paid sales ----

  Future<ActivationStatus> activation(String eventId) async =>
      ActivationStatus.fromJson(
        await _dio.getMap('/events/$eventId/activation'),
      );

  Future<ActivationStatus> activatePaidSales(
    String eventId, {
    bool succeed = true,
  }) async => ActivationStatus.fromJson(
    await _dio.postMap(
      '/events/$eventId/activate-paid-sales',
      body: {'simulate': succeed ? 'success' : 'fail'},
    ),
  );

  Future<ActivationChecklist> checklist() async => ActivationChecklist.fromJson(
    await _dio.getMap('/organizers/me/activation-checklist'),
  );

  /// Records acceptance of the paid-event terms [version] shown to the
  /// organizer (idempotent). Rejected if the terms changed meanwhile.
  Future<ActivationChecklist> acceptPaidTerms(String version) async =>
      ActivationChecklist.fromJson(
        await _dio.postMap(
          '/organizers/me/paid-terms/accept',
          body: {'version': version.isEmpty ? null : version},
        ),
      );

  // ---- organizer profile ----

  /// The profile, or null when the organizer has not created one yet (404).
  Future<OrganizerProfile?> profile() async {
    try {
      return OrganizerProfile.fromJson(await _dio.getMap('/organizers/me'));
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<OrganizerProfile> createProfile({
    required String displayName,
    String? email,
    String? phone,
  }) async => OrganizerProfile.fromJson(
    await _dio.postMap(
      '/organizers/me',
      body: withoutNulls({
        'display_name': displayName.trim(),
        'contact_email': _blankToNull(email),
        'contact_phone': _blankToNull(phone),
      }),
    ),
  );

  Future<OrganizerProfile> updateProfile({
    required String displayName,
    String? email,
    String? phone,
  }) async => OrganizerProfile.fromJson(
    await _dio.patchMap(
      '/organizers/me',
      // Explicit nulls: the backend PATCH uses exclude_unset, so a blanked
      // contact field is cleared rather than left unchanged.
      body: {
        'display_name': displayName.trim(),
        'contact_email': _blankToNull(email),
        'contact_phone': _blankToNull(phone),
      },
    ),
  );

  Future<OrganizerProfile> requestVerification() async =>
      OrganizerProfile.fromJson(await _dio.postMap('/organizers/me/verify'));

  Future<List<PayoutAccount>> payoutAccounts() async => [
    for (final j in await _dio.getList('/organizers/me/payout-accounts'))
      PayoutAccount.fromJson(j),
  ];

  Future<PayoutAccount> createPayoutAccount(String providerRef) async =>
      PayoutAccount.fromJson(
        await _dio.postMap(
          '/organizers/me/payout-accounts',
          body: {'provider_ref': providerRef.trim()},
        ),
      );

  Future<PayoutAccount> updatePayoutAccount(String id, String status) async =>
      PayoutAccount.fromJson(
        await _dio.patchMap('/payout-accounts/$id', body: {'status': status}),
      );
}

String? _blankToNull(String? value) {
  final v = value?.trim();
  return (v == null || v.isEmpty) ? null : v;
}
