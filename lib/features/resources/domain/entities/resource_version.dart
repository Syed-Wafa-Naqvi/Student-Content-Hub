import 'package:equatable/equatable.dart';

class ResourceVersion extends Equatable {
  final int id;
  final int resourceId;
  final int versionNumber;
  final String fileUrl;
  final String fileName;
  final int fileSize;
  final String fileHash;
  final String changelog;
  final String fileType;
  final bool isLatest;
  final DateTime createdAt;

  const ResourceVersion({
    required this.id,
    this.resourceId = 0,
    required this.versionNumber,
    required this.fileUrl,
    this.fileName = '',
    this.fileSize = 0,
    this.fileHash = '',
    this.changelog = '',
    this.fileType = 'pdf',
    this.isLatest = false,
    required this.createdAt,
  });

  String get changeLog => changelog;

  @override
  List<Object?> get props => [
        id,
        resourceId,
        versionNumber,
        fileUrl,
        fileName,
        fileSize,
        fileHash,
        changelog,
        fileType,
        isLatest,
        createdAt,
      ];
}