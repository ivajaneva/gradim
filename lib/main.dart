import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/gradim_app.dart';
import 'app/missing_config_app.dart';
import 'core/config/env.dart';
import 'core/supabase/supabase_setup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!Env.isConfigured) {
    runApp(const MissingConfigApp());
    return;
  }

  await initSupabase();
  runApp(const ProviderScope(child: GradimApp()));
}