import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/dio_client.dart';
import '../../data/datasources/resource_remote_datasource.dart';
import '../../data/repositories/resource_repository_impl.dart';
import '../../domain/entities/resource.dart';
import '../../domain/repositories/resource_repository.dart';
import '../states/resource_list_state.dart';

final resourceRepositoryProvider = Provider<ResourceRepository>((ref) {
  final dioClient = ref.watch(dioClientProvider);
  final remoteDataSource = ResourceRemoteDataSourceImpl(dio: dioClient.dio);
  return ResourceRepositoryImpl(remoteDataSource: remoteDataSource);
});

final resourceListNotifierProvider =
    StateNotifierProvider.autoDispose<ResourceListNotifier, ResourceListState>((ref) {
  final repository = ref.watch(resourceRepositoryProvider);
  return ResourceListNotifier(repository: repository);
});

class ResourceListNotifier extends StateNotifier<ResourceListState> {
  final ResourceRepository _repository;

  ResourceListNotifier({required ResourceRepository repository})
      : _repository = repository,
        super(const ResourceListState.initial()) {
    loadResources();
  }

  int _currentPage = 1;
  bool _hasMore = true;
  String? _currentSearchQuery;
  Map<String, dynamic> _currentFilters = {};

  Future<void> loadResources({
    String? searchQuery,
    Map<String, dynamic>? filters,
    bool refresh = false,
  }) async {
    if (refresh) {
      _currentPage = 1;
      _hasMore = true;
      _currentSearchQuery = searchQuery;
      _currentFilters = filters ?? {};
      state = const ResourceListState.loading();
    } else {
      if (!_hasMore || state is ResourceListLoadingMore) return;
      state = ResourceListState.loadingMore(
        resources: state.resources,
        searchQuery: _currentSearchQuery,
        filters: _currentFilters,
      );
    }

    final result = await _repository.getResources(
      page: _currentPage,
      search: searchQuery ?? _currentSearchQuery,
      filters: filters ?? _currentFilters,
    );

    result.fold(
      (Failure failure) {
        if (_currentPage == 1) {
          state = ResourceListState.error(failure: failure);
        } else {
          // Revert to loaded state with existing items if pagination fails
          state = ResourceListState.loaded(
            resources: state.resources,
            hasMore: _hasMore,
            searchQuery: _currentSearchQuery,
            filters: _currentFilters,
          );
        }
      },
      (List<Resource> newResources) {
        _currentPage++;
        if (newResources.isEmpty || newResources.length < 10) {
          _hasMore = false;
        }

        final updatedResources = refresh
            ? newResources
            : [...state.resources, ...newResources];

        if (updatedResources.isEmpty) {
          state = const ResourceListState.empty();
        } else {
          state = ResourceListState.loaded(
            resources: updatedResources,
            hasMore: _hasMore,
            searchQuery: _currentSearchQuery,
            filters: _currentFilters,
          );
        }
      },
    );
  }

  Future<void> loadMore() async {
    if (!_hasMore || state is ResourceListLoadingMore || state is ResourceListLoading) {
      return;
    }
    await loadResources(
      searchQuery: _currentSearchQuery,
      filters: _currentFilters,
      refresh: false,
    );
  }

  Future<void> refresh() async {
    await loadResources(
      searchQuery: _currentSearchQuery,
      filters: _currentFilters,
      refresh: true,
    );
  }

  Future<void> search(String query) async {
    _currentSearchQuery = query.isEmpty ? null : query;
    await loadResources(
      searchQuery: _currentSearchQuery,
      filters: _currentFilters,
      refresh: true,
    );
  }

  Future<void> searchResources(String query) => search(query);

  Future<void> filter(Map<String, dynamic> filters) async {
    _currentFilters = filters;
    await loadResources(
      searchQuery: _currentSearchQuery,
      filters: _currentFilters,
      refresh: true,
    );
  }
}