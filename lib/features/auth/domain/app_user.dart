import 'package:flutter/foundation.dart';

/// The signed-in staff member operating the scanner.
@immutable
class AppUser {
  const AppUser({required this.id, required this.email, required this.name});

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: json['id'] as String,
    email: json['email'] as String,
    name: json['name'] as String? ?? '',
  );

  final String id;
  final String email;
  final String name;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppUser &&
          other.id == id &&
          other.email == email &&
          other.name == name;

  @override
  int get hashCode => Object.hash(id, email, name);
}
