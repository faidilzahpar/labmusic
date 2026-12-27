class ApiConfig {
  ApiConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://labmusic-backend-production.up.railway.app',
  );

  static const String lrclibBaseUrl = 'https://lrclib.net/api';
}