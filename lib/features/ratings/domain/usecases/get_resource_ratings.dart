import 'package:fpdart/fpdart.dart';
import '../../../../core/errors/failures.dart';
import '../entities/rating.dart';
import '../repositories/rating_repository.dart';

class GetResourceRatings {
  final RatingRepository repository;
  GetResourceRatings(this.repository);

  Future<Either<Failure, List<Rating>>> call(int resourceId) =>
      repository.getRatingsForResource(resourceId);
}
