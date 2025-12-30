import 'package:equatable/equatable.dart';

enum UserRole { operator, supervisor }

extension UserRoleExtension on UserRole {
  String get name {
    switch (this) {
      case UserRole.operator:
        return 'operator';
      case UserRole.supervisor:
        return 'supervisor';
    }
  }
}

class User extends Equatable {
  final String email;
  final UserRole role;
  final String tenantId;
  final String? token;

  const User({
    required this.email,
    required this.role,
    required this.tenantId,
    this.token,
  });

  User copyWith({
    String? email,
    UserRole? role,
    String? tenantId,
    String? token,
  }) {
    return User(
      email: email ?? this.email,
      role: role ?? this.role,
      tenantId: tenantId ?? this.tenantId,
      token: token ?? this.token,
    );
  }

  @override
  List<Object?> get props => [email, role, tenantId, token];
}
