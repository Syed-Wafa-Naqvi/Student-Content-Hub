import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

enum Environment { dev, staging, prod }

class AppConfig {
  static final AppConfig _instance = AppConfig._internal();

  factory AppConfig() {
    return _instance;
  }

  AppConfig._internal();

  Environment _environment = Environment.dev;
  
  String _apiBaseUrl = 'http://10.0.2.2:8000/api/';
  String _mediaBaseUrl = 'http://10.0.2.2:8000';
  
  bool _enableLogging = true;
  final int _connectTimeoutSeconds = 30;
  final int _receiveTimeoutSeconds = 30;
  
  // File upload constraints
  static const int maxFileSizeBytes = 20 * 1024 * 1024; // 20 MB
  static const List<String> allowedFileExtensions = ['pdf', 'jpg', 'jpeg', 'png'];

  Future<void> initialize({Environment environment = Environment.dev}) async {
    _environment = environment;

    try {
      await dotenv.load(fileName: ".env");
    } catch (_) {
      // .env file might not exist in production or if bundled differently, 
      // fallback to environment defaults or compile-time constants.
    }

    _loadConfigFromEnvironment();
  }

  void _loadConfigFromEnvironment() {
    final envUrl = dotenv.env['API_BASE_URL'];
    if (envUrl != null && envUrl.isNotEmpty) {
      _apiBaseUrl = envUrl;
    }

    final envMediaUrl = dotenv.env['MEDIA_BASE_URL'];
    if (envMediaUrl != null && envMediaUrl.isNotEmpty) {
      _mediaBaseUrl = envMediaUrl;
    } else {
      // Derive media base URL from API base URL if not explicitly provided
      try {
        final uri = Uri.parse(_apiBaseUrl);
        _mediaBaseUrl = '${uri.scheme}://${uri.host}:${uri.port}';
      } catch (_) {
        _mediaBaseUrl = 'http://10.0.2.2:8000';
      }
    }

    final loggingEnv = dotenv.env['ENABLE_LOGGING'];
    if (loggingEnv != null) {
      _enableLogging = loggingEnv.toLowerCase() == 'true';
    } else {
      _enableLogging = kDebugMode;
    }
  }

  Environment get environment => _environment;
  String get apiBaseUrl => _apiBaseUrl;
  String get mediaBaseUrl => _mediaBaseUrl;
  bool get enableLogging => _enableLogging;
  int get connectTimeoutSeconds => _connectTimeoutSeconds;
  int get receiveTimeoutSeconds => _receiveTimeoutSeconds;

  bool get isDevelopment => _environment == Environment.dev;
  bool get isProduction => _environment == Environment.prod;
}