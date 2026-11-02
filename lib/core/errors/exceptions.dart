abstract class AppException implements Exception {}

class ServerException implements AppException {
  final String message;
  final int? statusCode;
  final Map<String, dynamic>? errors;

  const ServerException({
    required this.message,
    this.statusCode,
    this.errors,
  });

  @override
  String toString() => 'ServerException: $message (Status: $statusCode)';
}

class NetworkException implements AppException {
  final String message;

  const NetworkException([this.message = 'Network connection failed. Please check your internet connection.']);

  @override
  String toString() => 'NetworkException: $message';
}

class CacheException implements AppException {
  final String message;

  const CacheException([this.message = 'Cache operation failed.']);

  @override
  String toString() => 'CacheException: $message';
}

class AuthException implements AppException {
  final String message;

  const AuthException([this.message = 'Authentication failed. Please log in again.']);

  @override
  String toString() => 'AuthException: $message';
}

class ValidationException implements AppException {
  final String message;
  final Map<String, dynamic>? errors;

  const ValidationException({
    required this.message,
    this.errors,
  });

  @override
  String toString() => 'ValidationException: $message';
}

class DuplicateResourceException implements AppException {
  final String message;
  final Map<String, dynamic>? existingResource;

  const DuplicateResourceException({
    required this.message,
    this.existingResource,
  });

  @override
  String toString() => 'DuplicateResourceException: $message';
}