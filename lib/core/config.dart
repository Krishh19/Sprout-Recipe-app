class AppConfig {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://gdjjgambusdqvjbunfuf.supabase.co',
  );

  // Public Client Key (Anon / Publishable key safe for client distribution with RLS)
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_koZwcmBPKSrf2Jrcxh6lMQ_vPNALnMq',
  );

  // Legacy speech and chef paths must never receive a private key in the APK.
  static const String geminiApiKey = '';

  // Groq High-Speed AI Inference Key (runs securely in Supabase Edge Function; can be overridden via --dart-define=GROQ_API_KEY=...)
  static const String groqApiKey = String.fromEnvironment(
    'GROQ_API_KEY',
    defaultValue: '',
  );

  // Groq Model (default: qwen/qwen3.8-27b)
  static const String groqModel = String.fromEnvironment(
    'GROQ_MODEL',
    defaultValue: 'qwen/qwen3.8-27b',
  );

  // Storage bucket name
  static const String recipeImagesBucket = 'recipe-images';

  // Feature flag for Genkit AI integration (enabled for culinary substitutions)
  static const bool useGenkitSubstitutions = bool.fromEnvironment(
    'USE_GENKIT_SUBSTITUTIONS',
    defaultValue: true,
  );
}
