import 'package:equatable/equatable.dart';

class User extends Equatable {
  final int id;
  final String username;
  final String email;
  final String role; // 'student' or 'admin'
  final String? firstName;
  final String? lastName;
  final bool isActive;
  final DateTime? createdAt;

  const User({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
    this.firstName,
    this.lastName,
    this.isActive = true,
    this.createdAt,
  });

  bool get isAdmin => role == 'admin';
  bool get isStudent => role == 'student';
  String get fullName =>
      '${firstName ?? ''} ${lastName ?? ''}'.trim().isEmpty
          ? username
          : '${firstName ?? ''} ${lastName ?? ''}'.trim();

  @override
  List<Object?> get props => [
        id,
        username,
        email,
        role,
        firstName,
        lastName,
        isActive,
        createdAt,
      ];
}

typedef UserEntity = User;