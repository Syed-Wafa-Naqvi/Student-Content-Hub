import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../constants/api_endpoints.dart';

class JwtInterceptor extends Interceptor {
  final FlutterSecureStorage _secureStorage;
  final Dio _dio;
  bool _isRefreshing = false;
  final List<RequestOptions> _failedRequestsQueue = [];

  JwtInterceptor(this._secureStorage, this._dio);

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Skip adding token for auth endpoints like login, register, token refresh
    if (options.path.contains('/api/auth/login/') ||
        options.path.contains('/api/auth/register/') ||
        options.path.contains('/api/auth/token/refresh/')) {
      return handler.next(options);
    }

    final accessToken = await _secureStorage.read(key: 'access_token');
    if (accessToken != null) {
      options.headers['Authorization'] = 'Bearer $accessToken';
    }

    return handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final response = err.response;
    
    // Check if error is 401 Unauthorized and not already a retry or refresh request
    if (response?.statusCode == 401 &&
        !err.requestOptions.path.contains('/api/auth/token/refresh/')) {
      
      if (_isRefreshing) {
        // If already refreshing, queue the failed request
        _failedRequestsQueue.add(err.requestOptions);
        return;
      }

      _isRefreshing = true;

      try {
        final refreshToken = await _secureStorage.read(key: 'refresh_token');
        
        if (refreshToken == null) {
          await _clearTokensAndProceed(err, handler);
          return;
        }

        // Attempt to refresh the token using a separate Dio instance to avoid interceptor loops
        final refreshDio = Dio(BaseOptions(baseUrl: ApiEndpoints.baseUrl));
        final refreshResponse = await refreshDio.post<Map<String, dynamic>>(
          '/api/auth/token/refresh/',
          data: {'refresh': refreshToken},
        );

        if (refreshResponse.statusCode == 200) {
          final responseData = refreshResponse.data;
          final responseMap = responseData is Map
              ? Map<String, dynamic>.from(responseData as Map)
              : <String, dynamic>{};
          final newAccessToken = responseMap['access']?.toString();
          await _secureStorage.write(key: 'access_token', value: newAccessToken);

          // Update the header for the original failed request
          err.requestOptions.headers['Authorization'] = 'Bearer $newAccessToken';

          // Retry all queued requests with the new token
          for (var requestOptions in _failedRequestsQueue) {
            requestOptions.headers['Authorization'] = 'Bearer $newAccessToken';
            try {
              await _dio.fetch<dynamic>(requestOptions);
            } catch (_) {
              // Ignore individual retry failures in queue to let them propagate if needed
            }
          }
          _failedRequestsQueue.clear();
          _isRefreshing = false;

          // Retry the current request
          final retryResponse = await _dio.fetch<dynamic>(err.requestOptions);
          return handler.resolve(retryResponse);
        } else {
          await _clearTokensAndProceed(err, handler);
        }
      } catch (e) {
        await _clearTokensAndProceed(err, handler);
      }
    }

    return handler.next(err);
  }

  Future<void> _clearTokensAndProceed(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    await _secureStorage.delete(key: 'access_token');
    await _secureStorage.delete(key: 'refresh_token');
    _failedRequestsQueue.clear();
    _isRefreshing = false;
    return handler.next(err);
  }
}