import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:flutter/foundation.dart' show debugPrint;
import '../../../../core/firebase/firebase_service.dart';
import '../../../downtime/domain/entities/downtime_event.dart';
import '../../../maintenance/domain/entities/maintenance_task.dart';
import '../../../operator_alerts/domain/entities/operator_alert.dart';

class OperatorFirestoreDataSource {
  final FirebaseFirestore _firestore = FirebaseService.firestore;

  Future<List<Map<String, dynamic>>> getAllOperators(String tenantId) async {
    debugPrint('📥 [OperatorFirestore] Fetching ALL operators');
    debugPrint('   - Filter: role == "operator" ONLY');
    debugPrint('   - Note: Ignoring tenantId, fetching all operators');
    
    try {
      // Simple query: get ALL users with role == 'operator' (no tenantId filtering)
      // Firebase rules allow all authenticated users to read
      Query query = _firestore
          .collection('users')
          .where('role', isEqualTo: 'operator');

      QuerySnapshot snapshot;
      try {
        // Try with orderBy first
        snapshot = await query.orderBy('createdAt', descending: true).get();
        debugPrint('✅ [OperatorFirestore] Fetched ${snapshot.docs.length} documents with orderBy');
      } catch (e) {
        debugPrint('⚠️ [OperatorFirestore] orderBy query failed, trying without orderBy: $e');
        // Fallback: query without orderBy
        snapshot = await query.get();
        debugPrint('✅ [OperatorFirestore] Fetched ${snapshot.docs.length} documents without orderBy');
      }

      // Parse all documents
      final operators = <Map<String, dynamic>>[];
      for (var doc in snapshot.docs) {
        try {
          final data = doc.data() as Map<String, dynamic>;
          final role = data['role'] as String?;
          
          // Only include documents with role == 'operator'
          if (role == 'operator') {
            final operatorData = {
              'id': doc.id,
              ...data,
            };
            operators.add(operatorData);
            final email = data['email'] as String? ?? 'Unknown';
            final docTenantId = data['tenantId'] as String? ?? 'No tenantId';
            debugPrint('   ✅ Added operator: $email (tenantId: $docTenantId)');
          } else {
            debugPrint('   ⚠️ Skipped document ${doc.id}: role is "$role", not "operator"');
          }
        } catch (e, stackTrace) {
          debugPrint('⚠️ [OperatorFirestore] Failed to parse document ${doc.id}: $e');
          debugPrint('   Stack trace: $stackTrace');
        }
      }

      // Sort by createdAt if available
      if (operators.isNotEmpty) {
        operators.sort((a, b) {
          final aCreated = a['createdAt'];
          final bCreated = b['createdAt'];
          if (aCreated == null && bCreated == null) return 0;
          if (aCreated == null) return 1;
          if (bCreated == null) return -1;
          if (aCreated is Timestamp && bCreated is Timestamp) {
            return bCreated.compareTo(aCreated); // Descending
          }
          return 0;
        });
      }

      debugPrint('✅ [OperatorFirestore] Successfully fetched ${operators.length} operators from ${snapshot.docs.length} documents');
      return operators;
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorFirestore] Failed to fetch operators');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      rethrow;
    }
  }

  Future<List<DowntimeEvent>> getDowntimeEvents(String tenantId) async {
    debugPrint('📥 [OperatorFirestore] Fetching ALL downtime events');
    debugPrint('   - Filter: operatorEmail != null (string)');
    debugPrint('   - Note: Ignoring tenantId, fetching all events');
    
    try {
      // Simple query: get all downtime events (no tenantId filter)
      // Filter in-memory to only include events where operatorEmail is not null
      Query query = _firestore.collection('downtime_events');

      QuerySnapshot snapshot;
      try {
        // Try with orderBy first
        snapshot = await query.orderBy('startTime', descending: true).get();
        debugPrint('✅ [OperatorFirestore] Fetched ${snapshot.docs.length} downtime events with orderBy');
      } catch (e) {
        debugPrint('⚠️ [OperatorFirestore] orderBy query failed, trying without orderBy: $e');
        snapshot = await query.get();
        debugPrint('✅ [OperatorFirestore] Fetched ${snapshot.docs.length} downtime events without orderBy');
      }

      final events = <DowntimeEvent>[];
      for (var doc in snapshot.docs) {
        try {
          final data = doc.data() as Map<String, dynamic>;
          final operatorEmail = data['operatorEmail'];
          
          // Only include events where operatorEmail is not null and is a string
          if (operatorEmail != null && operatorEmail is String && operatorEmail.isNotEmpty) {
            final event = DowntimeEvent.fromFirestore(doc);
            events.add(event);
            debugPrint('   ✅ Added downtime event: ${doc.id} (operatorEmail: $operatorEmail)');
          } else {
            debugPrint('   ⚠️ Skipped downtime event ${doc.id}: operatorEmail is null or not a string');
          }
        } catch (e, stackTrace) {
          debugPrint('⚠️ [OperatorFirestore] Failed to parse downtime event ${doc.id}: $e');
          debugPrint('   Stack trace: $stackTrace');
        }
      }

      // Sort by startTime (descending)
      events.sort((a, b) => b.startTime.compareTo(a.startTime));

      debugPrint('✅ [OperatorFirestore] Successfully parsed ${events.length} downtime events from ${snapshot.docs.length} documents');
      return events;
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorFirestore] Failed to fetch downtime events');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      rethrow;
    }
  }

  Future<List<MaintenanceTask>> getMaintenanceTasks(String tenantId) async {
    debugPrint('📥 [OperatorFirestore] Fetching all maintenance tasks');
    debugPrint('   - tenantId: $tenantId');
    
    if (tenantId.isEmpty) {
      debugPrint('❌ [OperatorFirestore] Invalid tenantId: empty string');
      throw Exception('Invalid tenantId: cannot be empty');
    }
    
    try {
      Query query = _firestore
          .collection('maintenance_tasks')
          .where('tenantId', isEqualTo: tenantId);

      // Try with orderBy first, fallback without if composite index is missing
      QuerySnapshot snapshot;
      try {
        snapshot = await query.orderBy('dueDate', descending: false).get();
        debugPrint('✅ [OperatorFirestore] Fetched ${snapshot.docs.length} maintenance tasks with orderBy');
      } catch (e) {
        debugPrint('⚠️ [OperatorFirestore] orderBy query failed, trying without orderBy: $e');
        snapshot = await query.get();
        debugPrint('✅ [OperatorFirestore] Fetched ${snapshot.docs.length} maintenance tasks without orderBy (fallback)');
      }

      final tasks = <MaintenanceTask>[];
      for (var doc in snapshot.docs) {
        try {
          final task = MaintenanceTask.fromFirestore(doc);
          tasks.add(task);
        } catch (e, stackTrace) {
          debugPrint('⚠️ [OperatorFirestore] Failed to parse maintenance task ${doc.id}: $e');
          debugPrint('   Stack trace: $stackTrace');
        }
      }

      // Sort in-memory if orderBy was not used
      tasks.sort((a, b) => a.dueDate.compareTo(b.dueDate));

      debugPrint('✅ [OperatorFirestore] Successfully parsed ${tasks.length} maintenance tasks');
      return tasks;
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorFirestore] Failed to fetch maintenance tasks');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to fetch maintenance tasks: $e');
    }
  }

  Future<List<OperatorAlert>> getOperatorAlerts(String tenantId) async {
    debugPrint('📥 [OperatorFirestore] Fetching all operator alerts');
    debugPrint('   - tenantId: $tenantId');
    
    if (tenantId.isEmpty) {
      debugPrint('❌ [OperatorFirestore] Invalid tenantId: empty string');
      throw Exception('Invalid tenantId: cannot be empty');
    }
    
    try {
      Query query = _firestore
          .collection('operator_alerts')
          .where('tenantId', isEqualTo: tenantId);

      // Try with orderBy first, fallback without if composite index is missing
      QuerySnapshot snapshot;
      try {
        snapshot = await query.orderBy('createdAt', descending: true).get();
        debugPrint('✅ [OperatorFirestore] Fetched ${snapshot.docs.length} operator alerts with orderBy');
      } catch (e) {
        debugPrint('⚠️ [OperatorFirestore] orderBy query failed, trying without orderBy: $e');
        snapshot = await query.get();
        debugPrint('✅ [OperatorFirestore] Fetched ${snapshot.docs.length} operator alerts without orderBy (fallback)');
      }

      final alerts = <OperatorAlert>[];
      for (var doc in snapshot.docs) {
        try {
          final alert = OperatorAlert.fromFirestore(doc);
          alerts.add(alert);
        } catch (e, stackTrace) {
          debugPrint('⚠️ [OperatorFirestore] Failed to parse operator alert ${doc.id}: $e');
          debugPrint('   Stack trace: $stackTrace');
        }
      }

      // Sort in-memory if orderBy was not used
      alerts.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      debugPrint('✅ [OperatorFirestore] Successfully parsed ${alerts.length} operator alerts');
      return alerts;
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorFirestore] Failed to fetch operator alerts');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to fetch operator alerts: $e');
    }
  }

  Future<void> deleteOperator(String userId) async {
    debugPrint('🗑️ [OperatorFirestore] Deleting operator by userId: $userId');
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .delete();
      debugPrint('✅ [OperatorFirestore] Successfully deleted operator: $userId');
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorFirestore] Failed to delete operator: $userId');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to delete operator: $e');
    }
  }

  Future<void> deleteOperatorByEmail(String email, {String? tenantId}) async {
    debugPrint('🗑️ [OperatorFirestore] Deleting operator by email: $email');
    debugPrint('   - tenantId: ${tenantId ?? "not provided"}');
    try {
      Query query = _firestore
          .collection('users')
          .where('role', isEqualTo: 'operator')
          .where('email', isEqualTo: email);
      
      // If tenantId is provided, filter by it for security
      if (tenantId != null && tenantId.isNotEmpty) {
        query = query.where('tenantId', isEqualTo: tenantId);
      }
      
      final snapshot = await query.get();

      if (snapshot.docs.isEmpty) {
        debugPrint('⚠️ [OperatorFirestore] No operator found with email: $email');
        throw Exception('No operator found with email: $email');
      }

      for (var doc in snapshot.docs) {
        await doc.reference.delete();
        debugPrint('✅ [OperatorFirestore] Deleted operator: ${doc.id} (email: $email)');
      }
      debugPrint('✅ [OperatorFirestore] Successfully deleted ${snapshot.docs.length} operator(s) with email: $email');
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorFirestore] Failed to delete operator by email: $email');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to delete operator by email: $e');
    }
  }

  Future<void> deleteOperatorByTenantId(String tenantId) async {
    debugPrint('🗑️ [OperatorFirestore] Deleting operators by tenantId: $tenantId');
    try {
      final snapshot = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'operator')
          .where('tenantId', isEqualTo: tenantId)
          .get();

      if (snapshot.docs.isEmpty) {
        debugPrint('⚠️ [OperatorFirestore] No operators found with tenantId: $tenantId');
        return; // Not an error, just no operators to delete
      }

      for (var doc in snapshot.docs) {
        await doc.reference.delete();
        debugPrint('✅ [OperatorFirestore] Deleted operator: ${doc.id} (tenantId: $tenantId)');
      }
      debugPrint('✅ [OperatorFirestore] Successfully deleted ${snapshot.docs.length} operator(s) with tenantId: $tenantId');
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorFirestore] Failed to delete operators by tenantId: $tenantId');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to delete operators by tenantId: $e');
    }
  }

  Future<void> deleteOperatorByEmailAndTenantId(String email, String tenantId) async {
    debugPrint('🗑️ [OperatorFirestore] Deleting operator by email and tenantId: $email, $tenantId');
    try {
      final snapshot = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'operator')
          .where('email', isEqualTo: email)
          .where('tenantId', isEqualTo: tenantId)
          .get();

      if (snapshot.docs.isEmpty) {
        debugPrint('⚠️ [OperatorFirestore] No operator found with email: $email and tenantId: $tenantId');
        throw Exception('No operator found with email: $email and tenantId: $tenantId');
      }

      for (var doc in snapshot.docs) {
        await doc.reference.delete();
        debugPrint('✅ [OperatorFirestore] Deleted operator: ${doc.id} (email: $email, tenantId: $tenantId)');
      }
      debugPrint('✅ [OperatorFirestore] Successfully deleted ${snapshot.docs.length} operator(s)');
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorFirestore] Failed to delete operator by email and tenantId');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to delete operator by email and tenantId: $e');
    }
  }

  Future<String> createOperator({
    required String email,
    required String password,
    required String tenantId,
    String? userId,
  }) async {
    debugPrint('➕ [OperatorFirestore] Creating operator');
    debugPrint('   - email: $email');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - userId: ${userId ?? "auto-generated"}');
    
    if (tenantId.isEmpty) {
      debugPrint('❌ [OperatorFirestore] Invalid tenantId: empty string');
      throw Exception('Invalid tenantId: cannot be empty');
    }
    
    if (email.isEmpty) {
      debugPrint('❌ [OperatorFirestore] Invalid email: empty string');
      throw Exception('Invalid email: cannot be empty');
    }
    
    if (password.isEmpty || password.length < 6) {
      debugPrint('❌ [OperatorFirestore] Invalid password: must be at least 6 characters');
      throw Exception('Password must be at least 6 characters long');
    }
    
    try {
      // Check if operator with this email already exists
      final existingSnapshot = await _firestore
          .collection('users')
          .where('email', isEqualTo: email.trim())
          .limit(1)
          .get();
      
      if (existingSnapshot.docs.isNotEmpty) {
        debugPrint('⚠️ [OperatorFirestore] Operator with email $email already exists');
        throw Exception('Operator with email $email already exists');
      }
      
      // Create Firebase Auth user first
      firebase_auth.UserCredential? userCredential;
      try {
        userCredential = await FirebaseService.signUpWithEmail(
          email: email.trim(),
          password: password,
        );
        debugPrint('✅ [OperatorFirestore] Created Firebase Auth user: ${userCredential.user?.uid}');
      } catch (e) {
        debugPrint('❌ [OperatorFirestore] Failed to create Firebase Auth user: $e');
        if (e is firebase_auth.FirebaseAuthException && e.code == 'email-already-in-use') {
          throw Exception('Email is already registered. Please use a different email.');
        }
        rethrow;
      }
      
      final firebaseUserId = userCredential.user?.uid;
      if (firebaseUserId == null) {
        throw Exception('Failed to get Firebase user ID after creation');
      }
      
      // Create Firestore document with the Firebase Auth user ID
      final operatorData = {
        'email': email.trim(),
        'role': 'operator',
        'tenantId': tenantId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      
      final docRef = _firestore.collection('users').doc(firebaseUserId);
      await docRef.set(operatorData);
      debugPrint('✅ [OperatorFirestore] Created operator Firestore document: $firebaseUserId');
      
      return firebaseUserId;
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorFirestore] Failed to create operator');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      if (e.toString().contains('permission-denied') || e.toString().contains('PERMISSION_DENIED')) {
        throw Exception('Permission denied: Unable to create operator. Please check Firebase security rules.');
      }
      throw Exception('Failed to create operator: $e');
    }
  }

  Future<void> updateOperator(String userId, Map<String, dynamic> updates) async {
    debugPrint('✏️ [OperatorFirestore] Updating operator: $userId');
    debugPrint('   - Updates: $updates');
    
    if (userId.isEmpty) {
      debugPrint('❌ [OperatorFirestore] Invalid userId: empty string');
      throw Exception('Invalid userId: cannot be empty');
    }
    
    try {
      // Ensure role and tenantId are not changed (security)
      final safeUpdates = Map<String, dynamic>.from(updates);
      safeUpdates.remove('role'); // Prevent role changes
      safeUpdates.remove('tenantId'); // Prevent tenantId changes
      safeUpdates['updatedAt'] = FieldValue.serverTimestamp();
      
      await _firestore
          .collection('users')
          .doc(userId)
          .update(safeUpdates);
      
      debugPrint('✅ [OperatorFirestore] Successfully updated operator: $userId');
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorFirestore] Failed to update operator: $userId');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      if (e.toString().contains('permission-denied') || e.toString().contains('PERMISSION_DENIED')) {
        throw Exception('Permission denied: Unable to update operator. Please check Firebase security rules.');
      }
      throw Exception('Failed to update operator: $e');
    }
  }
}
