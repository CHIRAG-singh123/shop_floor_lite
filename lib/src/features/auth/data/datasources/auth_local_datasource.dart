import '../../domain/entities/user.dart';
import '../../../../core/database/storage_service.dart';

class AuthLocalDataSource {
  static const String _userKey = 'current_user';

  Future<void> saveUser(User user) async {
    await StorageService.save(
      'auth',
      _userKey,
      {
        'email': user.email,
        'role': user.role.name,
        'tenantId': user.tenantId,
        'token': user.token,
      },
    );
  }

  Future<User?> getUser() async {
    final json = StorageService.authBox.get(_userKey);
    if (json == null) return null;
    
    final data = json as Map<String, dynamic>;
    return User(
      email: data['email'] as String,
      role: data['role'] == 'operator' ? UserRole.operator : UserRole.supervisor,
      tenantId: data['tenantId'] as String,
      token: data['token'] as String?,
    );
  }

  Future<void> clearUser() async {
    await StorageService.delete('auth', _userKey);
  }
}
