import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/app.dart';
import 'package:biletflow/core/config/env.dart';
import 'package:biletflow/core/logging/app_logger.dart';

const _logger = AppLogger('bootstrap');

/// Single startup path: load configuration, install error handlers, run.
///
/// Kept out of `main.dart` so integration tests and future flavour entry
/// points (`main_staging.dart`, ...) can reuse it.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    _logger.error(
      details.exceptionAsString(),
      details.exception,
      details.stack,
    );
    // TODO(team): forward to Crashlytics/Sentry once observability is picked.
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    _logger.error('Uncaught async error', error, stack);
    return true;
  };

  try {
    await dotenv.load();
    Env.assertConfigured();
  } on Object catch (error, stack) {
    _logger.error('Startup configuration failed', error, stack);
    runApp(StartupFailureApp(message: '$error'));
    return;
  }

  _logger.info('Starting in ${Env.environment.name} against ${Env.apiBaseUrl}');

  runApp(const ProviderScope(child: BiletFlowApp()));
}
