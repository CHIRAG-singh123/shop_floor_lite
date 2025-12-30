import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'firebase_service.dart';
import '../constants/app_constants.dart';
import '../../features/dashboard/domain/entities/machine.dart';

class FirebaseSeeder {
  static const String demoSupervisorEmail = 'supervisor@demo.com';
  static const String demoSupervisorPassword = 'Supervisor@123';
  static const String sharedTenantId = 'demo-tenant-shared-id';

  /// Seeds the demo supervisor account in Firebase
  /// This is idempotent - it won't create duplicates if already exists
  static Future<void> seedDemoSupervisor() async {
    try {
      if (!FirebaseService.isInitialized) {
        debugPrint('❌ Firebase not initialized, skipping seeder');
        return;
      }

      debugPrint('🌱 Starting Firebase seeder for demo supervisor...');

      // STEP 1: Authenticate first (create or sign in Firebase Auth user)
      // This must happen BEFORE checking Firestore to avoid permission errors
      UserCredential userCredential;
      User? firebaseUser;
      
      try {
        // Try to sign in first (user might already exist)
        debugPrint('🔐 Attempting to sign in with existing credentials...');
        userCredential = await FirebaseService.auth.signInWithEmailAndPassword(
          email: demoSupervisorEmail,
          password: demoSupervisorPassword,
        );
        firebaseUser = userCredential.user;
        debugPrint('✅ Signed in to existing Auth user');
      } catch (e) {
        if (e is FirebaseAuthException) {
          if (e.code == 'user-not-found' || e.code == 'wrong-password' || e.code == 'invalid-credential') {
            // User doesn't exist, create it
            debugPrint('ℹ️  Auth user does not exist, creating new user...');
            try {
              userCredential = await FirebaseService.auth.createUserWithEmailAndPassword(
                email: demoSupervisorEmail,
                password: demoSupervisorPassword,
              );
              firebaseUser = userCredential.user;
              debugPrint('✅ Created new Auth user');
            } catch (createError) {
              if (createError is FirebaseAuthException) {
                if (createError.code == 'email-already-in-use') {
                  // Race condition - user was created between attempts, try sign in again
                  debugPrint('ℹ️  User was created, signing in...');
                  userCredential = await FirebaseService.auth.signInWithEmailAndPassword(
                    email: demoSupervisorEmail,
                    password: demoSupervisorPassword,
                  );
                  firebaseUser = userCredential.user;
                  debugPrint('✅ Signed in after creation');
                } else if (createError.code == 'operation-not-allowed') {
                  debugPrint('❌ Email/Password authentication not enabled in Firebase Console!');
                  debugPrint('   Please enable it in Firebase Console > Authentication > Sign-in method');
                  return;
                } else {
                  debugPrint('❌ Error creating Auth user: ${createError.code}');
                  rethrow;
                }
              } else {
                rethrow;
              }
            }
          } else if (e.code == 'operation-not-allowed') {
            debugPrint('❌ Email/Password authentication not enabled in Firebase Console!');
            debugPrint('   Please enable it in Firebase Console > Authentication > Sign-in method');
            return;
          } else {
            debugPrint('❌ Error during authentication: ${e.code}');
            rethrow;
          }
        } else {
          debugPrint('❌ Unexpected error during authentication: $e');
          rethrow;
        }
      }

      if (firebaseUser == null) {
        throw Exception('Failed to get Firebase user after authentication');
      }

      // STEP 2: Now that we're authenticated, check/create Firestore document
      debugPrint('💾 Checking Firestore user document...');
      try {
        final firestore = FirebaseService.firestore;
        final userDoc = await firestore.collection('users').doc(firebaseUser.uid).get();
        
        if (userDoc.exists) {
          final userData = userDoc.data();
          if (userData != null && 
              userData['email'] == demoSupervisorEmail && 
              userData['role'] == 'supervisor') {
            debugPrint('✅ User document already exists in Firestore, skipping creation');
            await FirebaseService.auth.signOut();
            debugPrint('🔓 Signed out after seeding');
            debugPrint('');
            debugPrint('🎉 ==========================================');
            debugPrint('✅ Demo supervisor already exists!');
            debugPrint('==========================================');
            debugPrint('📧 Email: $demoSupervisorEmail');
            debugPrint('🔑 Password: $demoSupervisorPassword');
            debugPrint('👤 Role: supervisor');
            debugPrint('🏢 Tenant ID: $sharedTenantId');
            debugPrint('==========================================');
            debugPrint('');
            return;
          }
        }
        
        // User document doesn't exist or is incomplete, create/update it
        debugPrint('💾 Creating/updating user document in Firestore...');
        await FirebaseService.saveUserData(
          userId: firebaseUser.uid,
          email: demoSupervisorEmail,
          role: 'supervisor',
          tenantId: sharedTenantId,
        );
        debugPrint('✅ User data saved to Firestore');
      } catch (e) {
        debugPrint('⚠️  Error saving to Firestore: $e');
        if (e.toString().contains('permission') || e.toString().contains('Permission')) {
          debugPrint('⚠️  Permission denied. Please check Firestore security rules.');
          debugPrint('   Make sure rules allow authenticated users to write their own user document.');
          debugPrint('   See FIREBASE_RULES.md for correct rules.');
        }
        // Sign out even if Firestore save failed
        await FirebaseService.auth.signOut();
        rethrow;
      }

      // STEP 3: Sign out after seeding
      await FirebaseService.auth.signOut();
      debugPrint('🔓 Signed out after seeding');

      debugPrint('');
      debugPrint('🎉 ==========================================');
      debugPrint('✅ Demo supervisor seeded successfully!');
      debugPrint('==========================================');
      debugPrint('📧 Email: $demoSupervisorEmail');
      debugPrint('🔑 Password: $demoSupervisorPassword');
      debugPrint('👤 Role: supervisor');
      debugPrint('🏢 Tenant ID: $sharedTenantId');
      debugPrint('==========================================');
      debugPrint('');
    } catch (e) {
      debugPrint('');
      debugPrint('❌ ==========================================');
      debugPrint('❌ Error seeding demo supervisor: $e');
      debugPrint('==========================================');
      if (e is FirebaseAuthException) {
        debugPrint('Error code: ${e.code}');
        debugPrint('Error message: ${e.message}');
        if (e.code == 'operation-not-allowed') {
          debugPrint('');
          debugPrint('💡 SOLUTION:');
          debugPrint('1. Go to Firebase Console: https://console.firebase.google.com/');
          debugPrint('2. Select project: task-management-b444e');
          debugPrint('3. Go to Authentication > Sign-in method');
          debugPrint('4. Enable "Email/Password"');
          debugPrint('5. Restart the app');
        }
      }
      debugPrint('==========================================');
      debugPrint('');
      // Don't throw - allow app to continue even if seeding fails
    }
  }

