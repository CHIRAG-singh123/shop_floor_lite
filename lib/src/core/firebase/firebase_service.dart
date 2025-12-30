import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;

// This import will work after running: dart pub global run flutterfire_cli:flutterfire configure
// The file will be generated automatically
import '../../../firebase_options.dart';

class FirebaseService {
  static FirebaseAuth get auth => FirebaseAuth.instance;
  static FirebaseFirestore get firestore => FirebaseFirestore.instance;

  static bool get isInitialized => Firebase.apps.isNotEmpty;

  static Future<void> initialize() async {
    // After running 'flutterfire configure', this will use DefaultFirebaseOptions
    // If firebase_options.dart doesn't exist yet, you'll get a compile error
    // Run: dart pub global run flutterfire_cli:flutterfire configure
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (e) {
      throw Exception('Failed to initialize Firebase: $e');
    }
  }

  static Future<void> verifyConfiguration() async {
    if (!isInitialized) {
      throw Exception('Firebase not initialized. Call FirebaseService.initialize() first.');
    }
  }

  static String getErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'This email is already registered. Please use a different email or sign in.';
      case 'invalid-email':
        return 'The email address is invalid. Please enter a valid email.';
      case 'operation-not-allowed':
        return 'Email/Password authentication is not enabled in Firebase Console.\n\n'
            'To fix this:\n'
            '1. Go to Firebase Console: https://console.firebase.google.com/\n'
            '2. Select your project: task-management-b444e\n'
            '3. Navigate to Authentication > Sign-in method\n'
            '4. Click on "Email/Password"\n'
            '5. Enable "Email/Password" and click "Save"\n'
            '6. Restart the application';
      case 'weak-password':
        return 'Password is too weak. Please use at least 6 characters.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      case 'user-disabled':
        return 'This user account has been disabled. Please contact support.';
      case 'user-not-found':
        return 'No account found with this email. Please sign up first.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'too-many-requests':
        return 'Too many failed attempts. Please try again later.';
      default:
        return 'Authentication failed: ${e.message ?? e.code}\n\n'
            'Error code: ${e.code}\n'
            'If this persists, please check Firebase Console settings.';
    }
  }

  // Auth Methods
  static Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    await verifyConfiguration();
    
    try {
      return await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw FirebaseAuthException(
        code: e.code,
        message: getErrorMessage(e),
      );
    }
  }

  static Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await verifyConfiguration();
    
    try {
      return await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw FirebaseAuthException(
        code: e.code,
        message: getErrorMessage(e),
      );
    }
  }

  static Future<void> signOut() async {
    await auth.signOut();
  }

  static User? get currentUser => auth.currentUser;

  static Stream<User?> get authStateChanges => auth.authStateChanges();

  // Firestore Methods
  static Future<void> saveUserData({
    required String userId,
    required String email,
    required String role,
    required String tenantId,
  }) async {
    try {
      final userData = {
        'email': email,
        'role': role,
        'tenantId': tenantId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      
      await firestore.collection('users').doc(userId).set(
        userData,
        SetOptions(merge: true),
      );
      
      // Verify data was saved by reading it back
      final savedDoc = await firestore.collection('users').doc(userId).get();
      if (!savedDoc.exists) {
        throw Exception('Failed to verify user data was saved to Firestore');
      }
      
      final savedData = savedDoc.data();
      if (savedData == null || 
          savedData['email'] != email || 
          savedData['role'] != role || 
          savedData['tenantId'] != tenantId) {
        throw Exception('User data verification failed - data mismatch');
      }
      
      debugPrint('User data saved and verified in Firestore: $email');
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw Exception(
          'Firestore permission denied. Please check Firestore security rules.\n\n'
          'To fix this:\n'
          '1. Go to Firebase Console > Firestore Database > Rules\n'
          '2. Update rules to allow authenticated users to write their own data\n'
          '3. See FIREBASE_SETUP.md for example rules'
        );
      } else if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        throw Exception(
          'Firebase is unreachable. Please check your internet connection and try again.'
        );
      }
      rethrow;
    }
  }

  /// Verify that user data exists in Firestore
  static Future<bool> verifyUserDataExists(String userId) async {
    try {
      final doc = await firestore.collection('users').doc(userId).get();
      return doc.exists && doc.data() != null;
    } catch (e) {
      debugPrint('Error verifying user data: $e');
      return false;
    }
  }

  /// Check if Firebase is reachable
  /// Returns a tuple: (isReachable, isPermissionError)
  static Future<({bool isReachable, bool isPermissionError})> checkFirebaseReachability() async {
    try {
      await verifyConfiguration();
      // Try a simple read operation to check connectivity
      await firestore.collection('users').limit(1).get();
      return (isReachable: true, isPermissionError: false);
    } catch (e) {
      final errorStr = e.toString();
      final isPermissionError = errorStr.contains('permission') || 
                                errorStr.contains('Permission') ||
                                (e is FirebaseException && e.code == 'permission-denied');
      
      if (isPermissionError) {
        debugPrint('⚠️ Firestore permission error detected. Please check Firestore security rules.');
        debugPrint('See FIREBASE_RULES.md for required security rules.');
        return (isReachable: false, isPermissionError: true);
      } else {
        debugPrint('Firebase unreachable (connectivity issue): $e');
        return (isReachable: false, isPermissionError: false);
      }
    }
  }

  /// Check if Firebase is reachable (backward compatibility)
  static Future<bool> isFirebaseReachable() async {
    final result = await checkFirebaseReachability();
    return result.isReachable;
  }
  
  /// Check if user document exists without throwing on permission errors
  static Future<bool> userDocumentExists(String userId) async {
    try {
      final doc = await firestore.collection('users').doc(userId).get();
      return doc.exists;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        debugPrint('⚠️ Permission denied checking user document (non-critical)');
        return false; // Return false instead of throwing
      }
      debugPrint('Error checking user document: ${e.code}');
      return false;
    } catch (e) {
      debugPrint('Unexpected error checking user document: $e');
      return false;
    }
  }
  
  static String getPermissionErrorGuidance() {
    return 'Firestore permission error detected.\n\n'
        'To fix this:\n'
        '1. Go to Firebase Console: https://console.firebase.google.com/\n'
        '2. Select your project\n'
        '3. Navigate to Firestore Database > Rules\n'
        '4. Copy the rules from FIREBASE_RULES.md\n'
        '5. Paste and publish the rules\n'
        '6. Restart the application\n\n'
        'See FIREBASE_RULES.md in the project root for detailed instructions.';
  }

  static Future<Map<String, dynamic>?> getUserData(String userId) async {
    try {
      final doc = await firestore.collection('users').doc(userId).get();
      if (doc.exists) {
        return doc.data();
      }
      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        // Throw exception with helpful guidance
        debugPrint('❌ Firestore permission denied for getUserData');
        debugPrint('See FIREBASE_RULES.md for required security rules');
        throw Exception(
          'Firestore permission denied.\n\n'
          'Your Firestore security rules are blocking access to user data.\n\n'
          'To fix this:\n'
          '1. Go to Firebase Console: https://console.firebase.google.com/\n'
          '2. Select your project\n'
          '3. Navigate to Firestore Database > Rules\n'
          '4. Copy the rules from FIREBASE_RULES.md in the project root\n'
          '5. Paste and publish the rules\n'
          '6. Restart the application\n\n'
          'See FIREBASE_RULES.md for detailed instructions.'
        );
      }
      // For other errors, rethrow with context
      debugPrint('Error getting user data from Firestore: ${e.code}');
      throw Exception('Failed to get user data from Firestore: ${e.code}');
    } catch (e) {
      // If it's already an Exception, rethrow it
      if (e is Exception) {
        rethrow;
      }
      debugPrint('Unexpected error getting user data: $e');
      throw Exception('Unexpected error getting user data: $e');
    }
  }

  static Future<void> updateUserRole({
    required String userId,
    required String role,
  }) async {
    await firestore.collection('users').doc(userId).update({
      'role': role,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
