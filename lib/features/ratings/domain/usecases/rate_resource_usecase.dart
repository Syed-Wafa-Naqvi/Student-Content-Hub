import 'package:fpdart/fpdart.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/errors/failures.dart';
import '../entities/rating.dart';
import '../repositories/rating_repository.dart';

class RateResourceParams extends Equatable {
  final int resourceId;
  final int score;
  final String? comment;

  const RateResourceParams({
    required this.resourceId,
    required this.score,
    this.comment,
  });

  @override
  List<Object?> get props => [resourceId, score, comment];
}

class RateResourceUseCase {
  final RatingRepository repository;

  const RateResourceUseCase(this.repository);

  Future<Either<Failure, Rating>> call(RateResourceParams params) async {
    if (params.score < 1 || params.score > 5) {
      return const Left(
        ValidationFailure(
          message: 'Rating score must be an integer between 1 and 5.',
        ),
      );
    }

    return await repository.createOrUpdateRating(
      resourceId: params.resourceId,
      score: params.score,
      comment: params.comment,
    );
  }
}