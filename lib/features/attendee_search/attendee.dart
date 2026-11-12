enum TicketStatus { valid, cancelled, refunded }

class Attendee {
  const Attendee({
    required this.id,
    required this.name,
    required this.ticketId,
    required this.ticketType,
    this.status = TicketStatus.valid,
    this.checkedIn = false,
  });

  final String id;
  final String name;
  final String ticketId;
  final String ticketType;
  final TicketStatus status;
  final bool checkedIn;

  Attendee copyWith({bool? checkedIn}) => Attendee(
    id: id,
    name: name,
    ticketId: ticketId,
    ticketType: ticketType,
    status: status,
    checkedIn: checkedIn ?? this.checkedIn,
  );
}

/// The screen only talks to this interface. Later, Diana can write an
/// ApiAttendeeRepository that calls the backend and use it instead of the
/// fake one below. The screen itself won't need to change.
abstract class AttendeeRepository {
  Future<List<Attendee>> search(String query);
  Future<Attendee> checkIn(String id);
  Future<Attendee> undoCheckIn(String id);
}

/// Temporary fake data so the screen works before the backend is ready.
class FakeAttendeeRepository implements AttendeeRepository {
  final List<Attendee> _data = <Attendee>[
    const Attendee(
      id: '1',
      name: 'Aigerim Sadykova',
      ticketId: 'BF-1001',
      ticketType: 'General',
    ),
    const Attendee(
      id: '2',
      name: 'Daniyar Nurlanov',
      ticketId: 'BF-1002',
      ticketType: 'VIP',
    ),
    const Attendee(
      id: '3',
      name: 'Alina Petrova',
      ticketId: 'BF-1003',
      ticketType: 'General',
      checkedIn: true,
    ),
    const Attendee(
      id: '4',
      name: 'Timur Omarov',
      ticketId: 'BF-1004',
      ticketType: 'General',
      status: TicketStatus.cancelled,
    ),
    const Attendee(
      id: '5',
      name: 'Madina Kassym',
      ticketId: 'BF-1005',
      ticketType: 'VIP',
      status: TicketStatus.refunded,
    ),
  ];

  @override
  Future<List<Attendee>> search(String query) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return List<Attendee>.of(_data);
    return _data
        .where(
          (a) =>
              a.name.toLowerCase().contains(q) ||
              a.ticketId.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Future<Attendee> checkIn(String id) => _update(id, true);

  @override
  Future<Attendee> undoCheckIn(String id) => _update(id, false);

  Future<Attendee> _update(String id, bool value) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final i = _data.indexWhere((a) => a.id == id);
    if (i < 0) throw StateError('Attendee not found');
    if (_data[i].status != TicketStatus.valid) {
      throw StateError('This ticket is not valid');
    }
    if (_data[i].checkedIn == value) {
      throw StateError('Check-in state has already changed');
    }
    _data[i] = _data[i].copyWith(checkedIn: value);
    return _data[i];
  }
}
