import 'package:flutter/foundation.dart' show debugPrint;
import '../../../downtime/domain/entities/downtime_event.dart';
import '../../../maintenance/domain/entities/maintenance_task.dart';
import '../../../alerts/domain/entities/alert.dart';
import '../../../downtime/data/datasources/downtime_local_datasource.dart';
import '../../../downtime/data/datasources/downtime_firestore_datasource.dart';
import '../../../maintenance/data/datasources/maintenance_local_datasource.dart';
import '../../../maintenance/data/datasources/maintenance_firestore_datasource.dart';
import '../../../alerts/data/datasources/alert_local_datasource.dart';
import '../../../alerts/data/datasources/alert_firestore_datasource.dart';
import '../../../dashboard/data/datasources/machine_local_datasource.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../domain/models/history_filters.dart';

/// Repository for fetching history data from both local and Firebase sources
class HistoryRepository {
  final DowntimeLocalDataSource _downtimeLocal;
  final DowntimeFirestoreDataSource _downtimeFirestore;
  final MaintenanceLocalDataSource _maintenanceLocal;
  final MaintenanceFirestoreDataSource _maintenanceFirestore;
  final AlertLocalDataSource _alertLocal;
  final AlertFirestoreDataSource _alertFirestore;
  final MachineLocalDataSource _machineLocal;
  final ConnectivityService _connectivityService;

  HistoryRepository({
    required DowntimeLocalDataSource downtimeLocal,
    required DowntimeFirestoreDataSource downtimeFirestore,
    required MaintenanceLocalDataSource maintenanceLocal,
    required MaintenanceFirestoreDataSource maintenanceFirestore,
    required AlertLocalDataSource alertLocal,
    required AlertFirestoreDataSource alertFirestore,
    required MachineLocalDataSource machineLocal,
    required ConnectivityService connectivityService,
  })  : _downtimeLocal = downtimeLocal,
        _downtimeFirestore = downtimeFirestore,
        _maintenanceLocal = maintenanceLocal,
        _maintenanceFirestore = maintenanceFirestore,
        _alertLocal = alertLocal,
        _alertFirestore = alertFirestore,
        _machineLocal = machineLocal,
        _connectivityService = connectivityService;

