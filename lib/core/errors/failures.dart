import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  final String message;
  final Map<String, dynamic>? errors;

  const Failure({required this.message, this.errors});

  @override
  List<Object?> get props => [message, errors];
}

class ServerFailure extends Failure {
  const ServerFailure({required super.message, super.errors});
}

class NetworkFailure extends Failure {
  const NetworkFailure({super.message = 'Network connection failed. Please check your internet connection.', super.errors});
}

class AuthFailure extends Failure {
  const AuthFailure({required super.message, super.errors});
}

class ValidationFailure extends Failure {
  const ValidationFailure({required super.message, super.errors});
}

class CacheFailure extends Failure {
  const CacheFailure({required super.message, super.errors});
}

class NotFoundFailure extends Failure {
  const NotFoundFailure({required super.message, super.errors});
}

class UnknownFailure extends Failure {
  const UnknownFailure({super.message = 'An unexpected error occurred.', super.errors});
}