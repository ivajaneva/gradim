/// Values passed at build time with --dart-define-from-file=env/local.json.
class Env {
  const Env._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  // The JSON key keeps its name from env/local.example.json.
  static const supabasePublishableKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}