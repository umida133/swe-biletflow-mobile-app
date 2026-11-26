import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/core/network/api_call.dart';
import 'package:biletflow/core/network/api_client.dart';
import 'package:biletflow/features/account/domain/support_models.dart';

class SupportRepository {
  const SupportRepository(this._dio);

  final Dio _dio;

  Future<Paged<SupportCase>> list({
    SupportStatus? status,
    String? eventId,
    int limit = 20,
    int offset = 0,
  }) => _dio.getPage(
    '/support/cases',
    SupportCase.fromJson,
    query: withoutNulls({
      'limit': limit,
      'offset': offset,
      'case_status': status?.api,
      'event_id': eventId,
    }),
  );

  Future<SupportCase> get(String id) async =>
      SupportCase.fromJson(await _dio.getMap('/support/cases/$id'));

  Future<SupportCase> open({
    required String kind,
    required SupportCategory category,
    required String subject,
    required String message,
    String? eventId,
    String? orderId,
    String? ticketId,
  }) async => SupportCase.fromJson(
    await _dio.postMap(
      '/support/cases',
      body: withoutNulls({
        'kind': kind,
        'category': category.api,
        'subject': subject.trim(),
        'message': message.trim(),
        'event_id': eventId,
        'order_id': orderId,
        'ticket_id': ticketId,
      }),
    ),
  );

  Future<List<SupportMessage>> messages(String caseId) async => [
    for (final m in await _dio.getList('/support/cases/$caseId/messages'))
      SupportMessage.fromJson(m),
  ];

  Future<SupportMessage> post(String caseId, String body) async =>
      SupportMessage.fromJson(
        await _dio.postMap(
          '/support/cases/$caseId/messages',
          body: {'body': body.trim()},
        ),
      );

  /// Staff (event organizer, assignee, platform admin): set the status and/or
  /// the assignee. Pass [clearAssignee] to unassign.
  Future<void> manage(
    String caseId, {
    SupportStatus? status,
    String? assigneeId,
    bool clearAssignee = false,
  }) => _dio.patchMap(
    '/support/cases/$caseId',
    body: {
      'status': ?status?.api,
      if (clearAssignee) 'assigned_to_user_id': null,
      'assigned_to_user_id': ?assigneeId,
    },
  );

  /// The requester may only move a case to resolved.
  Future<void> markResolved(String caseId) => _dio.patchMap(
    '/support/cases/$caseId',
    body: {'status': SupportStatus.resolved.api},
  );
}

final supportRepositoryProvider = Provider<SupportRepository>(
  (ref) => SupportRepository(ref.watch(apiClientProvider)),
);
