import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/gradim_app.dart';
import 'app/missing_config_app.dart';
import 'core/config/env.dart';
import 'core/supabase/supabase_setup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _registerFontLicense();

  if (!Env.isConfigured) {
    runApp(const MissingConfigApp());
    return;
  }

  await initSupabase();
  runApp(const ProviderScope(child: GradimApp()));
}

/// Adds the license of the bundled Inter font to the app's license page.
void _registerFontLicense() {
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/inter/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Inter'], license);
  });
}
