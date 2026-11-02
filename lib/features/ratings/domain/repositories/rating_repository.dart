import 'package:fpdart/fpdart.dart';
import '../../../../core/errors/failures.dart';
import '../entities/rating.dart';

abstract class RatingRepository {
  Future<Either<Failure, List<Rating>>> getRatingsForResource(int resourceId);

  Future<Either<Failure, Rating>> getUserRatingForResource(int resourceId);

  Future<Either<Failure, Rating>> createOrUpdateRating({
    required int resourceId,
    required int score,
    String? comment,
  });

  Future<Either<Failure, Rating>> rateResource({
    required int resourceId,
    required int rating,
    String? comment,
  });

  Future<Either<Failure, Rating>> updateRating({
    required int ratingId,
    required int rating,
    String? comment,
  });

  Future<Either<Failure, void>> deleteRating(int ratingId);
}