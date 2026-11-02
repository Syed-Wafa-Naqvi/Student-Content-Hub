import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/errors/failures.dart';
import '../entities/resource.dart';
import '../repositories/resource_repository.dart';
import '../../presentation/providers/resource_list_provider.dart';

class UploadResourceParams {
  final File file;
  final String title;
  final String description;
  final String courseCode;
  final dynamic semester;
  final String resourceType;
  final String? versionNotes;
  final void Function(int sent, int total)? onSendProgress;

  const UploadResourceParams({
    required this.file,
    required this.title,
    required this.description,
    required this.courseCode,
    required this.semester,
    required this.resourceType,
    this.versionNotes,
    this.onSendProgress,
  });
}

final uploadResourceUseCaseProvider = Provider<UploadResourceUseCase>((ref) {
  final repository = ref.watch(resourceRepositoryProvider);
  return UploadResourceUseCase(repository);
});

class UploadResourceUseCase {
  final ResourceRepository _repository;

  const UploadResourceUseCase(this._repository);

  Future<Either<Failure, Resource>> call({
    required File file,
    required String title,
    required String description,
    String? courseCode,
    String? course,
    dynamic semester,
    required String resourceType,
    int? parentResourceId,
    String? versionNotes,
    void Function(int sent, int total)? onProgress,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    if (!file.existsSync()) {
      return const Left(
        ValidationFailure(message: 'The selected file does not exist locally.'),
      );
    }

    final fileSize = await file.length();
    const maxFileSize = 20 * 1024 * 1024; // 20 MB restriction
    if (fileSize > maxFileSize) {
      return const Left(
        ValidationFailure(
          message: 'File size exceeds the maximum allowed limit of 20MB.',
        ),
      );
    }

    if (title.trim().isEmpty) {
      return const Left(
        ValidationFailure(message: 'Resource title cannot be empty.'),
      );
    }

    final cCode = courseCode ?? course ?? '';
    if (cCode.trim().isEmpty) {
      return const Left(
        ValidationFailure(message: 'Course code is required.'),
      );
    }

    return await _repository.uploadResource(
      file: file,
      title: title.trim(),
      description: description.trim(),
      courseCode: cCode.trim().toUpperCase(),
      semester: semester ?? '1',
      resourceType: resourceType,
      versionNotes: versionNotes?.trim(),
      onSendProgress: onProgress ?? onSendProgress,
    );
  }

  Future<Either<Failure, Resource>> execute(UploadResourceParams params) {
    return call(
      file: params.file,
      title: params.title,
      description: params.description,
      courseCode: params.courseCode,
      semester: params.semester,
      resourceType: params.resourceType,
      versionNotes: params.versionNotes,
      onSendProgress: params.onSendProgress,
    );
  }
}