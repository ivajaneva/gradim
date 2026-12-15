import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';

/// Connects the app to Supabase. Call once in main(), before runApp().
///
/// The session is kept on the device, so the user stays signed in
/// after the app is restarted.
Future<void> initSupabase() async {
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabasePublishableKey,
  );
}
