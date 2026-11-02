import 'dart:convert';
import '../../domain/entities/rating.dart';

class RatingModel extends Rating {
  const RatingModel({
    required super.id,
    required super.resourceId,
    required super.userId,
    required super.userName,
    required super.score,
    super.comment,
    required super.createdAt,
    required super.updatedAt,
  });

  factory RatingModel.fromJson(Map<String, dynamic> json) {
    return RatingModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      resourceId: json['resource'] is int
          ? json['resource'] as int
          : int.tryParse(json['resource']?.toString() ?? '0') ?? 0,
      userId: json['user'] is int
          ? json['user'] as int
          : int.tryParse(json['user']?.toString() ?? '0') ?? 0,
      userName: json['user_name']?.toString() ?? json['username']?.toString() ?? 'Anonymous',
      score: json['score'] is int
          ? json['score'] as int
          : int.tryParse(json['score']?.toString() ?? '0') ?? 0,
      comment: json['comment']?.toString(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'resource': resourceId,
      'user': userId,
      'user_name': userName,
      'score': score,
      'comment': comment,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  Map<String, dynamic> toCreationJson() {
    return {
      'resource': resourceId,
      'score': score,
      if (comment != null) 'comment': comment,
    };
  }

  factory RatingModel.fromEntity(Rating entity) {
    return RatingModel(
      id: entity.id,
      resourceId: entity.resourceId,
      userId: entity.userId,
      userName: entity.userName,
      score: entity.score,
      comment: entity.comment,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
    );
  }

  Rating toEntity() => this;

  RatingModel copyWith({
    int? id,
    int? resourceId,
    int? userId,
    String? userName,
    int? score,
    String? comment,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RatingModel(
      id: id ?? this.id,
      resourceId: resourceId ?? this.resourceId,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      score: score ?? this.score,
      comment: comment ?? this.comment,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static List<RatingModel> listFromJson(List<dynamic> jsonList) {
    return jsonList
        .map((json) => RatingModel.fromJson(Map<String, dynamic>.from(json as Map)))
        .toList();
  }

  static String listToJson(List<RatingModel> models) {
    return json.encode(models.map((model) => model.toJson()).toList());
  }
}