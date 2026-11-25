import 'package:flutter/foundation.dart';

/// Platform roles from the backend (`GET /me` → `roles`).
enum AppRole {
  attendee,
  organizer,
  platformAdmin;

  static AppRole? parse(String raw) => switch (raw) {
    'attendee' => AppRole.attendee,
    'organizer' => AppRole.organizer,
    'platform_admin' => AppRole.platformAdmin,
    _ => null,
  };
}

/// The signed-in user. Event Admin is not a platform role: it is an
/// assignment to events, discovered through `GET /me/assigned-events`.
@immutable
class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.name,
    this.roles = const {AppRole.attendee},
    this.locale = 'en',
    this.emailVerified = true,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: json['id'] as String,
    email: json['email'] as String,
    name: (json['full_name'] ?? json['name'] ?? '') as String,
    locale: json['locale'] as String? ?? 'en',
    emailVerified: json['email_verified'] as bool? ?? true,
    roles: {
      for (final r in (json['roles'] as List<dynamic>? ?? const ['attendee']))
        ?AppRole.parse(r as String),
    },
  );

  final String id;
  final String email;
  final String name;
  final Set<AppRole> roles;
  final String locale;
  final bool emailVerified;

  bool get isOrganizer => roles.contains(AppRole.organizer);
  bool get isPlatformAdmin => roles.contains(AppRole.platformAdmin);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppUser &&
          other.id == id &&
          other.email == email &&
          other.name == name &&
          setEquals(other.roles, roles);

  @override
  int get hashCode => Object.hash(id, email, name, Object.hashAll(roles));
}
