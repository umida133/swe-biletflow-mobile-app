import 'package:biletflow/features/organizer/presentation/zone_time.dart';

/// Raw event form values; dates are wall-clock in [timezone].
class EventFormValues {
  const EventFormValues({
    required this.title,
    required this.description,
    required this.category,
    required this.locationName,
    required this.locationAddress,
    required this.startsAt,
    required this.endsAt,
    required this.timezone,
    required this.capacity,
    this.registrationOpensAt,
    this.registrationClosesAt,
    this.seatingMode = 'general_admission',
    this.venueId,
    this.refundPolicy = '',
  });

  final String title;
  final String description;
  final String? category;
  final String locationName;
  final String locationAddress;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final String timezone;
  final String capacity;
  final DateTime? registrationOpensAt;
  final DateTime? registrationClosesAt;
  final String seatingMode;
  final String? venueId;
  final String refundPolicy;
}

/// Field name -> English message, mirroring backend EventCreate rules plus the
/// web form's required fields. [now] is only used when [creating].
Map<String, String> validateEventForm(
  EventFormValues v, {
  required bool creating,
  required DateTime now,
}) {
  final errors = <String, String>{};
  final title = v.title.trim();
  if (title.isEmpty) {
    errors['title'] = 'Enter an event title.';
  } else if (title.length > 200) {
    errors['title'] = 'Title must be 200 characters or fewer.';
  }
  if (v.description.trim().length > 5000) {
    errors['description'] = 'Description must be 5000 characters or fewer.';
  }
  if (v.category == null) errors['category'] = 'Choose a category.';
  if (v.locationName.trim().isEmpty) {
    errors['locationName'] = 'Enter the venue name.';
  } else if (v.locationName.trim().length > 200) {
    errors['locationName'] = 'Venue name must be 200 characters or fewer.';
  }
  if (v.locationAddress.trim().length > 500) {
    errors['locationAddress'] = 'Address must be 500 characters or fewer.';
  }

  final tz = v.timezone;
  final starts = v.startsAt == null ? null : wallToInstant(v.startsAt!, tz);
  final ends = v.endsAt == null ? null : wallToInstant(v.endsAt!, tz);
  if (starts == null) {
    errors['startsAt'] = 'Choose when the event starts.';
  } else if (creating && !starts.isAfter(now)) {
    errors['startsAt'] = 'The event must start in the future.';
  }
  if (ends == null) {
    errors['endsAt'] = 'Choose when the event ends.';
  } else if (starts != null && !ends.isAfter(starts)) {
    errors['endsAt'] = 'The event must end after it starts.';
  }

  final opens = v.registrationOpensAt == null
      ? null
      : wallToInstant(v.registrationOpensAt!, tz);
  final closes = v.registrationClosesAt == null
      ? null
      : wallToInstant(v.registrationClosesAt!, tz);
  if (opens != null && closes != null && !closes.isAfter(opens)) {
    errors['registrationClosesAt'] = 'Registration must close after it opens.';
  } else if (closes != null && ends != null && closes.isAfter(ends)) {
    errors['registrationClosesAt'] =
        'Registration must close before the event ends.';
  }

  if (v.seatingMode == 'assigned' && v.venueId == null) {
    errors['venue'] = 'Choose a venue hall for assigned seating.';
  }
  if (v.refundPolicy.trim().length > 2000) {
    errors['refundPolicy'] = 'Refund policy must be 2000 characters or fewer.';
  }

  final capacity = int.tryParse(v.capacity.trim());
  if (v.capacity.trim().isEmpty) {
    errors['capacity'] = 'Enter the capacity.';
  } else if (capacity == null || capacity < 1) {
    errors['capacity'] = 'Capacity must be a whole number above 0.';
  } else if (capacity > 1000000) {
    errors['capacity'] = 'Capacity cannot exceed 1,000,000.';
  }
  return errors;
}
