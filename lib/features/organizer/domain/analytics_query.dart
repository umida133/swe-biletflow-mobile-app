import 'package:biletflow/features/organizer/domain/date_range_filter.dart';

/// Granularity of the sales-over-time series.
enum SalesBucket { hour, day }

/// Filters of `GET /events/{id}/analytics`; they apply to every block.
class AnalyticsQuery {
  const AnalyticsQuery({
    this.range = const DateRangeFilter(),
    this.ticketTypeId,
    this.bucket = SalesBucket.day,
  });

  final DateRangeFilter range;
  final String? ticketTypeId;
  final SalesBucket bucket;

  AnalyticsQuery withRange(DateRangeFilter value) =>
      AnalyticsQuery(range: value, ticketTypeId: ticketTypeId, bucket: bucket);

  AnalyticsQuery withTicketType(String? id) =>
      AnalyticsQuery(range: range, ticketTypeId: id, bucket: bucket);

  AnalyticsQuery withBucket(SalesBucket value) =>
      AnalyticsQuery(range: range, ticketTypeId: ticketTypeId, bucket: value);

  /// Query entries for the request (null values are dropped by the caller).
  Map<String, Object?> get queryParams => {
    ...range.queryParams,
    'ticket_type_id': ticketTypeId,
    'bucket': bucket.name,
  };

  @override
  bool operator ==(Object other) =>
      other is AnalyticsQuery &&
      other.range == range &&
      other.ticketTypeId == ticketTypeId &&
      other.bucket == bucket;

  @override
  int get hashCode => Object.hash(range, ticketTypeId, bucket);
}
