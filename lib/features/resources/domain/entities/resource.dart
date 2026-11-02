import 'package:equatable/equatable.dart';
import 'resource_version.dart';
export 'resource_version.dart';

class Resource extends Equatable {
  final int id;
  final String title;
  final String description;
  final String courseCode;
  final String semester;
  final String resourceType;
  final int uploaderId;
  final String uploaderName;
  final double averageRating;
  final int ratingsCount;
  final List<ResourceVersion> versions;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Resource({
    required this.id,
    required this.title,
    required this.description,
    required this.courseCode,
    required this.semester,
    required this.resourceType,
    required this.uploaderId,
    required this.uploaderName,
    required this.averageRating,
    required this.ratingsCount,
    required this.versions,
    required this.createdAt,
    required this.updatedAt,
  });

  ResourceVersion? get latestVersion {
    if (versions.isEmpty) return null;
    return versions.reduce((curr, next) =>
        curr.versionNumber > next.versionNumber ? curr : next);
  }

  String get fileType => latestVersion?.fileType ?? 'pdf';
  String get version => latestVersion != null ? 'v${latestVersion!.versionNumber}' : 'v1.0';
  int get fileSize => latestVersion?.fileSize ?? 0;
  String get fileUrl => latestVersion?.fileUrl ?? '';
  int get totalRatings => ratingsCount;

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        courseCode,
        semester,
        resourceType,
        uploaderId,
        uploaderName,
        averageRating,
        ratingsCount,
        versions,
        createdAt,
        updatedAt,
      ];
}