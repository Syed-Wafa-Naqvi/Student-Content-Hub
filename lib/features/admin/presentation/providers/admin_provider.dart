import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../reports/data/models/report_model.dart';
import '../../../reports/domain/entities/report.dart';

class AdminState {
  final AsyncValue<List<Report>> reportsAsync;
  final bool isActionLoading;

  const AdminState({
    required this.reportsAsync,
    this.isActionLoading = false,
  });

  AdminState copyWith({
    AsyncValue<List<Report>>? reportsAsync,
    bool? isActionLoading,
  }) {
    return AdminState(
      reportsAsync: reportsAsync ?? this.reportsAsync,
      isActionLoading: isActionLoading ?? this.isActionLoading,
    );
  }
}

class AdminNotifier extends StateNotifier<AdminState> {
  final DioClient _dio;

  AdminNotifier(this._dio)
      : super(const AdminState(reportsAsync: AsyncValue.loading()));

  Future<void> fetchReports() async {
    state = state.copyWith(reportsAsync: const AsyncValue.loading());
    try {
      final response = await _dio.get<dynamic>('/api/admin/reports/');
      final dynamic data = response.data;
      final List<dynamic> results = (data is Map && data['results'] is List)
          ? (data['results'] as List)
          : (data is List ? data : <dynamic>[]);
      final reports = results
          .map((json) => ReportModel.fromJson(Map<String, dynamic>.from(json as Map)))
          .toList();
      state = state.copyWith(reportsAsync: AsyncValue.data(reports));
    } catch (e, st) {
      state = state.copyWith(reportsAsync: AsyncValue.error(e, st));
    }
  }

  Future<void> resolveReportAndDeleteResource(String reportId, String resourceId) async {
    state = state.copyWith(isActionLoading: true);
    try {
      await _dio.delete<dynamic>('/api/resources/$resourceId/');
      await _dio.post<dynamic>('/api/admin/reports/$reportId/resolve/', data: {});
      await fetchReports();
    } catch (_) {
      // Ignored
    } finally {
      state = state.copyWith(isActionLoading: false);
    }
  }

  Future<void> dismissReport(String reportId) async {
    state = state.copyWith(isActionLoading: true);
    try {
      await _dio.post<dynamic>('/api/admin/reports/$reportId/dismiss/', data: {});
      await fetchReports();
    } catch (_) {
      // Ignored
    } finally {
      state = state.copyWith(isActionLoading: false);
    }
  }
}

final adminControllerProvider =
    StateNotifierProvider.autoDispose<AdminNotifier, AdminState>((ref) {
  final dio = ref.watch(dioClientProvider);
  return AdminNotifier(dio);
});
