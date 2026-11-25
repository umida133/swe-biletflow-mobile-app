enum AdmissionStatus { valid, cancelled, refunded }

class AdmissionTicket {
  const AdmissionTicket({
    required this.id,
    required this.eventId,
    required this.name,
    required this.email,
    required this.type,
    this.status = AdmissionStatus.valid,
    this.checkedInAt,
    this.seat,
    this.code,
  });
  final String id;
  final String eventId;
  final String name;
  final String email;
  final String type;
  final AdmissionStatus status;
  final DateTime? checkedInAt;
  final String? seat;

  /// Human ticket code (the backend `ticket_code`); falls back to the id tail.
  final String? code;
  String get displayCode => code ?? id.split(':').last;
  bool get checkedIn => checkedInAt != null;
  AdmissionTicket withCheckIn(DateTime? date) => AdmissionTicket(
    id: id,
    eventId: eventId,
    name: name,
    email: email,
    type: type,
    status: status,
    checkedInAt: date,
    seat: seat,
    code: code,
  );
}

class CheckInActivity {
  const CheckInActivity({
    required this.eventId,
    required this.ticketId,
    required this.name,
    required this.actor,
    required this.at,
    required this.reversed,
  });
  final String eventId;
  final String ticketId;
  final String name;
  final String actor;
  final DateTime at;
  final bool reversed;
}
