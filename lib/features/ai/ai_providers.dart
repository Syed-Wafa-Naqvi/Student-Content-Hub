import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:academia_sync/core/app_core.dart';
import 'package:academia_sync/features/ai/data/ai_repository.dart';
import 'package:academia_sync/features/ai/services/firebase_ai_service.dart';

const String kUserFriendlyAIUnavailableMessage =
    'AI assistant is currently unavailable. Please try again later or report this issue to an admin.';

/// Logs technical AI failure details to console and backend logger while keeping UI safe for users.
String formatUserFacingAIError(
  Object error, {
  String contextTag = 'VaultAI',
  StackTrace? stackTrace,
}) {
  AppLogger.error(
    contextTag,
    error.toString(),
    error: error,
    stackTrace: stackTrace,
    reportToBackend: true,
  );
  return kUserFriendlyAIUnavailableMessage;
}

final vaultAiServiceProvider = Provider<VaultAIService>((ref) {
  return FirebaseVaultAIService();
});

final aiRepositoryProvider = Provider<AIRepository>((ref) {
  final repo = AIRepository(ref.watch(dioProvider));
  AppLogger.setErrorReporter(repo.reportErrorLog);
  return repo;
});

