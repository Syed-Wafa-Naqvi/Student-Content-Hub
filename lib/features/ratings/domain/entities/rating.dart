import 'package:equatable/equatable.dart';

class Rating extends Equatable {
  final int id;
  final int resourceId;
  final int userId;
  final String userName;
  final int score;
  final String? comment;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Rating({
    required this.id,
    required this.resourceId,
    required this.userId,
    required this.userName,
    required this.score,
    this.comment,
    required this.createdAt,
    required this.updatedAt,
  });

  @override
  List<Object?> get props => [
        id,
        resourceId,
        userId,
        userName,
        score,
        comment,
        createdAt,
        updatedAt,
      ];
}

typedef RatingEntity = Rating;