import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../datasources/operator_firestore_datasource.dart';
import '../../domain/entities/operator_data.dart';
import '../../../downtime/data/repositories/downtime_repository.dart';
import '../../../maintenance/data/repositories/maintenance_repository.dart';
import '../../../operator_alerts/data/repositories/operator_alert_repository.dart';
import '../../../../core/network/connectivity_service.dart';

class OperatorRepository {
  final OperatorFirestoreDataSource _firestoreDataSource;
  final DowntimeRepository _downtimeRepository;
  final MaintenanceRepository _maintenanceRepository;
  final OperatorAlertRepository _operatorAlertRepository;
  final ConnectivityService _connectivityService;

  OperatorRepository({
    required OperatorFirestoreDataSource firestoreDataSource,
    required DowntimeRepository downtimeRepository,
    required MaintenanceRepository maintenanceRepository,
    required OperatorAlertRepository operatorAlertRepository,
    required ConnectivityService connectivityService,
  })  : _firestoreDataSource = firestoreDataSource,
        _downtimeRepository = downtimeRepository,
        _maintenanceRepository = maintenanceRepository,
        _operatorAlertRepository = operatorAlertRepository,
        _connectivityService = connectivityService;

  Future<List<Map<String, dynamic>>> getAllOperators(String tenantId) async {
    debugPrint('📥 [OperatorRepository] getAllOperators called');
    debugPrint('   - Fetching ALL operators (ignoring tenantId)');
    
    final isConnected = await _connectivityService.isConnected();
    debugPrint('   - isConnected: $isConnected');
    
    if (!isConnected) {
      debugPrint('⚠️ [OperatorRepository] Offline - returning empty list');
      return [];
    }
    
    try {
      // Fetch ALL operators - no tenantId filtering
      final allOperators = await _firestoreDataSource.getAllOperators(tenantId);
      debugPrint('✅ [OperatorRepository] Fetched ${allOperators.length} operators from Firebase (all operators)');
      return allOperators;
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorRepository] Failed to fetch operators from Firebase: $e');
      debugPrint('   Stack trace: $stackTrace');
      // Return empty list on error instead of throwing
      return [];
    }
  }

  Future<List<OperatorData>> getOperatorData(String tenantId) async {
    final isConnected = await _connectivityService.isConnected();
    
    List<Map<String, dynamic>> operators;
    if (isConnected) {
      try {
        operators = await _firestoreDataSource.getAllOperators(tenantId);
      } catch (e) {
        operators = [];
      }
    } else {
      operators = [];
    }

    // Get all downtime events, maintenance tasks, and alerts
    // Use repositories which fetch from Firebase first, fallback to local
    final downtimeEvents = await _downtimeRepository.getDowntimeEvents(tenantId);
    final maintenanceTasks = await _maintenanceRepository.getTasks(tenantId);
    final alerts = await _operatorAlertRepository.getAlerts(tenantId);

    // Group data by operator email
    final operatorDataMap = <String, OperatorData>{};
    
    for (var op in operators) {
      final email = op['email'] as String? ?? '';
      operatorDataMap[email] = OperatorData(
        email: email,
        tenantId: tenantId,
        createdAt: op['createdAt'] != null
            ? (op['createdAt'] as Timestamp).toDate()
            : null,
      );
    }

    // Add downtime events
    for (var event in downtimeEvents) {
      // Extract operator email from event if available, or use tenantId
      // For now, we'll need to track operator email in downtime events
      // This is a limitation - we should add operatorEmail to downtime events
    }

    // Add maintenance tasks
    for (var task in maintenanceTasks) {
      // Similar limitation
    }

    // Add alerts (these have operatorEmail)
    for (var alert in alerts) {
      if (!operatorDataMap.containsKey(alert.operatorEmail)) {
        operatorDataMap[alert.operatorEmail] = OperatorData(
          email: alert.operatorEmail,
          tenantId: tenantId,
        );
      }
      final data = operatorDataMap[alert.operatorEmail]!;
      operatorDataMap[alert.operatorEmail] = OperatorData(
        email: data.email,
        tenantId: data.tenantId,
        createdAt: data.createdAt,
        downtimeEvents: data.downtimeEvents,
        maintenanceTasks: data.maintenanceTasks,
        alerts: [...data.alerts, alert],
      );
    }

    return operatorDataMap.values.toList();
  }

  Future<List<dynamic>> getAllDowntimeEvents(String tenantId) async {
    debugPrint('📥 [OperatorRepository] getAllDowntimeEvents called');
    debugPrint('   - Fetching ALL downtime events (ignoring tenantId)');
    debugPrint('   - Filter: operatorEmail != null (string)');
    
    final isConnected = await _connectivityService.isConnected();
    debugPrint('   - isConnected: $isConnected');
    
    if (!isConnected) {
      debugPrint('⚠️ [OperatorRepository] Offline - returning empty list');
      return [];
    }
    
    try {
      // Fetch all downtime events from operator datasource (filters by operatorEmail != null)
      final events = await _firestoreDataSource.getDowntimeEvents(tenantId);
      debugPrint('✅ [OperatorRepository] Successfully fetched ${events.length} downtime events (all events with operatorEmail)');
      return events;
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorRepository] Failed to fetch downtime events: $e');
      debugPrint('   Stack trace: $stackTrace');
      return [];
    }
  }

  Future<List<dynamic>> getAllMaintenanceTasks(String tenantId) async {
    debugPrint('📥 [OperatorRepository] getAllMaintenanceTasks called');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - operatorEmail: null (supervisor view - all tasks)');
    
    if (tenantId.isEmpty) {
      debugPrint('❌ [OperatorRepository] Invalid tenantId: empty string');
      return [];
    }
    
    try {
      // Use repository which fetches from Firebase first, fallback to local
      // Pass null for operatorEmail to get all tasks (supervisor view)
      final tasks = await _maintenanceRepository.getTasks(
        tenantId,
        operatorEmail: null, // Supervisors see all
      );
      debugPrint('✅ [OperatorRepository] Successfully fetched ${tasks.length} maintenance tasks');
      return tasks;
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorRepository] Failed to fetch maintenance tasks: $e');
      debugPrint('   Stack trace: $stackTrace');
      return [];
    }
  }

  Future<List<dynamic>> getAllOperatorAlerts(String tenantId) async {
    debugPrint('📥 [OperatorRepository] getAllOperatorAlerts called');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - operatorEmail: null (supervisor view - all alerts)');
    
    if (tenantId.isEmpty) {
      debugPrint('❌ [OperatorRepository] Invalid tenantId: empty string');
      return [];
    }
    
    try {
      // Use repository which fetches from Firebase first, fallback to local
      // Pass null for operatorEmail to get all alerts (supervisor view)
      final alerts = await _operatorAlertRepository.getAlerts(
        tenantId,
        operatorEmail: null, // Supervisors see all
      );
      debugPrint('✅ [OperatorRepository] Successfully fetched ${alerts.length} operator alerts');
      return alerts;
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorRepository] Failed to fetch operator alerts: $e');
      debugPrint('   Stack trace: $stackTrace');
      return [];
    }
  }

  Future<void> deleteOperator(String userId) async {
    debugPrint('🗑️ [OperatorRepository] Deleting operator by userId: $userId');
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.deleteOperator(userId);
        debugPrint('✅ [OperatorRepository] Successfully deleted operator: $userId');
      } catch (e, stackTrace) {
        debugPrint('❌ [OperatorRepository] Failed to delete operator: $userId');
        debugPrint('   Error: $e');
        debugPrint('   Stack trace: $stackTrace');
        throw Exception('Failed to delete operator: $e');
      }
    } else {
      throw Exception('Cannot delete operator: offline');
    }
  }

  Future<void> deleteOperatorByEmail(String email, {String? tenantId}) async {
    debugPrint('🗑️ [OperatorRepository] Deleting operator by email: $email');
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.deleteOperatorByEmail(email, tenantId: tenantId);
        debugPrint('✅ [OperatorRepository] Successfully deleted operator by email: $email');
      } catch (e, stackTrace) {
        debugPrint('❌ [OperatorRepository] Failed to delete operator by email: $email');
        debugPrint('   Error: $e');
        debugPrint('   Stack trace: $stackTrace');
        throw Exception('Failed to delete operator by email: $e');
      }
    } else {
      throw Exception('Cannot delete operator: offline');
    }
  }

  Future<void> deleteOperatorByTenantId(String tenantId) async {
    debugPrint('🗑️ [OperatorRepository] Deleting operators by tenantId: $tenantId');
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.deleteOperatorByTenantId(tenantId);
        debugPrint('✅ [OperatorRepository] Successfully deleted operators by tenantId: $tenantId');
      } catch (e, stackTrace) {
        debugPrint('❌ [OperatorRepository] Failed to delete operators by tenantId: $tenantId');
        debugPrint('   Error: $e');
        debugPrint('   Stack trace: $stackTrace');
        throw Exception('Failed to delete operators by tenantId: $e');
      }
    } else {
      throw Exception('Cannot delete operators: offline');
    }
  }

  Future<void> deleteOperatorByEmailAndTenantId(String email, String tenantId) async {
    debugPrint('🗑️ [OperatorRepository] Deleting operator by email and tenantId: $email, $tenantId');
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.deleteOperatorByEmailAndTenantId(email, tenantId);
        debugPrint('✅ [OperatorRepository] Successfully deleted operator');
      } catch (e, stackTrace) {
        debugPrint('❌ [OperatorRepository] Failed to delete operator by email and tenantId');
        debugPrint('   Error: $e');
        debugPrint('   Stack trace: $stackTrace');
        throw Exception('Failed to delete operator by email and tenantId: $e');
      }
    } else {
      throw Exception('Cannot delete operator: offline');
    }
  }

  Future<String> createOperator({
    required String email,
    required String password,
    required String tenantId,
    String? userId,
  }) async {
    debugPrint('➕ [OperatorRepository] Creating operator');
    debugPrint('   - email: $email');
    debugPrint('   - tenantId: $tenantId');
    
    if (tenantId.isEmpty) {
      debugPrint('❌ [OperatorRepository] Invalid tenantId: empty string');
      throw Exception('Invalid tenantId: cannot be empty');
    }
    
    if (email.isEmpty) {
      debugPrint('❌ [OperatorRepository] Invalid email: empty string');
      throw Exception('Invalid email: cannot be empty');
    }
    
    if (password.isEmpty || password.length < 6) {
      debugPrint('❌ [OperatorRepository] Invalid password: must be at least 6 characters');
      throw Exception('Password must be at least 6 characters long');
    }
    
    final isConnected = await _connectivityService.isConnected();
    if (!isConnected) {
      throw Exception('Cannot create operator: offline');
    }
    
    try {
      final operatorId = await _firestoreDataSource.createOperator(
        email: email,
        password: password,
        tenantId: tenantId,
        userId: userId,
      );
      debugPrint('✅ [OperatorRepository] Successfully created operator: $operatorId');
      return operatorId;
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorRepository] Failed to create operator');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to create operator: $e');
    }
  }

  Future<void> updateOperator(String userId, Map<String, dynamic> updates) async {
    debugPrint('✏️ [OperatorRepository] Updating operator: $userId');
    
    if (userId.isEmpty) {
      debugPrint('❌ [OperatorRepository] Invalid userId: empty string');
      throw Exception('Invalid userId: cannot be empty');
    }
    
    final isConnected = await _connectivityService.isConnected();
    if (!isConnected) {
      throw Exception('Cannot update operator: offline');
    }
    
    try {
      await _firestoreDataSource.updateOperator(userId, updates);
      debugPrint('✅ [OperatorRepository] Successfully updated operator: $userId');
    } catch (e, stackTrace) {
      debugPrint('❌ [OperatorRepository] Failed to update operator: $userId');
      debugPrint('   Error: $e');
      debugPrint('   Stack trace: $stackTrace');
      throw Exception('Failed to update operator: $e');
    }
  }
}
