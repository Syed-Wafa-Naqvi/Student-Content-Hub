import 'package:dio/dio.dart';
import '../../../../core/errors/exceptions.dart';
import '../models/rating_model.dart';

abstract class RatingRemoteDataSource {
  Future<List<RatingModel>> getRatingsForResource(int resourceId);
  Future<RatingModel> createOrUpdateRating({
    required int resourceId,
    required int score,
    String? comment,
  });
  Future<RatingModel> rateResource({
    required int resourceId,
    required int rating,
    String? comment,
  });
  Future<RatingModel> updateRating({
    required int ratingId,
    required int rating,
    String? comment,
  });
  Future<void> deleteRating(int ratingId);
}

class RatingRemoteDataSourceImpl implements RatingRemoteDataSource {
  final Dio dio;

  RatingRemoteDataSourceImpl({required this.dio});

  @override
  Future<List<RatingModel>> getRatingsForResource(int resourceId) async {
    try {
      final response = await dio.get<dynamic>('/api/resources/$resourceId/ratings/');
      final dynamic data = response.data;
      List<dynamic> results;

      if (data is List) {
        results = data;
      } else if (data is Map && data.containsKey('results')) {
        results = (data['results'] as List?) ?? [];
      } else if (data is Map && data.containsKey('data')) {
        results = (data['data'] as List?) ?? [];
      } else {
        results = [];
      }

      return results
          .map((json) => RatingModel.fromJson(Map<String, dynamic>.from(json as Map)))
          .toList();
    } on DioException catch (e) {
      throw ServerException(
        message: e.response?.data is Map ? e.response?.data['message']?.toString() ?? 'Failed to fetch ratings' : 'Failed to fetch ratings',
      );
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<RatingModel> createOrUpdateRating({
    required int resourceId,
    required int score,
    String? comment,
  }) async {
    try {
      final response = await dio.post<dynamic>(
        '/api/resources/$resourceId/ratings/',
        data: {
          'score': score,
          if (comment != null) 'comment': comment,
        },
      );

      final dynamic data = response.data;
      final Map<String, dynamic> ratingJson = data is Map
          ? Map<String, dynamic>.from((data.containsKey('data') ? data['data'] : data) as Map)
          : {};

      return RatingModel.fromJson(ratingJson);
    } on DioException catch (e) {
      throw ServerException(
        message: e.response?.data is Map ? e.response?.data['message']?.toString() ?? 'Failed to submit rating' : 'Failed to submit rating',
      );
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<RatingModel> rateResource({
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
  Future<RatingModel> updateRating({
    required int ratingId,
    required int rating,
    String? comment,
  }) {
    return createOrUpdateRating(
      resourceId: ratingId,
      score: rating,
      comment: comment,
    );
  }

  @override
  Future<void> deleteRating(int ratingId) async {
    try {
      await dio.delete<dynamic>('/api/ratings/$ratingId/');
    } on DioException catch (e) {
      throw ServerException(
        message: e.response?.data is Map ? e.response?.data['message']?.toString() ?? 'Failed to delete rating' : 'Failed to delete rating',
      );
    } catch (e) {
      throw ServerException(message: e.toString());
    }
  }
}