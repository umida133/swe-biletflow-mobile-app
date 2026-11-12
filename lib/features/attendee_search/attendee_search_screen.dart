import 'dart:async';

import 'package:flutter/material.dart';

import 'package:biletflow/features/attendee_search/attendee.dart';

class AttendeeSearchScreen extends StatefulWidget {
  const AttendeeSearchScreen({super.key, this.repository});

  final AttendeeRepository? repository;

  @override
  State<AttendeeSearchScreen> createState() => _AttendeeSearchScreenState();
}

class _AttendeeSearchScreenState extends State<AttendeeSearchScreen> {
  // TODO: replace with the real API-backed repository when backend is ready.
  late final AttendeeRepository _repo =
      widget.repository ?? FakeAttendeeRepository();
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;

  List<Attendee> _results = <Attendee>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _runSearch('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 300),
      () => _runSearch(text),
    );
  }

  Future<void> _runSearch(String query) async {
    setState(() => _loading = true);
    final results = await _repo.search(query);
    if (!mounted) return;
    setState(() {
      _results = results;
      _loading = false;
    });
  }

  Future<void> _toggleCheckIn(Attendee a) async {
    final updated = a.checkedIn
        ? await _repo.undoCheckIn(a.id)
        : await _repo.checkIn(a.id);
    if (!mounted) return;
    setState(() {
      final i = _results.indexWhere((x) => x.id == updated.id);
      if (i != -1) _results[i] = updated;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          updated.checkedIn
              ? '${updated.name} checked in'
              : 'Check-in undone for ${updated.name}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Find attendee')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: <Widget>[
            TextField(
              controller: _controller,
              onChanged: _onChanged,
              decoration: const InputDecoration(
                hintText: 'Search by name or ticket ID',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(child: _buildResults()),
          ],
        ),
      ),
    );
  }

  Widget _buildResults() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_results.isEmpty) {
      return const Center(child: Text('No attendees found'));
    }
    return ListView.separated(
      itemCount: _results.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final a = _results[index];
        return Card(
          child: ListTile(
            title: Text(a.name),
            subtitle: Text('${a.ticketId} · ${a.ticketType}'),
            trailing: _actionFor(a),
          ),
        );
      },
    );
  }

  Widget _actionFor(Attendee a) {
    if (a.status == TicketStatus.cancelled) {
      return const Chip(label: Text('Cancelled'));
    }
    if (a.status == TicketStatus.refunded) {
      return const Chip(label: Text('Refunded'));
    }
    if (a.checkedIn) {
      return TextButton(
        onPressed: () => _toggleCheckIn(a),
        child: const Text('Undo'),
      );
    }
    return FilledButton(
      onPressed: () => _toggleCheckIn(a),
      child: const Text('Check in'),
    );
  }
}
