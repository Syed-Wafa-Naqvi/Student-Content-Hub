import 'package:fpdart/fpdart.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../domain/entities/rating.dart';
import '../../domain/repositories/rating_repository.dart';
import '../datasources/rating_remote_datasource.dart';

class RatingRepositoryImpl implements RatingRepository {
  final RatingRemoteDataSource remoteDataSource;

  RatingRepositoryImpl({required this.remoteDataSource});

  @override
  Future<Either<Failure, List<Rating>>> getRatingsForResource(int resourceId) async {
    try {
      final ratingModels = await remoteDataSource.getRatingsForResource(resourceId);
      final ratings = ratingModels.map((model) => model.toEntity()).toList();
      return Right(ratings);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, Rating>> getUserRatingForResource(int resourceId) async {
    try {
      final ratings = await remoteDataSource.getRatingsForResource(resourceId);
      if (ratings.isNotEmpty) {
        return Right(ratings.first.toEntity());
      }
      return const Left(NotFoundFailure(message: 'Rating not found'));
    } catch (e) {
      return Left(ServerFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, Rating>> createOrUpdateRating({
    required int resourceId,
    required int score,
    String? comment,
  }) async {
    try {
      final ratingModel = await remoteDataSource.createOrUpdateRating(
        resourceId: resourceId,
        score: score,
        comment: comment,
      );
      return Right(ratingModel.toEntity());
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on ValidationException catch (e) {
      return Left(ValidationFailure(message: e.message, errors: e.errors));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, Rating>> rateResource({
    required int resourceId,
    required int rating,
    String? comment,
  }) {
    return createOrUpdateRating(
      resourceId: resourceId,
      score: rating,
      comment: comment,
    );
  }

  @override
  Future<Either<Failure, Rating>> updateRating({
    required int ratingId,
    required int rating,
    String? comment,
  }) async {
    try {
      final ratingModel = await remoteDataSource.updateRating(
        ratingId: ratingId,
        rating: rating,
        comment: comment,
      );
      return Right(ratingModel.toEntity());
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } on ValidationException catch (e) {
      return Left(ValidationFailure(message: e.message, errors: e.errors));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteRating(int ratingId) async {
    try {
      await remoteDataSource.deleteRating(ratingId);
      return const Right(null);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(message: e.message));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }
}