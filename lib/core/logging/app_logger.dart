import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

/// Thin wrapper over `dart:developer` so feature code never calls `print`
/// (which the linter bans) and so we have one place to swap in Crashlytics /
/// Sentry later.
final class AppLogger {
  const AppLogger(this.name);

  final String name;

  void debug(String message) {
    if (kDebugMode) {
      developer.log(message, name: name, level: 500);
    }
  }

  void info(String message) => developer.log(message, name: name, level: 800);

  void warn(String message) => developer.log(message, name: name, level: 900);

  void error(String message, [Object? error, StackTrace? stackTrace]) {
    developer.log(
      message,
      name: name,
      level: 1000,
      error: error,
      stackTrace: stackTrace,
    );
  }
}
