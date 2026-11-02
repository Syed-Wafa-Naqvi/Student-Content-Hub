import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../core/network/dio_client.dart';
import '../models/user_model.dart';

abstract class AuthRemoteDataSource {
  Future<UserModel> login({required String email, required String password});
  Future<UserModel> register({
    required String email,
    required String username,
    required String password,
    required String passwordConfirm,
    String? role,
  });
  Future<void> logout();
  Future<UserModel> getCurrentUser();
  Future<String> refreshToken({required String refreshToken});
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final DioClient dioClient;
  final FlutterSecureStorage secureStorage;

  AuthRemoteDataSourceImpl({
    required this.dioClient,
    required this.secureStorage,
  });

  @override
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await dioClient.post<Map<String, dynamic>>(
        '/api/auth/login/',
        data: {
          'email': email,
          'password': password,
        },
      );

      final responseData = response.data;
      final payload = responseData is Map
          ? Map<String, dynamic>.from(responseData as Map)
          : <String, dynamic>{};
      final data = payload['data'] is Map
          ? Map<String, dynamic>.from(payload['data'] as Map)
          : payload;
      final authData = Map<String, dynamic>.from(data as Map);

      final accessToken = authData['access']?.toString();
      final refreshToken = authData['refresh']?.toString();

      if (accessToken != null && refreshToken != null) {
        await secureStorage.write(key: 'access_token', value: accessToken);
        await secureStorage.write(key: 'refresh_token', value: refreshToken);
      }

      final userData = authData['user'] ?? authData;
      return UserModel.fromJson(Map<String, dynamic>.from(userData as Map));
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<UserModel> register({
    required String email,
    required String username,
    required String password,
    required String passwordConfirm,
    String? role,
  }) async {
    try {
      final response = await dioClient.post<Map<String, dynamic>>(
        '/api/auth/register/',
        data: {
          'email': email,
          'username': username,
          'password': password,
          'password_confirm': passwordConfirm,
          if (role != null) 'role': role,
        },
      );

      final responseData = response.data;
      final payload = responseData is Map
          ? Map<String, dynamic>.from(responseData as Map)
          : <String, dynamic>{};
      final data = payload['data'] is Map
          ? Map<String, dynamic>.from(payload['data'] as Map)
          : payload;
      final authData = Map<String, dynamic>.from(data as Map);

      final accessToken = authData['access']?.toString();
      final refreshToken = authData['refresh']?.toString();

      if (accessToken != null && refreshToken != null) {
        await secureStorage.write(key: 'access_token', value: accessToken);
        await secureStorage.write(key: 'refresh_token', value: refreshToken);
      }

      final userData = authData['user'] ?? authData;
      return UserModel.fromJson(Map<String, dynamic>.from(userData as Map));
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<void> logout() async {
    try {
      final refreshToken = await secureStorage.read(key: 'refresh_token');
      if (refreshToken != null) {
        await dioClient.post<dynamic>(
          '/api/auth/logout/',
          data: {'refresh': refreshToken},
        );
      }
    } catch (_) {
      // Continue clearing local tokens even if remote call fails
    } finally {
      await secureStorage.delete(key: 'access_token');
      await secureStorage.delete(key: 'refresh_token');
    }
  }

  @override
  Future<UserModel> getCurrentUser() async {
    try {
      final response = await dioClient.get<Map<String, dynamic>>('/api/auth/me/');
      final responseData = response.data;
      final payload = responseData is Map
          ? Map<String, dynamic>.from(responseData as Map)
          : <String, dynamic>{};
      final userData = payload['data'] is Map
          ? Map<String, dynamic>.from(payload['data'] as Map)
          : payload;
      return UserModel.fromJson(Map<String, dynamic>.from(userData as Map));
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException(message: e.toString());
    }
  }

  @override
  Future<String> refreshToken({required String refreshToken}) async {
    try {
      final response = await dioClient.post<Map<String, dynamic>>(
        '/api/auth/token/refresh/',
        data: {'refresh': refreshToken},
      );

      final responseData = response.data;
      final responseMap = responseData is Map
          ? Map<String, dynamic>.from(responseData as Map)
          : <String, dynamic>{};
      final newAccessToken = responseMap['access']?.toString();
      if (newAccessToken != null) {
        await secureStorage.write(key: 'access_token', value: newAccessToken);
        return newAccessToken;
      } else {
        throw const AuthException('Invalid refresh response');
      }
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException(message: e.toString());
    }
  }

  Exception _handleDioException(DioException e) {
    if (e.response != null) {
      final data = e.response?.data;
      String message = 'An unexpected server error occurred.';
      Map<String, dynamic> errors = {};

      if (data is Map) {
        message = data['message']?.toString() ?? data['detail']?.toString() ?? message;
        if (data['errors'] is Map) {
          errors = Map<String, dynamic>.from(data['errors'] as Map);
        } else {
          data.forEach((key, value) {
            if (value is List) {
              errors[key.toString()] = value.join(', ');
            } else {
              errors[key.toString()] = value.toString();
            }
          });
        }
      }

      if (e.response?.statusCode == 400 || e.response?.statusCode == 422) {
        return ValidationException(message: message, errors: errors);
      } else if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
        return AuthException(message);
      } else {
        return ServerException(message: message);
      }
    } else {
      return const NetworkException('Network error. Please check your internet connection.');
    }
  }
}