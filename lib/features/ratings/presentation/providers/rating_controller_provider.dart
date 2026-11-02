import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/repositories/rating_repository.dart';
import 'rating_provider.dart';

final ratingControllerProvider = StateNotifierProvider.family<
    RatingController, AsyncValue<void>, int>((ref, resourceId) {
  final repository = ref.watch(ratingRepositoryProvider);
  return RatingController(
    repository: repository,
    resourceId: resourceId,
  );
});

class RatingController extends StateNotifier<AsyncValue<void>> {
  final RatingRepository repository;
  final int resourceId;

  RatingController({
    required this.repository,
    required this.resourceId,
  }) : super(const AsyncData(null));

  Future<bool> submitRating({required int rating, String? comment}) async {
    state = const AsyncLoading();
    final result = await repository.createOrUpdateRating(
      resourceId: resourceId,
      score: rating,
      comment: comment?.isEmpty == true ? null : comment,
    );

    return result.fold(
      (failure) {
        state = AsyncError(failure.message, StackTrace.current);
        return false;
      },
      (r) {
        state = const AsyncData(null);
        return true;
      },
    );
  }
}
