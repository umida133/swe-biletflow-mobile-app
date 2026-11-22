import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Which backend this build talks to.
enum AppEnvironment {
  dev,
  staging,
  prod;

  static AppEnvironment parse(String raw) {
    return AppEnvironment.values.firstWhere(
      (e) => e.name == raw.trim().toLowerCase(),
      orElse: () => AppEnvironment.dev,
    );
  }

  bool get isProd => this == AppEnvironment.prod;
}

/// Thrown when `.env` is missing keys the app cannot run without.
class EnvConfigurationException implements Exception {
  const EnvConfigurationException(this.missingKeys);

  final List<String> missingKeys;

  @override
  String toString() =>
      'Missing required .env keys: ${missingKeys.join(', ')}. '
      'Copy .env.example to .env and fill them in.';
}

/// Typed, single point of access to everything in `.env`.
///
/// Nothing outside this class should read [dotenv] directly -- that keeps the
/// full set of configuration knobs discoverable in one file, and means a typo
/// in a key name is a compile error rather than a silent null at runtime.
final class Env {
  const Env._();

  /// Keys that must be present for the app to boot.
  static const List<String> _required = <String>[
    'APP_ENV',
    'API_BASE_URL',
    'API_KEY',
  ];

  static AppEnvironment get environment =>
      AppEnvironment.parse(dotenv.get('APP_ENV', fallback: 'dev'));

  static String get apiBaseUrl => dotenv.get('API_BASE_URL', fallback: '');

  static String get apiKey => dotenv.get('API_KEY', fallback: '');

  static Duration get connectTimeout =>
      Duration(milliseconds: _int('API_CONNECT_TIMEOUT_MS', 15000));

  static Duration get receiveTimeout =>
      Duration(milliseconds: _int('API_RECEIVE_TIMEOUT_MS', 20000));

  static bool get enableHttpLogging =>
      dotenv.getBool('ENABLE_HTTP_LOGGING', fallback: false);

  /// Serve built-in sample data instead of calling the backend. On by default
  /// so the app runs before the API exists; set to false to go live.
  static bool get useStubData =>
      dotenv.getBool('USE_STUB_DATA', fallback: true);

  static bool get enableOfflineScan =>
      dotenv.getBool('ENABLE_OFFLINE_SCAN', fallback: false);

  /// Fails fast at startup rather than at the first network call.
  static void assertConfigured() {
    final missing = _required
        .where((key) => dotenv.get(key, fallback: '').isEmpty)
        .toList(growable: false);
    if (missing.isNotEmpty) {
      throw EnvConfigurationException(missing);
    }
  }

  static int _int(String key, int fallback) =>
      int.tryParse(dotenv.get(key, fallback: '')) ?? fallback;
}
