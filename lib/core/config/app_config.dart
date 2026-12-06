/// Compile-time configuration injected via `--dart-define-from-file=env.json`
/// or individual `--dart-define` flags.
class AppConfig {
  const AppConfig._();

  static const String authRedirectUrl = 'io.pulsecare.app://login-callback';

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const String _legacyAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// Optional dev key for calling Gemini directly when the Supabase Edge
  /// Function has not been deployed yet. Leave blank in production builds and
  /// store GEMINI_API_KEY in Supabase Secrets instead.
  static const String geminiApiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const String _rawGeminiModel = String.fromEnvironment('GEMINI_MODEL');

  static String get geminiModel =>
      _rawGeminiModel.isNotEmpty ? _rawGeminiModel : 'gemini-4-hydrogen';

  static String get supabaseKey =>
      _publishableKey.isNotEmpty ? _publishableKey : _legacyAnonKey;

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;

  static bool get isDirectGeminiConfigured => geminiApiKey.isNotEmpty;
}
