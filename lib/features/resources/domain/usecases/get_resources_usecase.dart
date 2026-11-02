import 'package:fpdart/fpdart.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/resource.dart';
import '../repositories/resource_repository.dart';

class GetResourcesParams {
  final int page;
  final int limit;
  final String? searchQuery;
  final String? courseId;
  final String? semester;
  final String? resourceType;

  const GetResourcesParams({
    this.page = 1,
    this.limit = 10,
    this.searchQuery,
    this.courseId,
    this.semester,
    this.resourceType,
  });

  Map<String, dynamic> toMap() {
    return {
      'page': page,
      'limit': limit,
      if (searchQuery != null && searchQuery!.isNotEmpty) 'search': searchQuery,
      if (courseId != null && courseId!.isNotEmpty) 'course': courseId,
      if (semester != null && semester!.isNotEmpty) 'semester': semester,
      if (resourceType != null && resourceType!.isNotEmpty) 'type': resourceType,
    };
  }
}

class GetResourcesUseCase implements UseCase<List<Resource>, GetResourcesParams> {
  final ResourceRepository repository;

  GetResourcesUseCase(this.repository);

  @override
  Future<Either<Failure, List<Resource>>> call(GetResourcesParams params) async {
    return await repository.getResources(
      page: params.page,
      limit: params.limit,
      searchQuery: params.searchQuery,
      courseId: params.courseId,
      semester: params.semester,
      resourceType: params.resourceType,
    );
  }
}