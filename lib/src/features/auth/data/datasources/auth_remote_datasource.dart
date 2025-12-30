// Mock remote datasource - in production, this would call actual API
class AuthRemoteDataSource {
  Future<Map<String, dynamic>> login(String email, String role) async {
    // Simulate API call
    await Future.delayed(const Duration(milliseconds: 500));
    
    return {
      'token': 'mock_jwt_token_$email',
      'user': {
        'email': email,
        'role': role,
      },
    };
  }
}
