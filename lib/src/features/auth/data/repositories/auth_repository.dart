import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';
import '../../domain/entities/user.dart';
import '../datasources/auth_local_datasource.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/firebase/firebase_service.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/utils/jwt_generator.dart';

class AuthRepository {
  final AuthLocalDataSource _localDataSource;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final ConnectivityService? _connectivityService;

  AuthRepository({
    required AuthLocalDataSource localDataSource,
    ConnectivityService? connectivityService,
  }) : _localDataSource = localDataSource,
       _connectivityService = connectivityService;

  Future<User?> getCurrentUser() async {
    final firebaseUser = FirebaseService.currentUser;
    if (firebaseUser == null) {
      // No authenticated user - return null
      return null;
    }

    // Check connectivity
    bool isConnected = true;
    if (_connectivityService != null) {
      isConnected = await _connectivityService!.isConnected();
    }
    
    final isFirebaseReachable = await FirebaseService.isFirebaseReachable();
    
    // Try to get user data from Firestore first (if online)
    Map<String, dynamic>? userData;
    bool usedCachedData = false;
    
    if (isConnected && isFirebaseReachable) {
      try {
        userData = await FirebaseService.getUserData(firebaseUser.uid);
        if (userData != null) {
          debugPrint('✅ User data fetched from Firestore');
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching user data from Firestore: $e');
        // Fall through to cached data check
      }
    }
    
    // If Firestore fetch failed or offline, try cached data
    if (userData == null || userData['role'] == null || userData['tenantId'] == null) {
      debugPrint('⚠️ Firestore data unavailable, checking cached data...');
      final cachedEmail = await _secureStorage.read(key: AppConstants.userEmailKey);
      final cachedRole = await _secureStorage.read(key: AppConstants.userRoleKey);
      final cachedTenantId = await _secureStorage.read(key: AppConstants.tenantIdKey);
      
      if (cachedEmail != null && cachedRole != null && cachedTenantId != null) {
        // CRITICAL: Verify cached email matches current Firebase user
        if (cachedEmail != firebaseUser.email) {
          debugPrint('⚠️ Cached email mismatch - clearing stale cache');
          // Clear stale cache and return null to force fresh fetch
          await _secureStorage.delete(key: AppConstants.userEmailKey);
          await _secureStorage.delete(key: AppConstants.userRoleKey);
          await _secureStorage.delete(key: AppConstants.tenantIdKey);
          // Also clear local data source
          await _localDataSource.clearUser();
          return null;
        }
        // Only use cache if email matches
        debugPrint('⚠️ Using cached user data');
        userData = {
          'email': cachedEmail,
          'role': cachedRole,
          'tenantId': cachedTenantId,
        };
        usedCachedData = true;
      } else {
        // No cached data available
        if (!isConnected || !isFirebaseReachable) {
          debugPrint('⚠️ No cached data and offline - user must re-authenticate');
          return null;
        }
        // Online but no data - this is an error
        debugPrint('⚠️ User data incomplete in Firestore and no cache');
        return null;
      }
    }
    
    // Validate user data
    if (userData == null || userData['role'] == null || userData['tenantId'] == null) {
      debugPrint('⚠️ User data incomplete');
      return null;
    }

    // Validate role
    final roleStr = userData['role'] as String;
    if (roleStr != 'operator' && roleStr != 'supervisor') {
      debugPrint('⚠️ Invalid role: $roleStr');
      return null;
    }
    
    final role = roleStr == 'operator' ? UserRole.operator : UserRole.supervisor;
    final tenantId = userData['tenantId'] as String;
    final email = userData['email'] as String? ?? firebaseUser.email ?? '';

    // Validate tenantId
    if (tenantId.isEmpty) {
      debugPrint('❌ [AuthRepository] Invalid tenantId: empty string');
      return null;
    }
    
    debugPrint('✅ [AuthRepository] User authenticated successfully');
    debugPrint('   - email: $email');
    debugPrint('   - role: $roleStr');
    debugPrint('   - tenantId: $tenantId');

    // Update local storage for offline reference
    await _secureStorage.write(key: AppConstants.userEmailKey, value: email);
    await _secureStorage.write(key: AppConstants.userRoleKey, value: roleStr);
    await _secureStorage.write(key: AppConstants.tenantIdKey, value: tenantId);

    // If we used cached data and we're online, try to sync in background
    if (usedCachedData && isConnected && isFirebaseReachable) {
      debugPrint('🔄 Attempting to sync user data with Firestore in background...');
      FirebaseService.saveUserData(
        userId: firebaseUser.uid,
        email: email,
        role: roleStr,
        tenantId: tenantId,
      ).catchError((e) {
        debugPrint('⚠️ Background sync failed (non-critical): $e');
      });
    }

    return User(
      email: email,
      role: role,
      tenantId: tenantId,
      token: await firebaseUser.getIdToken(),
    );
  }

  Future<User> signUp({
    required String email,
    required String password,
    required UserRole role,
  }) async {
    // Verify Firebase is initialized
    if (!FirebaseService.isInitialized) {
      throw Exception('Firebase not initialized. Please restart the application.');
    }

    // Check connectivity (show warning but allow with fallback)
    bool isConnected = true;
    if (_connectivityService != null) {
      isConnected = await _connectivityService!.isConnected();
      if (!isConnected) {
        debugPrint('⚠️ Warning: User is offline during signup. Attempting with fallback.');
      }
    }

    // Check Firebase reachability
    final isFirebaseReachable = await FirebaseService.isFirebaseReachable();
    if (!isFirebaseReachable && !isConnected) {
      throw Exception(
        'No internet connection detected.\n\n'
        'Please check your internet connection and try again.\n\n'
        'Signup requires an active internet connection to create your account.'
      );
    }

    // Validate email format
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty) {
      throw Exception('Please enter your email address');
    }
    if (!trimmedEmail.contains('@') || !trimmedEmail.contains('.')) {
      throw Exception('Please enter a valid email address');
    }

    // Validate password before sending to Firebase
    if (password.isEmpty) {
      throw Exception('Please enter a password');
    }
    if (password.length < 6) {
      throw Exception('Password must be at least 6 characters long');
    }

    try {
      // Create Firebase user
      firebase_auth.UserCredential userCredential;
      firebase_auth.User? firebaseUser;
      
      try {
        userCredential = await FirebaseService.signUpWithEmail(
          email: trimmedEmail,
          password: password,
        );
        firebaseUser = userCredential.user;
      } on firebase_auth.FirebaseAuthException catch (e) {
        // If email already exists in Firebase Auth, try to sign in
        // This handles cases where previous signup failed after creating Auth user
        if (e.code == 'email-already-in-use') {
          debugPrint('⚠️ Email already exists in Firebase Auth, attempting to sign in...');
          try {
            userCredential = await FirebaseService.signInWithEmail(
              email: trimmedEmail,
              password: password,
            );
            firebaseUser = userCredential.user;
            debugPrint('✅ Signed in with existing Auth user');
            
            if (firebaseUser == null) {
              throw Exception('Failed to sign in with existing account');
            }
            
            // Check if Firestore document exists
            final existingData = await FirebaseService.getUserData(firebaseUser.uid);
            if (existingData != null) {
              // User already fully registered, throw error
              throw Exception(
                'This email is already registered.\n\n'
                'Please sign in instead of signing up.\n\n'
                'If you forgot your password, please contact support.'
              );
            }
            // Firestore document doesn't exist, continue to create it below
            debugPrint('⚠️ Auth user exists but Firestore document missing, will create it');
          } catch (signInError) {
            // If sign in fails, the password is wrong or account is invalid
            if (signInError is firebase_auth.FirebaseAuthException) {
              if (signInError.code == 'wrong-password' || signInError.code == 'invalid-credential') {
                throw Exception(
                  'This email is already registered with a different password.\n\n'
                  'Please sign in instead, or use a different email address.'
                );
              }
            }
            rethrow;
          }
        } else {
          rethrow;
        }
      }
      
      if (firebaseUser == null) {
        throw Exception('Failed to create or sign in user. Please try again.');
      }

      // Generate tenant ID
      final tenantId = const Uuid().v4();

      // Save user data to Firestore (with retry logic and verification)
      bool firestoreSaved = false;
      int retryCount = 0;
      const maxRetries = 3;
      
      while (!firestoreSaved && retryCount < maxRetries) {
        try {
          await FirebaseService.saveUserData(
            userId: firebaseUser.uid,
            email: trimmedEmail,
            role: role.name,
            tenantId: tenantId,
          );
          
          // Verify data was saved
          final verified = await FirebaseService.verifyUserDataExists(firebaseUser.uid);
          if (!verified) {
            throw Exception('User data verification failed after save');
          }
          
          firestoreSaved = true;
          debugPrint('✅ User data saved and verified in Firestore successfully');
        } catch (e) {
          retryCount++;
          debugPrint('⚠️ Failed to save user data to Firestore (attempt $retryCount/$maxRetries): $e');
          
          if (retryCount >= maxRetries) {
            // If all retries fail, throw error - don't allow incomplete registration
            throw Exception(
              'Failed to save user data to Firebase after $maxRetries attempts.\n\n'
              'Please check your internet connection and try again.\n\n'
              'Error: ${e.toString()}'
            );
          } else {
            // Wait before retrying with exponential backoff
            await Future.delayed(Duration(milliseconds: 500 * retryCount));
          }
        }
      }
      
      if (!firestoreSaved) {
        throw Exception('Failed to save user data to Firestore. Please try again.');
      }

      // Generate mock JWT token (Challenge requirement: "persist a mock JWT string")
      final mockJWT = JWTGenerator.generateMockJWT(
        email: trimmedEmail,
        role: role.name,
        tenantId: tenantId,
      );
      
      // Clear any existing cached data first to prevent stale data
      await _secureStorage.delete(key: AppConstants.userEmailKey);
      await _secureStorage.delete(key: AppConstants.userRoleKey);
      await _secureStorage.delete(key: AppConstants.tenantIdKey);
      await _localDataSource.clearUser();
      
      // Store locally for offline access
      await _secureStorage.write(key: AppConstants.userEmailKey, value: trimmedEmail);
      await _secureStorage.write(key: AppConstants.userRoleKey, value: role.name);
      await _secureStorage.write(key: AppConstants.tenantIdKey, value: tenantId);
      await _secureStorage.write(key: AppConstants.mockJWTKey, value: mockJWT); // Challenge requirement
      await _secureStorage.write(key: AppConstants.hasSelectedRoleKey, value: 'true'); // Mark role as selected
      
      final token = await firebaseUser.getIdToken();
      await _secureStorage.write(key: AppConstants.authTokenKey, value: token);

      final user = User(
        email: trimmedEmail,
        role: role,
        tenantId: tenantId,
        token: token,
      );
      await _localDataSource.saveUser(user);

      return user;
    } on firebase_auth.FirebaseAuthException catch (e) {
      // Use the enhanced error message from FirebaseService
      throw Exception(e.message ?? 'Sign up failed');
    } catch (e) {
      throw Exception('Sign up failed: ${e.toString()}');
    }
  }

