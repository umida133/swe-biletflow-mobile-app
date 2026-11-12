import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:biletflow/core/design/app_theme.dart';
import 'package:biletflow/core/l10n/app_strings.dart';
import 'package:biletflow/core/router/app_router.dart';

class BiletFlowApp extends ConsumerWidget {
  const BiletFlowApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'BiletFlow',
    debugShowCheckedModeBanner: false,
    theme: Brand.theme,
    locale: ref.watch(localeProvider),
    supportedLocales: const [Locale('en'), Locale('kk'), Locale('ru')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    routerConfig: ref.watch(routerProvider),
  );
}

class StartupFailureApp extends StatelessWidget {
  const StartupFailureApp({required this.message, super.key});
  final String message;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: Brand.theme,
    home: const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'BiletFlow could not start. Please restart the app or contact your event organizer.',
          ),
        ),
      ),
    ),
  );
}