  /// Seeds machines collection in Firestore
  /// This is idempotent - it won't create duplicates if already exists
  static Future<void> seedMachines() async {
    try {
      if (!FirebaseService.isInitialized) {
        debugPrint('❌ Firebase not initialized, skipping machine seeding');
        return;
      }

      debugPrint('🌱 Starting Firebase seeder for machines...');

      final firestore = FirebaseService.firestore;
      final machinesCollection = firestore.collection('machines');

      // Check if machines already exist
      final existingMachines = await machinesCollection
          .where('tenantId', isEqualTo: sharedTenantId)
          .get();

      if (existingMachines.docs.isNotEmpty) {
        debugPrint('✅ Machines already exist in Firestore, skipping creation');
        debugPrint('   Found ${existingMachines.docs.length} machines');
        return;
      }

      // Seed machines from AppConstants
      debugPrint('💾 Creating machines in Firestore...');
      debugPrint('   Using tenantId: $sharedTenantId');
      debugPrint('   Authenticated user: ${FirebaseService.currentUser?.uid ?? "none"}');
      
      for (var machineData in AppConstants.seedMachines) {
        final machineId = machineData['id'] as String;
        final machineDoc = machinesCollection.doc(machineId);

        // Check if this specific machine already exists
        try {
          final existingDoc = await machineDoc.get();
          if (existingDoc.exists) {
            debugPrint('   ⏭️  Machine $machineId already exists, skipping');
            continue;
          }
        } catch (e) {
          debugPrint('   ⚠️  Error checking machine $machineId: $e');
          // Continue to try creating it
        }

        // Create machine document with explicit tenantId
        try {
          await machineDoc.set({
            'id': machineId,
            'name': machineData['name'] as String,
            'type': machineData['type'] as String,
            'status': MachineStatus.idle.name, // Default status
            'tenantId': sharedTenantId, // Explicitly set to shared tenant ID
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: false)); // Use merge: false to ensure clean creation
          debugPrint('   ✅ Created machine: ${machineData['name']} (ID: $machineId)');
        } catch (e) {
          debugPrint('   ❌ Failed to create machine $machineId: $e');
          // Continue with next machine
          continue;
        }
      }

      debugPrint('✅ Machines seeded successfully!');
      debugPrint('   Created ${AppConstants.seedMachines.length} machines');
    } catch (e) {
      debugPrint('❌ Error seeding machines: $e');
      // Don't throw - allow app to continue even if seeding fails
    }
  }

