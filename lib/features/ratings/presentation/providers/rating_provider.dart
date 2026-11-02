import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../data/datasources/rating_remote_datasource.dart';
import '../../data/repositories/rating_repository_impl.dart';
import '../../domain/entities/rating.dart';
import '../../domain/repositories/rating_repository.dart';
import '../../domain/usecases/delete_rating.dart';
import '../../domain/usecases/get_resource_ratings.dart';
import '../../domain/usecases/upsert_rating.dart';

final ratingRepositoryProvider = Provider<RatingRepository>((ref) {
  final dioClient = ref.watch(dioClientProvider);
  final remoteDataSource = RatingRemoteDataSourceImpl(dio: dioClient.dio);
  return RatingRepositoryImpl(remoteDataSource: remoteDataSource);
});

final getResourceRatingsUseCaseProvider = Provider<GetResourceRatings>((ref) {
  final repository = ref.watch(ratingRepositoryProvider);
  return GetResourceRatings(repository);
});

final upsertRatingUseCaseProvider = Provider<UpsertRating>((ref) {
  final repository = ref.watch(ratingRepositoryProvider);
  return UpsertRating(repository);
});

final deleteRatingUseCaseProvider = Provider<DeleteRating>((ref) {
  final repository = ref.watch(ratingRepositoryProvider);
  return DeleteRating(repository);
});

final resourceRatingsProvider = StateNotifierProvider.family<
    ResourceRatingsNotifier, AsyncValue<List<Rating>>, int>(
  (ref, resourceId) {
    return ResourceRatingsNotifier(
      getResourceRatings: ref.watch(getResourceRatingsUseCaseProvider),
      upsertRatingUseCase: ref.watch(upsertRatingUseCaseProvider),
      deleteRatingUseCase: ref.watch(deleteRatingUseCaseProvider),
      resourceId: resourceId,
    );
  },
);

class ResourceRatingsNotifier
    extends StateNotifier<AsyncValue<List<Rating>>> {
  final GetResourceRatings getResourceRatings;
  final UpsertRating upsertRatingUseCase;
  final DeleteRating deleteRatingUseCase;
  final int resourceId;

  ResourceRatingsNotifier({
    required this.getResourceRatings,
    required this.upsertRatingUseCase,
    required this.deleteRatingUseCase,
    required this.resourceId,
  }) : super(const AsyncValue.loading()) {
    fetchRatings();
  }

  Future<void> fetchRatings() async {
    state = const AsyncValue.loading();
    final result = await getResourceRatings(resourceId);

    state = result.fold(
      (failure) => AsyncValue.error(failure.message, StackTrace.current),
      (ratings) => AsyncValue.data(ratings),
    );
  }

  Future<bool> upsertRating({required int score, String? comment}) async {
    final result = await upsertRatingUseCase(
      resourceId: resourceId,
      score: score,
      comment: comment,
    );

    return result.fold(
      (failure) => false,
      (updatedRating) {
        state.whenData((ratings) {
          final index =
              ratings.indexWhere((r) => r.userId == updatedRating.userId);
          List<Rating> newRatings;
          if (index >= 0) {
            newRatings = [...ratings];
            newRatings[index] = updatedRating;
          } else {
            newRatings = [updatedRating, ...ratings];
          }
          state = AsyncValue.data(newRatings);
        });
        return true;
      },
    );
  }

  Future<bool> deleteRating(int ratingId) async {
    final result = await deleteRatingUseCase(ratingId);

    return result.fold(
      (failure) => false,
      (_) {
        state.whenData((ratings) {
          final newRatings = ratings.where((r) => r.id != ratingId).toList();
          state = AsyncValue.data(newRatings);
        });
        return true;
      },
    );
  }
}