  Future<User> signIn({
    required String email,
    required String password,
  }) async {
    // Verify Firebase is initialized
    if (!FirebaseService.isInitialized) {
      throw Exception('Firebase not initialized. Please restart the application.');
    }

    // Check connectivity (show warning but allow with fallback)
    bool isConnected = true;
    if (_connectivityService != null) {
      isConnected = await _connectivityService!.isConnected();
      if (!isConnected) {
        debugPrint('⚠️ Warning: User is offline during login. Attempting with fallback.');
      }
    }

    // Check Firebase reachability (but don't block if we have cached data)
    final reachabilityResult = await FirebaseService.checkFirebaseReachability();
    final isFirebaseReachable = reachabilityResult.isReachable;
    final isPermissionError = reachabilityResult.isPermissionError;
    
    // Only block if truly offline AND no cached data available
    // If it's a permission error, we'll try cached data as fallback
    if (!isFirebaseReachable && !isConnected && !isPermissionError) {
      // Check if we have cached data before blocking
      final cachedEmail = await _secureStorage.read(key: AppConstants.userEmailKey);
      final cachedRole = await _secureStorage.read(key: AppConstants.userRoleKey);
      final cachedTenantId = await _secureStorage.read(key: AppConstants.tenantIdKey);
      
      if (cachedEmail == null || cachedRole == null || cachedTenantId == null) {
        throw Exception(
          'No internet connection detected.\n\n'
          'Please check your internet connection and try again.\n\n'
          'Login requires an active internet connection for first-time authentication.'
        );
      }
      // If we have cached data, continue with offline login
    }

    // Validate inputs
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty) {
      throw Exception('Please enter your email address');
    }
    if (password.isEmpty) {
      throw Exception('Please enter your password');
    }

