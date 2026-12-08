import 'package:flutter/material.dart';

/// Shown when the app is started without env/local.json.
class MissingConfigApp extends StatelessWidget {
  const MissingConfigApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Supabase is not configured.\n\n'
              'Run the app with:\n'
              'flutter run --dart-define-from-file=env/local.json',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}