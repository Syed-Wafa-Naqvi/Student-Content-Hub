import 'dart:io';
import 'package:dio/dio.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../ratings/domain/entities/rating.dart';
import '../../domain/entities/resource.dart';
import '../../domain/repositories/resource_repository.dart';
import '../datasources/resource_remote_data_source.dart';

class ResourceRepositoryImpl implements ResourceRepository {
  final ResourceRemoteDataSource remoteDataSource;

  ResourceRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, List<Resource>>> getResources({
    int page = 1,
    int limit = 10,
    String? query,
    String? searchQuery,
    String? search,
    String? course,
    String? courseId,
    dynamic semester,
    String? resourceType,
    String? type,
    String? sortBy,
    Map<String, dynamic>? filters,
  }) async {
    try {
      final s = search ?? searchQuery ?? query;
      final c = course ?? courseId;
      final t = resourceType ?? type;
      final sem = semester?.toString();
      final resourceModels = await remoteDataSource.getResources(
        page: page,
        search: s,
        course: c,
        semester: sem,
        type: t,
      );
      final resources = resourceModels.map((model) => model.toEntity()).toList();
      return Right(resources);
    } on Failure catch (f) {
      return Left(f);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, Resource>> getResourceDetails(String id) async {
    try {
      final resourceModel = await remoteDataSource.getResourceDetails(id);
      return Right(resourceModel.toEntity());
    } on Failure catch (f) {
      return Left(f);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, Resource>> getResourceDetail(dynamic id) {
    return getResourceDetails(id.toString());
  }

  @override
  Future<Either<Failure, Resource>> uploadResource({
    required File file,
    required String title,
    required String description,
    String? course,
    String? courseCode,
    dynamic semester,
    required String resourceType,
    String? versionNotes,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    try {
      final cCode = courseCode ?? course ?? '';
      final sem = semester?.toString() ?? '1';
      final result = await remoteDataSource.uploadResource(
        file: file,
        title: title,
        description: description,
        courseCode: cCode,
        semester: sem,
        resourceType: resourceType,
      );
      return result.map((model) => model.toEntity());
    } on Failure catch (f) {
      return Left(f);
    } on ValidationException catch (e) {
      return Left(ValidationFailure(message: e.message, errors: e.errors));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, ResourceVersion>> uploadNewVersion({
    required String resourceId,
    required File file,
    required String changeLog,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    try {
      final versionModel = await remoteDataSource.createNewVersion(
        resourceId: resourceId,
        file: file,
        changeLog: changeLog,
      );
      final resource = versionModel.toEntity();
      if (resource.latestVersion != null) {
        return Right(resource.latestVersion!);
      }
      return Right(ResourceVersion(
        id: 0,
        resourceId: int.tryParse(resourceId) ?? 0,
        versionNumber: 1,
        fileUrl: '',
        fileName: file.path.split('/').last,
        fileSize: file.lengthSync(),
        fileHash: '',
        createdAt: DateTime.now(),
      ));
    } on Failure catch (f) {
      return Left(f);
    } on ValidationException catch (e) {
      return Left(ValidationFailure(message: e.message, errors: e.errors));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, File>> downloadResourceFile({
    required String url,
    required String savePath,
    void Function(int received, int total)? onReceiveProgress,
  }) async {
    try {
      final dio = Dio();
      await dio.download(
        url,
        savePath,
        onReceiveProgress: onReceiveProgress,
      );
      return Right(File(savePath));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, Rating>> rateResource({
    required String resourceId,
    required int rating,
    String? comment,
  }) async {
    try {
      final ratingModel = await remoteDataSource.rateResource(
        resourceId: resourceId,
        rating: rating,
        comment: comment,
      );
      return Right(ratingModel.toEntity());
    } on Failure catch (f) {
      return Left(f);
    } on ValidationException catch (e) {
      return Left(ValidationFailure(message: e.message, errors: e.errors));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> reportResource({
    required String resourceId,
    required String reason,
    String? description,
    String? details,
  }) async {
    try {
      await remoteDataSource.reportResource(
        resourceId: resourceId,
        reason: reason,
        details: details ?? description,
      );
      return const Right(null);
    } on Failure catch (f) {
      return Left(f);
    } on ValidationException catch (e) {
      return Left(ValidationFailure(message: e.message, errors: e.errors));
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteResource(dynamic id) async {
    try {
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }
}