    try {
      // Sign in with Firebase
      final userCredential = await FirebaseService.signInWithEmail(
        email: trimmedEmail,
        password: password,
      );

      final firebaseUser = userCredential.user;
      if (firebaseUser == null) {
        throw Exception('Failed to sign in. Please try again.');
      }

      // Priority: Firestore (preferred) → Cached data (if previously verified) → Error
      Map<String, dynamic>? userData;
      bool usedCachedData = false;
      
      // STEP 1: Try to fetch from Firestore first (if online and reachable, or permission error)
      if (isConnected && (isFirebaseReachable || isPermissionError)) {
        try {
          userData = await FirebaseService.getUserData(firebaseUser.uid);
          if (userData != null) {
            debugPrint('✅ User data fetched from Firestore');
          } else {
            debugPrint('⚠️ User data not found in Firestore for user: ${firebaseUser.uid}');
            // If user exists in Auth but not in Firestore, check for cached data
            final cachedEmail = await _secureStorage.read(key: AppConstants.userEmailKey);
            final cachedRole = await _secureStorage.read(key: AppConstants.userRoleKey);
            final cachedTenantId = await _secureStorage.read(key: AppConstants.tenantIdKey);
            
            if (cachedEmail == trimmedEmail && cachedRole != null && cachedTenantId != null) {
              debugPrint('⚠️ Using cached user data (Firestore document missing)');
              userData = {
                'email': cachedEmail,
                'role': cachedRole,
                'tenantId': cachedTenantId,
              };
              usedCachedData = true;
            } else {
              throw Exception(
                'User account exists but user data is missing in database.\n\n'
                'Please contact support or try signing up again.\n\n'
                'This may indicate a data synchronization issue.'
              );
            }
          }
        } catch (e) {
          // If it's a permission error, try cached data as fallback
          if (e.toString().contains('permission') || e.toString().contains('Permission')) {
            debugPrint('⚠️ Permission error accessing Firestore, checking cached data...');
            final cachedEmail = await _secureStorage.read(key: AppConstants.userEmailKey);
            final cachedRole = await _secureStorage.read(key: AppConstants.userRoleKey);
            final cachedTenantId = await _secureStorage.read(key: AppConstants.tenantIdKey);
            
            if (cachedEmail == trimmedEmail && cachedRole != null && cachedTenantId != null) {
              debugPrint('⚠️ Using cached user data due to permission error');
              userData = {
                'email': cachedEmail,
                'role': cachedRole,
                'tenantId': cachedTenantId,
              };
              usedCachedData = true;
            } else {
              throw Exception(
                'Firebase permission error. Please check Firestore security rules.\n\n'
                'The user data could not be accessed. Please ensure:\n'
                '1. Firestore rules allow authenticated users to read their own data\n'
                '2. Your Firebase project is properly configured\n\n'
                'See FIREBASE_RULES.md for correct rules.\n\n'
                'Error: ${e.toString()}'
              );
            }
          } else {
            // For other errors, try cached data if available
            debugPrint('⚠️ Error accessing Firestore: $e, checking cached data...');
            final cachedEmail = await _secureStorage.read(key: AppConstants.userEmailKey);
            final cachedRole = await _secureStorage.read(key: AppConstants.userRoleKey);
            final cachedTenantId = await _secureStorage.read(key: AppConstants.tenantIdKey);
            
            if (cachedEmail == trimmedEmail && cachedRole != null && cachedTenantId != null) {
              debugPrint('⚠️ Using cached user data due to Firestore error');
              userData = {
                'email': cachedEmail,
                'role': cachedRole,
                'tenantId': cachedTenantId,
              };
              usedCachedData = true;
            } else {
              rethrow;
            }
          }
        }
      } else {
        // STEP 2: If offline or unreachable, try to use cached data if available
        debugPrint('⚠️ Offline or Firebase unreachable, checking cached data...');
        final cachedEmail = await _secureStorage.read(key: AppConstants.userEmailKey);
        final cachedRole = await _secureStorage.read(key: AppConstants.userRoleKey);
        final cachedTenantId = await _secureStorage.read(key: AppConstants.tenantIdKey);
        
        if (cachedEmail == trimmedEmail && cachedRole != null && cachedTenantId != null) {
          debugPrint('⚠️ Using cached user data (offline mode)');
          userData = {
            'email': cachedEmail,
            'role': cachedRole,
            'tenantId': cachedTenantId,
          };
          usedCachedData = true;
        } else {
          // Only throw error if we truly don't have cached data
          throw Exception(
            'Cannot verify user data while offline.\n\n'
            'Please check your internet connection and try again.\n\n'
            'Login requires an active connection for first-time authentication.'
          );
        }
      }
      
      // Validate that userData exists and has required fields
      if (userData == null || userData['role'] == null || userData['tenantId'] == null) {
        throw Exception(
          'Invalid user data in database.\n\n'
          'Your account is missing required information (role or tenantId).\n\n'
          'Please contact support.'
        );
      }

      // Role MUST come from Firestore - no fallback
      final roleStr = userData['role'] as String;
      if (roleStr != 'operator' && roleStr != 'supervisor') {
        throw Exception(
          'Invalid user role in database.\n\n'
          'Your account has an invalid role: $roleStr\n\n'
          'Please contact support.'
        );
      }
      
      final role = roleStr == 'supervisor' ? UserRole.supervisor : UserRole.operator;
      final tenantId = userData['tenantId'] as String;
      
      // Validate tenantId
      if (tenantId.isEmpty) {
        throw Exception(
          'Invalid tenant ID in database.\n\n'
          'Your account is missing tenant information.\n\n'
          'Please contact support.'
        );
      }
      
      final token = await firebaseUser.getIdToken();

      // Generate mock JWT token (Challenge requirement: "persist a mock JWT string")
      final mockJWT = JWTGenerator.generateMockJWT(
        email: trimmedEmail,
        role: role.name,
        tenantId: tenantId,
      );

      // Clear any existing cached data first to prevent stale data
      await _secureStorage.delete(key: AppConstants.userEmailKey);
      await _secureStorage.delete(key: AppConstants.userRoleKey);
      await _secureStorage.delete(key: AppConstants.tenantIdKey);
      await _localDataSource.clearUser();

      // Store locally for offline access (always update cache)
      await _secureStorage.write(key: AppConstants.userEmailKey, value: trimmedEmail);
      await _secureStorage.write(key: AppConstants.userRoleKey, value: role.name);
      await _secureStorage.write(key: AppConstants.tenantIdKey, value: tenantId);
      await _secureStorage.write(key: AppConstants.mockJWTKey, value: mockJWT); // Challenge requirement
      await _secureStorage.write(key: AppConstants.authTokenKey, value: token);

      final user = User(
        email: trimmedEmail,
        role: role,
        tenantId: tenantId,
        token: token,
      );
      await _localDataSource.saveUser(user);

      // If we used cached data, try to sync with Firestore in background (non-blocking)
      if (usedCachedData && isConnected && isFirebaseReachable) {
        debugPrint('🔄 Attempting to sync user data with Firestore in background...');
        FirebaseService.saveUserData(
          userId: firebaseUser.uid,
          email: trimmedEmail,
          role: role.name,
          tenantId: tenantId,
        ).catchError((e) {
          debugPrint('⚠️ Background sync failed (non-critical): $e');
        });
      }

      return user;
    } on firebase_auth.FirebaseAuthException catch (e) {
      // Use the enhanced error message from FirebaseService
      throw Exception(e.message ?? 'Sign in failed');
    } catch (e) {
      throw Exception('Sign in failed: ${e.toString()}');
    }
  }

  Future<User> loginWithRole(String email, UserRole role) async {
    // This is for first-time login when user needs to select role
    final firebaseUser = FirebaseService.currentUser;
    if (firebaseUser == null) {
      throw Exception('No authenticated user');
    }

    // Update role in Firestore
    await FirebaseService.updateUserRole(
      userId: firebaseUser.uid,
      role: role.name,
    );

    final tenantId = const Uuid().v4();
    await FirebaseService.firestore.collection('users').doc(firebaseUser.uid).update({
      'tenantId': tenantId,
    });

    // Generate mock JWT token (Challenge requirement: "persist a mock JWT string")
    final mockJWT = JWTGenerator.generateMockJWT(
      email: email,
      role: role.name,
      tenantId: tenantId,
    );

    // Store locally
    await _secureStorage.write(key: AppConstants.userEmailKey, value: email);
    await _secureStorage.write(key: AppConstants.userRoleKey, value: role.name);
    await _secureStorage.write(key: AppConstants.tenantIdKey, value: tenantId);
    await _secureStorage.write(key: AppConstants.mockJWTKey, value: mockJWT); // Challenge requirement
    await _secureStorage.write(key: AppConstants.hasSelectedRoleKey, value: 'true'); // Mark role as selected
    
    final token = await firebaseUser.getIdToken();
    await _secureStorage.write(key: AppConstants.authTokenKey, value: token);

    final user = User(
      email: email,
      role: role,
      tenantId: tenantId,
      token: token,
    );
    await _localDataSource.saveUser(user);

    return user;
  }

  Future<void> logout() async {
    await FirebaseService.signOut();
    await _secureStorage.delete(key: AppConstants.userEmailKey);
    await _secureStorage.delete(key: AppConstants.userRoleKey);
    await _secureStorage.delete(key: AppConstants.tenantIdKey);
    await _secureStorage.delete(key: AppConstants.authTokenKey);
    await _secureStorage.delete(key: AppConstants.mockJWTKey);
    await _secureStorage.delete(key: AppConstants.hasSelectedRoleKey);
    await _localDataSource.clearUser();
  }
  
  /// Check if user has selected a role on first login
  /// Challenge requirement: "Toggle between Operator and Supervisor on the first login"
  Future<bool> hasSelectedRole() async {
    final hasSelected = await _secureStorage.read(key: AppConstants.hasSelectedRoleKey);
    return hasSelected == 'true';
  }
}
