import 'api_key_local.dart';

class ApiConfig {
  static const String apiKey = String.fromEnvironment(
    'OPENROUTER_API_KEY',
    defaultValue: openRouterApiKeyLocal,
  );

  static const String model = 'openai/gpt-4o-mini';

  static String get baseUrl =>
      'https://openrouter.ai/api/v1/chat/completions';
}
