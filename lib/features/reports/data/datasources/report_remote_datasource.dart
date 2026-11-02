import 'package:dio/dio.dart';
import '../../../../core/errors/exceptions.dart';
import '../models/report_model.dart';

abstract class ReportRemoteDataSource {
  Future<void> submitReport({
    required int resourceId,
    required String reason,
    String? description,
  });

  Future<void> createReport({
    required dynamic resourceId,
    required String reason,
    String? description,
  });

  Future<List<ReportModel>> fetchReports({int? page});

  Future<void> deleteReport({required dynamic reportId});
}

class ReportRemoteDataSourceImpl implements ReportRemoteDataSource {
  final Dio dio;

  ReportRemoteDataSourceImpl({required this.dio});

  @override
  Future<void> submitReport({
    required int resourceId,
    required String reason,
    String? description,
  }) async {
    try {
      final response = await dio.post<dynamic>(
        '/api/reports/',
        data: {
          'resource': resourceId,
          'reason': reason,
          'description': description ?? '',
        },
      );

      if (response.statusCode != 201 && response.statusCode != 200) {
        final msg = response.data is Map ? response.data['message']?.toString() : null;
        throw ServerException(message: msg ?? 'Failed to submit report');
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 400 || e.response?.statusCode == 422) {
        final errors = e.response?.data is Map ? e.response?.data['errors'] : null;
        throw ValidationException(
          message: e.response?.data is Map ? e.response?.data['message']?.toString() ?? 'Validation failed' : 'Validation failed',
          errors: errors is Map<String, dynamic>
              ? errors.map((k, v) => MapEntry(k, v is List ? v.map((e) => e.toString()).toList() : [v.toString()]))
              : {},
        );
      }
      final msg = e.response?.data is Map ? e.response?.data['message']?.toString() : null;
      throw ServerException(message: msg ?? e.message ?? 'Server error occurred');
    } catch (e) {
      if (e is ServerException || e is ValidationException) {
        rethrow;
      }
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> createReport({
    required dynamic resourceId,
    required String reason,
    String? description,
  }) {
    return submitReport(
      resourceId: int.tryParse(resourceId.toString()) ?? 0,
      reason: reason,
      description: description,
    );
  }

  @override
  Future<List<ReportModel>> fetchReports({int? page}) async {
    try {
      final response = await dio.get<dynamic>(
        '/api/admin/reports/',
        queryParameters: page != null ? {'page': page} : null,
      );

      final dynamic data = response.data;
      final List<dynamic> results = (data is Map && data['results'] is List)
          ? (data['results'] as List)
          : (data is List ? data : <dynamic>[]);
      return results
          .map((json) => ReportModel.fromJson(Map<String, dynamic>.from(json as Map)))
          .toList();
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> deleteReport({required dynamic reportId}) async {
    try {
      await dio.delete<dynamic>('/api/admin/reports/$reportId/');
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }
}