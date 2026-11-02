import '../../../../core/errors/failures.dart';
import '../../domain/entities/resource.dart';

abstract class ResourceListState {
  final List<Resource> resources;
  final String? searchQuery;
  final Map<String, dynamic> filters;

  const ResourceListState({
    this.resources = const [],
    this.searchQuery,
    this.filters = const {},
  });

  const factory ResourceListState.initial() = ResourceListInitial;
  const factory ResourceListState.loading() = ResourceListLoading;
  const factory ResourceListState.loadingMore({
    List<Resource> resources,
    String? searchQuery,
    Map<String, dynamic> filters,
  }) = ResourceListLoadingMore;
  const factory ResourceListState.loaded({
    required List<Resource> resources,
    bool hasMore,
    String? searchQuery,
    Map<String, dynamic> filters,
  }) = ResourceListLoaded;
  const factory ResourceListState.empty() = ResourceListEmpty;
  const factory ResourceListState.error({required Failure failure}) = ResourceListError;

  T when<T>({
    required T Function(List<Resource> resources) data,
    required T Function() loading,
    required T Function(Object error, StackTrace? stackTrace) error,
  }) {
    if (this is ResourceListLoading && resources.isEmpty) {
      return loading();
    } else if (this is ResourceListError) {
      final err = (this as ResourceListError).failure;
      return error(err.message, StackTrace.current);
    } else {
      return data(resources);
    }
  }
}

class ResourceListInitial extends ResourceListState {
  const ResourceListInitial() : super();
}

class ResourceListLoading extends ResourceListState {
  const ResourceListLoading() : super();
}

class ResourceListLoadingMore extends ResourceListState {
  const ResourceListLoadingMore({
    super.resources = const [],
    super.searchQuery,
    super.filters = const {},
  });
}

class ResourceListLoaded extends ResourceListState {
  final bool hasMore;

  const ResourceListLoaded({
    required super.resources,
    this.hasMore = false,
    super.searchQuery,
    super.filters = const {},
  });
}

class ResourceListEmpty extends ResourceListState {
  const ResourceListEmpty() : super();
}

class ResourceListError extends ResourceListState {
  final Failure failure;

  const ResourceListError({required this.failure}) : super();
}
