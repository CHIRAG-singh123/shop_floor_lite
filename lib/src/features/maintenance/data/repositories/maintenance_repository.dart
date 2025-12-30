import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../../domain/entities/maintenance_task.dart';
import '../datasources/maintenance_local_datasource.dart';
import '../datasources/maintenance_firestore_datasource.dart';
import '../../../../core/sync/sync_engine.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/utils/date_utils.dart';

class MaintenanceRepository {
  final MaintenanceLocalDataSource _localDataSource;
  final MaintenanceFirestoreDataSource _firestoreDataSource;
  final SyncEngine _syncEngine;
  final ConnectivityService _connectivityService;
  final _uuid = const Uuid();

  MaintenanceRepository({
    required MaintenanceLocalDataSource localDataSource,
    required MaintenanceFirestoreDataSource firestoreDataSource,
    required SyncEngine syncEngine,
    required ConnectivityService connectivityService,
  })  : _localDataSource = localDataSource,
        _firestoreDataSource = firestoreDataSource,
        _syncEngine = syncEngine,
        _connectivityService = connectivityService;

  Future<List<MaintenanceTask>> getTasks(
    String tenantId, {
    String? operatorEmail,
    String? machineId,
  }) async {
    debugPrint('📥 [MaintenanceRepository] getTasks called');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - operatorEmail: $operatorEmail');
    debugPrint('   - machineId: $machineId');
    
    // Validate tenantId
    if (tenantId.isEmpty) {
      debugPrint('❌ [MaintenanceRepository] Invalid tenantId: empty string');
      throw Exception('Invalid tenantId: cannot be empty');
    }
    
    // Primary source: Firebase Firestore
    final isConnected = await _connectivityService.isConnected();
    debugPrint('   - isConnected: $isConnected');
    
    if (isConnected) {
      try {
        debugPrint('   - Fetching from Firebase...');
        final tasks = await _firestoreDataSource.getTasks(
          tenantId,
          operatorEmail: operatorEmail,
          machineId: machineId,
        );
        debugPrint('✅ [MaintenanceRepository] Fetched ${tasks.length} maintenance tasks from Firebase');
        
        // If empty and machineId provided, seed default tasks
        if (tasks.isEmpty && machineId != null) {
          debugPrint('   - No tasks found, seeding default tasks...');
          await _seedTasks(machineId, tenantId);
          // Fetch again after seeding
          final seededTasks = await _firestoreDataSource.getTasks(
            tenantId,
            operatorEmail: operatorEmail,
            machineId: machineId,
          );
          debugPrint('✅ [MaintenanceRepository] Returning ${seededTasks.length} seeded tasks');
          return seededTasks;
        }
        
        debugPrint('✅ [MaintenanceRepository] Returning ${tasks.length} maintenance tasks');
        return tasks;
      } catch (e, stackTrace) {
        debugPrint('❌ [MaintenanceRepository] Failed to fetch from Firebase: $e');
        debugPrint('   Stack trace: $stackTrace');
        debugPrint('   Falling back to local cache...');
        // Fall through to local cache
      }
    }
    
    // Fallback: Local cache (offline mode)
    debugPrint('⚠️ [MaintenanceRepository] Using local cache for maintenance tasks (offline mode)');
    var tasks = await _localDataSource.getTasks(tenantId, machineId: machineId);
    debugPrint('   - Found ${tasks.length} tasks in local cache');
    
    // Seed some default tasks if empty (offline mode)
    if (tasks.isEmpty && machineId != null) {
      debugPrint('   - No tasks in local cache, seeding default tasks...');
      await _seedTasks(machineId, tenantId);
      tasks = await _localDataSource.getTasks(tenantId, machineId: machineId);
      debugPrint('   - After seeding: ${tasks.length} tasks in local cache');
    }
    
    debugPrint('✅ [MaintenanceRepository] Returning ${tasks.length} maintenance tasks from local cache');
    return tasks;
  }

  Future<void> completeTask(String taskId, String note, String tenantId, {String? operatorEmail}) async {
    // Try to get task from local first, then Firebase
    MaintenanceTask? task = await _localDataSource.getTaskById(taskId);
    
    if (task == null) {
      // Try Firebase
      final isConnected = await _connectivityService.isConnected();
      if (isConnected) {
        try {
          task = await _firestoreDataSource.getTaskById(taskId);
        } catch (e) {
          debugPrint('⚠️ Could not fetch task from Firebase: $e');
        }
      }
    }
    
    if (task == null) throw Exception('Task not found');

    final updated = task.copyWith(
      status: TaskStatus.done,
      note: note,
      completedAt: DateTime.now(),
      operatorEmail: operatorEmail,
    );

    // Save to Firebase immediately (primary source)
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.updateTask(updated);
        debugPrint('✅ Maintenance task completed and saved to Firebase: $taskId');
        final synced = updated.copyWith(isSynced: true);
        // Update local cache
        await _localDataSource.saveTask(synced);
        return;
      } catch (e) {
        debugPrint('⚠️ Failed to save task completion to Firebase: $e');
        // Queue for sync
        await _syncEngine.addToQueue(
          endpoint: 'maintenance_tasks/$taskId',
          method: 'PUT',
          payload: updated.toFirestore(),
        );
      }
    } else {
      // Queue for sync when online
      await _syncEngine.addToQueue(
        endpoint: 'maintenance_tasks/$taskId',
        method: 'PUT',
        payload: updated.toFirestore(),
      );
    }

    // Keep in local cache for offline access
    await _localDataSource.saveTask(updated);
  }

  Future<void> deleteTask(String taskId) async {
    debugPrint('🗑️ [MaintenanceRepository] Deleting maintenance task: $taskId');
    final isConnected = await _connectivityService.isConnected();
    
    if (isConnected) {
      try {
        await _firestoreDataSource.deleteTask(taskId);
        debugPrint('✅ [MaintenanceRepository] Successfully deleted maintenance task from Firebase: $taskId');
        // Also delete from local cache
        try {
          await _localDataSource.deleteTask(taskId);
        } catch (e) {
          debugPrint('⚠️ Failed to delete from local cache: $e');
        }
      } catch (e) {
        debugPrint('❌ [MaintenanceRepository] Failed to delete maintenance task: $e');
        throw Exception('Failed to delete maintenance task: $e');
      }
    } else {
      throw Exception('Cannot delete maintenance task: offline');
    }
  }

  Future<void> _seedTasks(String machineId, String tenantId) async {
    final now = DateTime.now();
    final tasks = [
      MaintenanceTask(
        id: _uuid.v4(),
        machineId: machineId,
        tenantId: tenantId,
        title: 'Daily Inspection',
        description: 'Check all safety mechanisms',
        dueDate: now.add(const Duration(days: 1)),
        status: TaskStatus.due,
        createdAt: now,
      ),
      MaintenanceTask(
        id: _uuid.v4(),
        machineId: machineId,
        tenantId: tenantId,
        title: 'Weekly Calibration',
        description: 'Calibrate measurement tools',
        dueDate: now.subtract(const Duration(days: 1)),
        status: TaskStatus.overdue,
        createdAt: now,
      ),
    ];

    final isConnected = await _connectivityService.isConnected();
    
    for (var task in tasks) {
      if (isConnected) {
        try {
          // Save to Firebase first
          await _firestoreDataSource.saveTask(task);
          debugPrint('✅ Seeded task to Firebase: ${task.id}');
        } catch (e) {
          debugPrint('⚠️ Failed to seed task to Firebase: $e');
        }
      }
      // Always save locally as well (for offline access)
      await _localDataSource.saveTask(task);
    }
  }
}
