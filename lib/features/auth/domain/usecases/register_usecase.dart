import 'dart:async';
import 'package:fpdart/fpdart.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/errors/failures.dart';
import '../entities/user.dart';
import '../repositories/auth_repository.dart';

class RegisterParams extends Equatable {
  final String username;
  final String email;
  final String password;
  final String passwordConfirm;
  final String role;

  const RegisterParams({
    required this.username,
    required this.email,
    required this.password,
    required this.passwordConfirm,
    required this.role,
  });

  @override
  List<Object?> get props => [username, email, password, passwordConfirm, role];
}

class RegisterUseCase {
  final AuthRepository repository;

  RegisterUseCase(this.repository);

  Future<Either<Failure, User>> call(RegisterParams params) async {
    if (params.password != params.passwordConfirm) {
      return const Left(
        ValidationFailure(
          message: 'Passwords do not match',
          errors: {'password_confirm': 'The two password fields didn’t match.'},
        ),
      );
    }

    if (params.password.length < 8) {
      return const Left(
        ValidationFailure(
          message: 'Password is too short',
          errors: {'password': 'Password must be at least 8 characters long.'},
        ),
      );
    }

    return await repository.register(
      username: params.username,
      email: params.email,
      password: params.password,
      passwordConfirm: params.passwordConfirm,
      role: params.role,
    );
  }
}