import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';

/// Connects the app to Supabase. Call once in main(), before runApp().
Future<void> initSupabase() async {
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabasePublishableKey,
  );
}