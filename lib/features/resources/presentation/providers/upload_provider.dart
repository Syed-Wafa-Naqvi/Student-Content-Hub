import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/usecases/upload_resource_usecase.dart';
import '../states/upload_state.dart';

final uploadProvider =
    StateNotifierProvider.autoDispose<UploadNotifier, UploadState>((ref) {
  final uploadResourceUseCase = ref.watch(uploadResourceUseCaseProvider);
  return UploadNotifier(uploadResourceUseCase: uploadResourceUseCase);
});

final uploadNotifierProvider = uploadProvider;

class UploadNotifier extends StateNotifier<UploadState> {
  final UploadResourceUseCase _uploadResourceUseCase;

  UploadNotifier({
    required UploadResourceUseCase uploadResourceUseCase,
  })  : _uploadResourceUseCase = uploadResourceUseCase,
        super(const AsyncData(null));

  Future<void> uploadResource({
    required File file,
    required String title,
    required String description,
    String? courseCode,
    String? course,
    dynamic semester,
    required String resourceType,
    int? parentResourceId,
  }) async {
    state = const AsyncLoading();

    final result = await _uploadResourceUseCase(
      file: file,
      title: title,
      description: description,
      courseCode: courseCode ?? course,
      semester: semester ?? 1,
      resourceType: resourceType,
      parentResourceId: parentResourceId,
    );

    state = result.fold(
      (failure) => AsyncError(failure.message, StackTrace.current),
      (resource) => const AsyncData(null),
    );
  }

  void reset() {
    state = const AsyncData(null);
  }
}