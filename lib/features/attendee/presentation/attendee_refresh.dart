import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A counter the lists watch: bump it after any purchase, cancellation or
/// other order/ticket change so My tickets and My orders reload at once.
final ticketsRefreshProvider = NotifierProvider<TicketsRefresh, int>(
  TicketsRefresh.new,
);

class TicketsRefresh extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}
