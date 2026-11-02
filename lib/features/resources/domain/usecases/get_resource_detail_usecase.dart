import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';
import '../../../../core/errors/failures.dart';
import '../entities/resource.dart';
import '../repositories/resource_repository.dart';
import '../../presentation/providers/resource_list_provider.dart';

final getResourceDetailUseCaseProvider = Provider<GetResourceDetailUseCase>((ref) {
  final repository = ref.watch(resourceRepositoryProvider);
  return GetResourceDetailUseCase(repository);
});

class GetResourceDetailUseCase {
  final ResourceRepository repository;

  GetResourceDetailUseCase(this.repository);

  Future<Either<Failure, Resource>> call(dynamic resourceId) async {
    return await repository.getResourceDetail(resourceId);
  }
}