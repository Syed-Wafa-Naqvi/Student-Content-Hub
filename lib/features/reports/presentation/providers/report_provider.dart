import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../data/datasources/report_remote_datasource.dart';
import '../../data/repositories/report_repository_impl.dart';
import '../../domain/repositories/report_repository.dart';

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  final dioClient = ref.watch(dioClientProvider);
  final remoteDataSource = ReportRemoteDataSourceImpl(dio: dioClient.dio);
  return ReportRepositoryImpl(remoteDataSource: remoteDataSource);
});

final reportControllerProvider =
    StateNotifierProvider<ReportController, AsyncValue<void>>((ref) {
  return ReportController(ref.watch(reportRepositoryProvider));
});

final reportNotifierProvider = reportControllerProvider;

class ReportController extends StateNotifier<AsyncValue<void>> {
  final ReportRepository repository;

  ReportController(this.repository) : super(const AsyncData(null));

  Future<bool> submitReport({
    required int resourceId,
    required String reason,
    String? description,
  }) async {
    state = const AsyncLoading();

    final result = await repository.submitReport(
      resourceId: resourceId,
      reason: reason,
      description: description,
    );

    return result.fold(
      (failure) {
        state = AsyncError(failure.message, StackTrace.current);
        return false;
      },
      (_) {
        state = const AsyncData(null);
        return true;
      },
    );
  }
}