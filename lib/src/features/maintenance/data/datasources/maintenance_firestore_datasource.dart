import '../../domain/entities/maintenance_task.dart';
import '../../../../core/firebase/firebase_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;

class MaintenanceFirestoreDataSource {
  final FirebaseFirestore _firestore = FirebaseService.firestore;

  Future<void> saveTask(MaintenanceTask task) async {
    debugPrint('📤 [MaintenanceFirestore] Saving maintenance task: ${task.id}');
    debugPrint('   - tenantId: ${task.tenantId}');
    debugPrint('   - machineId: ${task.machineId}');
    debugPrint('   - operatorEmail: ${task.operatorEmail}');
    try {
      await _firestore
          .collection('maintenance_tasks')
          .doc(task.id)
          .set(task.toFirestore(), SetOptions(merge: true));
      debugPrint('✅ [MaintenanceFirestore] Successfully saved maintenance task: ${task.id}');
    } catch (e, stackTrace) {
      debugPrint('❌ [MaintenanceFirestore] Failed to save maintenance task: ${task.id}');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to save maintenance task: $e');
    }
  }

  Future<void> updateTask(MaintenanceTask task) async {
    debugPrint('📤 [MaintenanceFirestore] Updating maintenance task: ${task.id}');
    try {
      await _firestore
          .collection('maintenance_tasks')
          .doc(task.id)
          .update(task.toFirestore());
      debugPrint('✅ [MaintenanceFirestore] Successfully updated maintenance task: ${task.id}');
    } catch (e, stackTrace) {
      debugPrint('❌ [MaintenanceFirestore] Failed to update maintenance task: ${task.id}');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to update maintenance task: $e');
    }
  }

  Future<List<MaintenanceTask>> getTasks(
    String tenantId, {
    String? operatorEmail,
    String? machineId,
  }) async {
    debugPrint('📥 [MaintenanceFirestore] Fetching maintenance tasks');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - operatorEmail: $operatorEmail');
    debugPrint('   - machineId: $machineId');
    
    try {
      Query query = _firestore
          .collection('maintenance_tasks')
          .where('tenantId', isEqualTo: tenantId);

      // Filter by operatorEmail if provided (for operators)
      if (operatorEmail != null) {
        query = query.where('operatorEmail', isEqualTo: operatorEmail);
      }

      if (machineId != null) {
        query = query.where('machineId', isEqualTo: machineId);
      }

      // Try with orderBy first, fallback without if it fails
      QuerySnapshot snapshot;
      try {
        snapshot = await query.orderBy('dueDate', descending: false).get();
      } catch (e) {
        debugPrint('⚠️ [MaintenanceFirestore] orderBy query failed, trying without orderBy: $e');
        snapshot = await query.get();
      }

      debugPrint('✅ [MaintenanceFirestore] Fetched ${snapshot.docs.length} maintenance tasks from Firestore');

      final tasks = <MaintenanceTask>[];
      for (var doc in snapshot.docs) {
        try {
          final task = MaintenanceTask.fromFirestore(doc);
          tasks.add(task);
        } catch (e, stackTrace) {
          debugPrint('⚠️ [MaintenanceFirestore] Failed to parse document ${doc.id}: $e');
          debugPrint('   Stack trace: $stackTrace');
          debugPrint('   Document data: ${doc.data()}');
        }
      }

      // Sort by dueDate ascending if not already sorted
      tasks.sort((a, b) => a.dueDate.compareTo(b.dueDate));

      debugPrint('✅ [MaintenanceFirestore] Successfully parsed ${tasks.length} maintenance tasks');
      return tasks;
    } catch (e, stackTrace) {
      debugPrint('❌ [MaintenanceFirestore] Failed to fetch maintenance tasks');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to fetch maintenance tasks: $e');
    }
  }

  Future<MaintenanceTask?> getTaskById(String taskId) async {
    debugPrint('📥 [MaintenanceFirestore] Fetching maintenance task by ID: $taskId');
    try {
      final doc =
          await _firestore.collection('maintenance_tasks').doc(taskId).get();
      if (!doc.exists) {
        debugPrint('⚠️ [MaintenanceFirestore] Document not found: $taskId');
        return null;
      }

      final task = MaintenanceTask.fromFirestore(doc);
      debugPrint('✅ [MaintenanceFirestore] Successfully fetched maintenance task: $taskId');
      return task;
    } catch (e, stackTrace) {
      debugPrint('❌ [MaintenanceFirestore] Failed to fetch maintenance task: $taskId');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to get maintenance task: $e');
    }
  }

  Future<void> deleteTask(String taskId) async {
    debugPrint('🗑️ [MaintenanceFirestore] Deleting maintenance task: $taskId');
    try {
      await _firestore
          .collection('maintenance_tasks')
          .doc(taskId)
          .delete();
      debugPrint('✅ [MaintenanceFirestore] Successfully deleted maintenance task: $taskId');
    } catch (e, stackTrace) {
      debugPrint('❌ [MaintenanceFirestore] Failed to delete maintenance task: $taskId');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to delete maintenance task: $e');
    }
  }
}
