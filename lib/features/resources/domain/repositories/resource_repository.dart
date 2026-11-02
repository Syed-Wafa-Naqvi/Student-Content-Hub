import 'dart:io';
import 'package:fpdart/fpdart.dart';
import '../../../../core/errors/failures.dart';
import '../../../ratings/domain/entities/rating.dart';
import '../entities/resource.dart';

abstract class ResourceRepository {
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
  });

  Future<Either<Failure, Resource>> getResourceDetails(String id);
  Future<Either<Failure, Resource>> getResourceDetail(dynamic id);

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
  });

  Future<Either<Failure, ResourceVersion>> uploadNewVersion({
    required String resourceId,
    required File file,
    required String changeLog,
    void Function(int sent, int total)? onSendProgress,
  });

  Future<Either<Failure, File>> downloadResourceFile({
    required String url,
    required String savePath,
    void Function(int received, int total)? onReceiveProgress,
  });

  Future<Either<Failure, Rating>> rateResource({
    required String resourceId,
    required int rating,
    String? comment,
  });

  Future<Either<Failure, void>> reportResource({
    required String resourceId,
    required String reason,
    String? description,
    String? details,
  });

  Future<Either<Failure, void>> deleteResource(dynamic id);
}