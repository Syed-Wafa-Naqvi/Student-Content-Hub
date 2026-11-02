import 'package:fpdart/fpdart.dart';
import '../../../../core/errors/failures.dart';
import '../entities/rating.dart';
import '../repositories/rating_repository.dart';

class UpsertRating {
  final RatingRepository repository;
  UpsertRating(this.repository);

  Future<Either<Failure, Rating>> call({
    required int resourceId,
    required int score,
    String? comment,
  }) =>
      repository.createOrUpdateRating(
        resourceId: resourceId,
        score: score,
        comment: comment,
      );
}
