import 'package:flutter/material.dart';

/// Shown while [AuthController] restores a persisted session. The router keeps
/// us here until auth status resolves, so this screen has no navigation of its
/// own.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('BiletFlow'),
            SizedBox(height: 16),
            CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