  /// Get downtime events history with filters
  /// Primary source: Firebase Firestore, fallback to local cache
  Future<List<DowntimeEvent>> getDowntimeHistory(
    String tenantId, {
    HistoryFilters? filters,
    String? operatorEmail, // Filter by operator email for operators
  }) async {
    debugPrint('📥 [HistoryRepository] getDowntimeHistory called');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - operatorEmail: $operatorEmail');
    debugPrint('   - filters: machineId=${filters?.machineId}, startDate=${filters?.startDate}, endDate=${filters?.endDate}');
    
    // Validate tenantId
    if (tenantId.isEmpty) {
      debugPrint('❌ [HistoryRepository] Invalid tenantId: empty string');
      throw Exception('Invalid tenantId: cannot be empty');
    }
    
    final isConnected = await _connectivityService.isConnected();
    debugPrint('   - isConnected: $isConnected');
    List<DowntimeEvent> events = [];

    // Primary source: Firebase Firestore (if online)
    if (isConnected) {
      try {
        debugPrint('   - Fetching from Firebase...');
        var firestoreEvents = await _downtimeFirestore.getDowntimeEvents(
          tenantId,
          operatorEmail: operatorEmail,
          machineId: filters?.machineId,
          startDate: filters?.startDate,
          endDate: filters?.endDate,
        );
        
        debugPrint('✅ [HistoryRepository] Fetched ${firestoreEvents.length} downtime events from Firebase for history');
        
        // Merge with local unsynced events
        var localEvents = await _downtimeLocal.getDowntimeEvents(
          tenantId,
          machineId: filters?.machineId,
        );
        
        if (operatorEmail != null) {
          localEvents = localEvents.where((e) => e.operatorEmail == operatorEmail).toList();
        }

        // Keep only unsynced local events (those not in Firebase)
        final firestoreIds = firestoreEvents.map((e) => e.id).toSet();
        final unsyncedLocal = localEvents.where((e) => !e.isSynced || !firestoreIds.contains(e.id)).toList();

        events = [...firestoreEvents, ...unsyncedLocal];
      } catch (e) {
        debugPrint('⚠️ Failed to fetch downtime from Firebase, falling back to local: $e');
        // Fallback to local only
        var localEvents = await _downtimeLocal.getDowntimeEvents(
          tenantId,
          machineId: filters?.machineId,
        );
        if (operatorEmail != null) {
          localEvents = localEvents.where((e) => e.operatorEmail == operatorEmail).toList();
        }
        events = localEvents;
      }
    } else {
      // Offline: use local cache only
      debugPrint('⚠️ Offline mode: using local cache for downtime history');
      var localEvents = await _downtimeLocal.getDowntimeEvents(
        tenantId,
        machineId: filters?.machineId,
      );
      if (operatorEmail != null) {
        localEvents = localEvents.where((e) => e.operatorEmail == operatorEmail).toList();
      }
      events = localEvents;
    }

    // Apply filters
    if (filters != null) {
      if (filters.startDate != null) {
        events = events.where((e) => e.startTime.isAfter(filters.startDate!)).toList();
      }
      if (filters.endDate != null) {
        events = events.where((e) => e.startTime.isBefore(filters.endDate!)).toList();
      }
      if (filters.reasonCode != null) {
        events = events.where((e) => e.reasonCode == filters.reasonCode).toList();
      }
      if (filters.searchQuery != null && filters.searchQuery!.isNotEmpty) {
        final query = filters.searchQuery!.toLowerCase();
        events = events.where((e) {
          return (e.reasonLabel?.toLowerCase().contains(query) ?? false) ||
              (e.subReasonLabel?.toLowerCase().contains(query) ?? false) ||
              (e.machineId.toLowerCase().contains(query));
        }).toList();
      }
    }

    // Sort by start time (newest first)
    events.sort((a, b) => b.startTime.compareTo(a.startTime));
    return events;
  }

  /// Get maintenance tasks history with filters
  /// Primary source: Firebase Firestore, fallback to local cache
  Future<List<MaintenanceTask>> getMaintenanceHistory(
    String tenantId, {
    HistoryFilters? filters,
    String? operatorEmail, // Filter by operator email for operators
  }) async {
    final isConnected = await _connectivityService.isConnected();
    List<MaintenanceTask> tasks = [];

    // Primary source: Firebase Firestore (if online)
    if (isConnected) {
      try {
        var firestoreTasks = await _maintenanceFirestore.getTasks(
          tenantId,
          operatorEmail: operatorEmail,
          machineId: filters?.machineId,
        );
        
        debugPrint('✅ Fetched ${firestoreTasks.length} maintenance tasks from Firebase for history');
        
        // Merge with local unsynced tasks
        var localTasks = await _maintenanceLocal.getTasks(
          tenantId,
          machineId: filters?.machineId,
        );
        
        if (operatorEmail != null) {
          localTasks = localTasks.where((t) => t.operatorEmail == operatorEmail).toList();
        }

        // Keep only unsynced local tasks
        final firestoreIds = firestoreTasks.map((t) => t.id).toSet();
        final unsyncedLocal = localTasks.where((t) => !t.isSynced || !firestoreIds.contains(t.id)).toList();

        tasks = [...firestoreTasks, ...unsyncedLocal];
      } catch (e) {
        debugPrint('⚠️ Failed to fetch maintenance from Firebase, falling back to local: $e');
        var localTasks = await _maintenanceLocal.getTasks(
          tenantId,
          machineId: filters?.machineId,
        );
        if (operatorEmail != null) {
          localTasks = localTasks.where((t) => t.operatorEmail == operatorEmail).toList();
        }
        tasks = localTasks;
      }
    } else {
      // Offline: use local cache only
      debugPrint('⚠️ Offline mode: using local cache for maintenance history');
      var localTasks = await _maintenanceLocal.getTasks(
        tenantId,
        machineId: filters?.machineId,
      );
      if (operatorEmail != null) {
        localTasks = localTasks.where((t) => t.operatorEmail == operatorEmail).toList();
      }
      tasks = localTasks;
    }

    // Apply filters
    if (filters != null) {
      if (filters.status != null) {
        tasks = tasks.where((t) => t.status.name == filters.status).toList();
      }
      if (filters.startDate != null) {
        tasks = tasks.where((t) => t.dueDate.isAfter(filters.startDate!)).toList();
      }
      if (filters.endDate != null) {
        tasks = tasks.where((t) => t.dueDate.isBefore(filters.endDate!)).toList();
      }
      if (filters.searchQuery != null && filters.searchQuery!.isNotEmpty) {
        final query = filters.searchQuery!.toLowerCase();
        tasks = tasks.where((t) {
          return t.title.toLowerCase().contains(query) ||
              t.description.toLowerCase().contains(query) ||
              (t.note?.toLowerCase().contains(query) ?? false);
        }).toList();
      }
    }

    // Sort by due date (newest first)
    tasks.sort((a, b) => b.dueDate.compareTo(a.dueDate));
    return tasks;
  }

