import 'dart:convert';
import '../../domain/entities/resource_version.dart';

class ResourceVersionModel extends ResourceVersion {
  const ResourceVersionModel({
    required super.id,
    super.resourceId = 0,
    required super.versionNumber,
    required super.fileUrl,
    super.fileName = '',
    super.fileSize = 0,
    super.fileHash = '',
    super.changelog = '',
    super.fileType = 'pdf',
    super.isLatest = false,
    required super.createdAt,
  });

  factory ResourceVersionModel.fromJson(Map<String, dynamic> json) {
    return ResourceVersionModel(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      resourceId: json['resource'] is int
          ? json['resource'] as int
          : int.tryParse(json['resource']?.toString() ?? json['resource_id']?.toString() ?? '0') ?? 0,
      versionNumber: json['version_number'] is int
          ? json['version_number'] as int
          : int.tryParse(json['version_number']?.toString() ?? '1') ?? 1,
      fileUrl: json['file']?.toString() ?? json['file_url']?.toString() ?? '',
      fileName: json['file_name']?.toString() ??
          (json['file'] != null ? json['file'].toString().split('/').last : ''),
      fileSize: json['file_size'] is int
          ? json['file_size'] as int
          : int.tryParse(json['file_size']?.toString() ?? '0') ?? 0,
      fileHash: json['file_hash']?.toString() ?? '',
      changelog: json['changelog']?.toString() ?? json['change_log']?.toString() ?? '',
      fileType: json['file_type']?.toString() ?? 'pdf',
      isLatest: json['is_latest'] as bool? ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'resource': resourceId,
      'version_number': versionNumber,
      'file': fileUrl,
      'file_name': fileName,
      'file_size': fileSize,
      'file_hash': fileHash,
      'changelog': changelog,
      'file_type': fileType,
      'is_latest': isLatest,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ResourceVersionModel.fromEntity(ResourceVersion entity) {
    return ResourceVersionModel(
      id: entity.id,
      resourceId: entity.resourceId,
      versionNumber: entity.versionNumber,
      fileUrl: entity.fileUrl,
      fileName: entity.fileName,
      fileSize: entity.fileSize,
      fileHash: entity.fileHash,
      changelog: entity.changelog,
      fileType: entity.fileType,
      isLatest: entity.isLatest,
      createdAt: entity.createdAt,
    );
  }

  ResourceVersion toEntity() => this;

  static List<ResourceVersionModel> listFromJson(List<dynamic> jsonList) {
    return jsonList
        .map((json) =>
            ResourceVersionModel.fromJson(Map<String, dynamic>.from(json as Map)))
        .toList();
  }

  static String listToJson(List<ResourceVersionModel> models) {
    return json.encode(models.map((model) => model.toJson()).toList());
  }
}