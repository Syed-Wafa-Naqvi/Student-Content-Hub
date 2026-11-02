import 'dart:convert';
import '../../domain/entities/resource.dart';
import 'resource_version_model.dart';

class ResourceModel extends Resource {
  const ResourceModel({
    required super.id,
    required super.title,
    required super.description,
    required super.courseCode,
    required super.semester,
    required super.resourceType,
    required super.uploaderId,
    required super.uploaderName,
    required super.averageRating,
    required super.ratingsCount,
    required super.createdAt,
    required super.updatedAt,
    required super.versions,
  });

  factory ResourceModel.fromJson(Map<String, dynamic> json) {
    var versionsList = <ResourceVersionModel>[];
    if (json['versions'] != null && json['versions'] is List) {
      versionsList = (json['versions'] as List)
          .map((v) =>
              ResourceVersionModel.fromJson(Map<String, dynamic>.from(v as Map)))
          .toList();
    }

    return ResourceModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      courseCode: json['course_code']?.toString() ??
          json['courseCode']?.toString() ??
          json['course']?.toString() ??
          '',
      semester: json['semester']?.toString() ?? '',
      resourceType: json['resource_type']?.toString() ??
          json['resourceType']?.toString() ??
          json['type']?.toString() ??
          '',
      uploaderId: json['uploader'] is int
          ? json['uploader'] as int
          : (json['uploader_id'] is int
              ? json['uploader_id'] as int
              : int.tryParse(json['uploader']?.toString() ?? '0') ?? 0),
      uploaderName: json['uploader_name']?.toString() ??
          json['uploaderName']?.toString() ??
          'Unknown',
      averageRating: json['average_rating'] != null
          ? double.tryParse(json['average_rating'].toString()) ?? 0.0
          : 0.0,
      ratingsCount: json['ratings_count'] is int
          ? json['ratings_count'] as int
          : int.tryParse(json['ratings_count']?.toString() ?? '0') ?? 0,
      versions: versionsList,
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
      'title': title,
      'description': description,
      'course_code': courseCode,
      'semester': semester,
      'resource_type': resourceType,
      'uploader': uploaderId,
      'uploader_name': uploaderName,
      'average_rating': averageRating,
      'ratings_count': ratingsCount,
      'versions': versions
          .map((v) => v is ResourceVersionModel ? v.toJson() : null)
          .where((v) => v != null)
          .toList(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory ResourceModel.fromEntity(Resource entity) {
    return ResourceModel(
      id: entity.id,
      title: entity.title,
      description: entity.description,
      courseCode: entity.courseCode,
      semester: entity.semester,
      resourceType: entity.resourceType,
      uploaderId: entity.uploaderId,
      uploaderName: entity.uploaderName,
      averageRating: entity.averageRating,
      ratingsCount: entity.ratingsCount,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
      versions: entity.versions
          .map((v) => v is ResourceVersionModel
              ? v
              : ResourceVersionModel.fromEntity(v))
          .toList(),
    );
  }

  Resource toEntity() => this;

  static List<ResourceModel> listFromJson(List<dynamic> jsonList) {
    return jsonList
        .map((json) =>
            ResourceModel.fromJson(Map<String, dynamic>.from(json as Map)))
        .toList();
  }

  static String listToJson(List<ResourceModel> models) {
    return json.encode(models.map((model) => model.toJson()).toList());
  }
}