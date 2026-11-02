import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../domain/entities/resource.dart';
import '../../domain/repositories/resource_repository.dart';
import '../../domain/usecases/get_resource_detail_usecase.dart';
import 'resource_list_provider.dart';

final resourceDetailNotifierProvider = StateNotifierProvider.family<
    ResourceDetailNotifier, AsyncValue<Resource>, int>((ref, resourceId) {
  final repository = ref.watch(resourceRepositoryProvider);
  final getResourceDetail = ref.watch(getResourceDetailUseCaseProvider);
  return ResourceDetailNotifier(
    resourceId: resourceId,
    repository: repository,
    getResourceDetail: getResourceDetail,
  );
});

final resourceDetailProvider =
    Provider.family<AsyncValue<Resource>, int>((ref, resourceId) {
  return ref.watch(resourceDetailNotifierProvider(resourceId));
});

class ResourceDetailNotifier extends StateNotifier<AsyncValue<Resource>> {
  final int resourceId;
  final ResourceRepository repository;
  final GetResourceDetailUseCase getResourceDetail;

  ResourceDetailNotifier({
    required this.resourceId,
    required this.repository,
    required this.getResourceDetail,
  }) : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load() async {
    state = const AsyncValue.loading();
    final result = await getResourceDetail(resourceId);
    state = result.fold(
      (failure) => AsyncValue.error(failure.message, StackTrace.current),
      (resource) => AsyncValue.data(resource),
    );
  }

  Future<void> refresh() async {
    await load();
  }

  Future<bool> reportResource(String reason, [String? description]) async {
    final result = await repository.reportResource(
      resourceId: resourceId.toString(),
      reason: reason,
      description: description,
    );
    return result.fold(
      (failure) => false,
      (_) => true,
    );
  }

  Future<bool> rateResource(int rating, [String? comment]) async {
    final result = await repository.rateResource(
      resourceId: resourceId.toString(),
      rating: rating,
      comment: comment,
    );
    return result.fold(
      (failure) => false,
      (_) {
        load();
        return true;
      },
    );
  }

  Future<void> downloadResource(BuildContext context) async {
    final currentResource = state.valueOrNull;
    final fileUrl = currentResource?.fileUrl ?? '';

    if (currentResource == null || fileUrl.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File download URL is not available')),
        );
      }
      return;
    }

    try {
      final tempDir = await getTemporaryDirectory();
      final fileName = Uri.parse(fileUrl).pathSegments.isNotEmpty
          ? Uri.parse(fileUrl).pathSegments.last
          : 'resource_${currentResource.id}.pdf';
      final savePath = '${tempDir.path}/$fileName';

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Download started...')),
        );
      }

      final result = await repository.downloadResourceFile(
        url: fileUrl,
        savePath: savePath,
      );

      result.fold(
        (failure) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Download failed: ${failure.message}')),
            );
          }
        },
        (downloadedFile) async {
          final openResult = await OpenFilex.open(downloadedFile.path);
          if (context.mounted && openResult.type != ResultType.done) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Open file result: ${openResult.message}')),
            );
          }
        },
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download failed: $error')),
        );
      }
    }
  }
}