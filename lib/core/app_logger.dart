import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter/foundation.dart' show debugPrint, defaultTargetPlatform, kDebugMode, kIsWeb;
import 'package:flutter_dotenv/flutter_dotenv.dart';

typedef BackendErrorReporter = Future<void> Function({
  required String contextTag,
  required String platform,
  required String errorMessage,
  String stackTrace,
});

/// Lightweight structured logger for console, DevTools, Android logcat, and optional backend error logs.
class AppLogger {
  AppLogger._();

  static BackendErrorReporter? _backendReporter;

  static void setErrorReporter(BackendErrorReporter? reporter) {
    _backendReporter = reporter;
  }

  static bool get _verboseEnabled {
    if (dotenv.isInitialized) {
      final raw = dotenv.env['ENABLE_LOGGING']?.trim().toLowerCase();
      if (raw == 'false' || raw == '0' || raw == 'no') return false;
      if (raw == 'true' || raw == '1' || raw == 'yes') return true;
    }
    return kDebugMode;
  }

  static String get currentPlatform {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform.name;
  }

  static void info(String tag, String message) {
    if (!_verboseEnabled) return;
    _emit('INFO', tag, message, level: 800);
  }

  static void warning(String tag, String message) {
    if (!_verboseEnabled) return;
    _emit('WARN', tag, message, level: 900);
  }

  static void error(
    String tag,
    String message, {
    Object? error,
    StackTrace? stackTrace,
    bool reportToBackend = false,
  }) {
    final full = error != null && error.toString() != message ? '$message ($error)' : message;
    _emit('ERROR', tag, full, level: 1000, error: error, stackTrace: stackTrace);

    if (reportToBackend && _backendReporter != null) {
      unawaited(
        _backendReporter!(
          contextTag: tag,
          platform: currentPlatform,
          errorMessage: full,
          stackTrace: stackTrace?.toString() ?? '',
        ).catchError((_) {}),
      );
    }
  }

  static void _emit(
    String severity,
    String tag,
    String message, {
    required int level,
    Object? error,
    StackTrace? stackTrace,
  }) {
    final ts = DateTime.now().toIso8601String();
    final line = '[$ts] [$severity] [$tag] $message';
    debugPrint(line);
    developer.log(
      message,
      name: 'StudentVault.$tag',
      level: level,
      error: error,
      stackTrace: stackTrace,
    );
  }
}

