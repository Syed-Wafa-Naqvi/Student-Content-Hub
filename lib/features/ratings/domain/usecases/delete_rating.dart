import 'package:fpdart/fpdart.dart';
import '../../../../core/errors/failures.dart';
import '../repositories/rating_repository.dart';

class DeleteRating {
  final RatingRepository repository;
  DeleteRating(this.repository);

  Future<Either<Failure, void>> call(int ratingId) =>
      repository.deleteRating(ratingId);
}
