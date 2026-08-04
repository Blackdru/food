class ApiConfig {
  static const String apiKey = String.fromEnvironment(
    'OPENROUTER_API_KEY',
    defaultValue: 'YOUR_OPENROUTER_API_KEY',
  );

  static const String model = 'openai/gpt-4o-mini';

  static String get baseUrl =>
      'https://openrouter.ai/api/v1/chat/completions';
}
