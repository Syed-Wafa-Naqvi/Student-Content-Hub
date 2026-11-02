import 'dart:io';
import 'package:dio/dio.dart';
import 'package:fpdart/fpdart.dart';
import '../../../../core/errors/failures.dart';
import '../models/resource_model.dart';
import '../models/resource_version_model.dart';
import '../../../ratings/data/models/rating_model.dart';

abstract class ResourceRemoteDataSource {
  Future<List<ResourceModel>> getResources({
    int page = 1,
    String? search,
    String? course,
    String? semester,
    String? type,
  });

  Future<ResourceModel> getResourceDetails(String id);

  Future<Either<Failure, ResourceModel>> uploadResource({
    required File file,
    required String title,
    required String description,
    required String courseCode,
    required String semester,
    required String resourceType,
  });

  Future<ResourceModel> createNewVersion({
    required String resourceId,
    required File file,
    required String changeLog,
  });

  Future<List<ResourceVersionModel>> getVersionHistory(String resourceId);

  Future<RatingModel> rateResource({
    required String resourceId,
    required int rating,
    String? comment,
  });

  Future<void> reportResource({
    required String resourceId,
    required String reason,
    String? details,
  });
}

class ResourceRemoteDataSourceImpl implements ResourceRemoteDataSource {
  final Dio dio;

  ResourceRemoteDataSourceImpl({required this.dio});

  @override
  Future<List<ResourceModel>> getResources({
    int page = 1,
    String? search,
    String? course,
    String? semester,
    String? type,
  }) async {
    try {
      final queryParameters = <String, dynamic>{
        'page': page,
        if (search != null && search.isNotEmpty) 'search': search,
        if (course != null && course.isNotEmpty) 'course': course,
        if (semester != null && semester.isNotEmpty) 'semester': semester,
        if (type != null && type.isNotEmpty) 'resource_type': type,
      };

      final response = await dio.get<dynamic>(
        '/api/resources/',
        queryParameters: queryParameters,
      );

      final dynamic data = response.data;
      final List<dynamic> results = (data is Map && data['results'] is List)
          ? (data['results'] as List)
          : (data is Map && data['data'] is List)
              ? (data['data'] as List)
              : (data is List ? data : <dynamic>[]);
      
      return results.map((json) => ResourceModel.fromJson(Map<String, dynamic>.from(json as Map))).toList();
    } on DioException catch (e) {
      throw _handleDioError(e);
    } catch (e) {
      throw ServerFailure(message: e.toString());
    }
  }

  @override
  Future<ResourceModel> getResourceDetails(String id) async {
    try {
      final response = await dio.get<dynamic>('/api/resources/$id/');
      return ResourceModel.fromJson(Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (e) {
      throw _handleDioError(e);
    } catch (e) {
      throw ServerFailure(message: e.toString());
    }
  }

  @override
  Future<Either<Failure, ResourceModel>> uploadResource({
    required File file,
    required String title,
    required String description,
    required String courseCode,
    required String semester,
    required String resourceType,
  }) async {
    try {
      String fileName = file.path.split('/').last;
      FormData formData = FormData.fromMap({
        'title': title,
        'description': description,
        'course_code': courseCode,
        'semester': semester,
        'resource_type': resourceType,
        'file': await MultipartFile.fromFile(file.path, filename: fileName),
      });

      final response = await dio.post<dynamic>(
        '/api/resources/',
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
        ),
      );

      return Right(ResourceModel.fromJson(Map<String, dynamic>.from(response.data as Map)));
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) {
        final duplicateData = e.response?.data;
        if (duplicateData is Map && duplicateData['existing_resource'] != null) {
          return Left(ValidationFailure(
            message: duplicateData['message']?.toString() ?? 'Duplicate resource detected.',
            errors: {'duplicate': duplicateData['existing_resource'].toString()},
          ));
        }
      }
      return Left(_handleDioError(e));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<ResourceModel> createNewVersion({
    required String resourceId,
    required File file,
    required String changeLog,
  }) async {
    try {
      String fileName = file.path.split('/').last;
      FormData formData = FormData.fromMap({
        'change_log': changeLog,
        'file': await MultipartFile.fromFile(file.path, filename: fileName),
      });

      final response = await dio.post<dynamic>(
        '/api/resources/$resourceId/versions/',
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
        ),
      );

      return ResourceModel.fromJson(Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (e) {
      throw _handleDioError(e);
    } catch (e) {
      throw ServerFailure(message: e.toString());
    }
  }

  @override
  Future<List<ResourceVersionModel>> getVersionHistory(String resourceId) async {
    try {
      final response = await dio.get<dynamic>('/api/resources/$resourceId/versions/');
      final dynamic respData = response.data;
      final List<dynamic> data = (respData is Map && respData['results'] is List)
          ? (respData['results'] as List)
          : (respData is List ? respData : <dynamic>[]);
      return data.map((json) => ResourceVersionModel.fromJson(Map<String, dynamic>.from(json as Map))).toList();
    } on DioException catch (e) {
      throw _handleDioError(e);
    } catch (e) {
      throw ServerFailure(message: e.toString());
    }
  }

  @override
  Future<RatingModel> rateResource({
    required String resourceId,
    required int rating,
    String? comment,
  }) async {
    try {
      final response = await dio.post<dynamic>(
        '/api/resources/$resourceId/ratings/',
        data: {
          'rating': rating,
          if (comment != null) 'comment': comment,
        },
      );
      return RatingModel.fromJson(Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (e) {
      throw _handleDioError(e);
    } catch (e) {
      throw ServerFailure(message: e.toString());
    }
  }

  @override
  Future<void> reportResource({
    required String resourceId,
    required String reason,
    String? details,
  }) async {
    try {
      await dio.post<dynamic>(
        '/api/resources/$resourceId/reports/',
        data: {
          'reason': reason,
          if (details != null) 'details': details,
        },
      );
    } on DioException catch (e) {
      throw _handleDioError(e);
    } catch (e) {
      throw ServerFailure(message: e.toString());
    }
  }

  Failure _handleDioError(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return const NetworkFailure(message: 'Network connection error. Please check your internet.');
    }

    if (e.response != null) {
      final statusCode = e.response?.statusCode;
      final data = e.response?.data;
      String message = 'Server error occurred';
      Map<String, dynamic> errors = {};

      if (data is Map) {
        message = data['message']?.toString() ?? data['detail']?.toString() ?? message;
        if (data['errors'] is Map) {
          errors = Map<String, dynamic>.from(data['errors'] as Map);
        }
      }

      if (statusCode == 401) {
        return AuthFailure(message: message);
      } else if (statusCode == 422 || statusCode == 400) {
        return ValidationFailure(message: message, errors: errors);
      } else {
        return ServerFailure(message: message);
      }
    }

    return ServerFailure(message: e.message ?? 'Unknown server error');
  }
}