  /// Get alerts history with filters
  /// Primary source: Firebase Firestore, fallback to local cache
  Future<List<Alert>> getAlertsHistory(
    String tenantId, {
    HistoryFilters? filters,
    String? operatorEmail, // Filter by operator email for operators
  }) async {
    final isConnected = await _connectivityService.isConnected();
    List<Alert> alerts = [];

    final statusFilter = filters?.status != null
        ? AlertStatus.values.firstWhere(
            (s) => s.name == filters!.status,
            orElse: () => AlertStatus.created,
          )
        : null;

    // Primary source: Firebase Firestore (if online)
    if (isConnected) {
      try {
        final firestoreAlerts = await _alertFirestore.getAlerts(
          tenantId,
          machineId: filters?.machineId,
          status: statusFilter,
        );

        debugPrint('✅ Fetched ${firestoreAlerts.length} alerts from Firebase for history');
        
        // Merge with local unsynced alerts
        final localAlerts = await _alertLocal.getAlerts(
          tenantId,
          status: statusFilter,
        );

        // Keep only unsynced local alerts
        final firestoreIds = firestoreAlerts.map((a) => a.id).toSet();
        final unsyncedLocal = localAlerts.where((a) => !a.isSynced || !firestoreIds.contains(a.id)).toList();

        alerts = [...firestoreAlerts, ...unsyncedLocal];
      } catch (e) {
        debugPrint('⚠️ Failed to fetch alerts from Firebase, falling back to local: $e');
        final localAlerts = await _alertLocal.getAlerts(
          tenantId,
          status: statusFilter,
        );
        alerts = localAlerts;
      }
    } else {
      // Offline: use local cache only
      debugPrint('⚠️ Offline mode: using local cache for alerts history');
      final localAlerts = await _alertLocal.getAlerts(
        tenantId,
        status: statusFilter,
      );
      alerts = localAlerts;
    }

    // Apply filters
    if (filters != null) {
      if (filters.machineId != null) {
        alerts = alerts.where((a) => a.machineId == filters.machineId).toList();
      }
      if (filters.startDate != null) {
        alerts = alerts.where((a) => a.createdAt.isAfter(filters.startDate!)).toList();
      }
      if (filters.endDate != null) {
        alerts = alerts.where((a) => a.createdAt.isBefore(filters.endDate!)).toList();
      }
      if (filters.searchQuery != null && filters.searchQuery!.isNotEmpty) {
        final query = filters.searchQuery!.toLowerCase();
        alerts = alerts.where((a) {
          return a.title.toLowerCase().contains(query) ||
              a.message.toLowerCase().contains(query) ||
              (a.acknowledgedBy?.toLowerCase().contains(query) ?? false);
        }).toList();
      }
    }

    // Sort by creation time (newest first)
    alerts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return alerts;
  }

  /// Get list of machines for filter dropdown
  Future<List<String>> getMachineNames(String tenantId) async {
    final machines = await _machineLocal.getMachines(tenantId);
    return machines.map((m) => m.name).toList()..sort();
  }
}