  /// Seeds reason tree collection in Firestore
  /// This is idempotent - it won't create duplicates if already exists
  static Future<void> seedReasonTree() async {
    try {
      if (!FirebaseService.isInitialized) {
        debugPrint('❌ Firebase not initialized, skipping reason tree seeding');
        return;
      }

      debugPrint('🌱 Starting Firebase seeder for reason tree...');

      final firestore = FirebaseService.firestore;
      final reasonTreeDoc = firestore.collection('reasonTrees').doc('default');

      // Check if reason tree already exists
      final existingDoc = await reasonTreeDoc.get();
      if (existingDoc.exists) {
        debugPrint('✅ Reason tree already exists in Firestore, skipping creation');
        return;
      }

      // Seed reason tree from AppConstants
      debugPrint('💾 Creating reason tree in Firestore...');
      await reasonTreeDoc.set({
        'reasons': AppConstants.seedReasonTree,
        'tenantId': sharedTenantId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      debugPrint('✅ Reason tree seeded successfully!');
      debugPrint('   Created reason tree with ${AppConstants.seedReasonTree.length} top-level reasons');
    } catch (e) {
      debugPrint('❌ Error seeding reason tree: $e');
      // Don't throw - allow app to continue even if seeding fails
    }
  }

  /// Master method that seeds all data (supervisor, machines, reason trees)
  /// This is idempotent - safe to run multiple times
  /// Keeps user authenticated throughout the seeding process
  static Future<void> seedAll() async {
    UserCredential? userCredential;
    User? firebaseUser;
    
    try {
      if (!FirebaseService.isInitialized) {
        debugPrint('❌ Firebase not initialized, skipping all seeding');
        return;
      }

      debugPrint('');
      debugPrint('🌱 ==========================================');
      debugPrint('🌱 Starting comprehensive Firebase seeding');
      debugPrint('==========================================');
      debugPrint('');

      // STEP 1: Authenticate as supervisor (for seeding)
      debugPrint('🔐 Authenticating for seeding...');
      try {
        // Try to sign in first (user might already exist)
        userCredential = await FirebaseService.auth.signInWithEmailAndPassword(
          email: demoSupervisorEmail,
          password: demoSupervisorPassword,
        );
        firebaseUser = userCredential.user;
        debugPrint('✅ Authenticated as supervisor for seeding');
      } catch (e) {
        if (e is FirebaseAuthException) {
          if (e.code == 'user-not-found' || e.code == 'wrong-password' || e.code == 'invalid-credential') {
            // User doesn't exist, create it
            debugPrint('ℹ️  Creating supervisor account for seeding...');
            userCredential = await FirebaseService.auth.createUserWithEmailAndPassword(
              email: demoSupervisorEmail,
              password: demoSupervisorPassword,
            );
            firebaseUser = userCredential.user;
            debugPrint('✅ Created supervisor account');
          } else {
            debugPrint('⚠️  Authentication error: ${e.code}');
            // Continue anyway - might be able to seed without auth
          }
        }
      }

      if (firebaseUser == null) {
        debugPrint('⚠️  Could not authenticate for seeding, attempting without auth...');
      }

      // STEP 2: Ensure supervisor user document exists
      if (firebaseUser != null) {
        try {
          final firestore = FirebaseService.firestore;
          final userDoc = await firestore.collection('users').doc(firebaseUser.uid).get();
          
          if (!userDoc.exists || userDoc.data()?['role'] != 'supervisor') {
            debugPrint('💾 Creating/updating supervisor user document...');
            await FirebaseService.saveUserData(
              userId: firebaseUser.uid,
              email: demoSupervisorEmail,
              role: 'supervisor',
              tenantId: sharedTenantId,
            );
            debugPrint('✅ Supervisor user document ready');
          } else {
            debugPrint('✅ Supervisor user document already exists');
          }
        } catch (e) {
          debugPrint('⚠️  Error ensuring user document: $e');
        }
      }

      // STEP 3: Seed machines (requires authentication)
      await seedMachines();

      // STEP 4: Seed reason tree (requires authentication)
      await seedReasonTree();

      // STEP 5: Sign out after all seeding is complete
      if (firebaseUser != null) {
        await FirebaseService.auth.signOut();
        debugPrint('🔓 Signed out after seeding');
      }

      debugPrint('');
      debugPrint('🎉 ==========================================');
      debugPrint('✅ All Firebase seeding completed!');
      debugPrint('==========================================');
      debugPrint('');
    } catch (e) {
      // Sign out on error
      if (firebaseUser != null) {
        try {
          await FirebaseService.auth.signOut();
        } catch (_) {
          // Ignore sign out errors
        }
      }
      
      debugPrint('');
      debugPrint('❌ ==========================================');
      debugPrint('❌ Error during comprehensive seeding: $e');
      debugPrint('==========================================');
      debugPrint('');
      // Don't throw - allow app to continue even if seeding fails
    }
  }
}
