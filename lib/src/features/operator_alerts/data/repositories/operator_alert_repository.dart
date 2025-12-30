import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../../domain/entities/operator_alert.dart';
import '../datasources/operator_alert_local_datasource.dart';
import '../datasources/operator_alert_firestore_datasource.dart';
import '../../../../core/sync/sync_engine.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../alerts/data/datasources/alert_firestore_datasource.dart';
import '../../../alerts/domain/entities/alert.dart';

class OperatorAlertRepository {
  final OperatorAlertLocalDataSource _localDataSource;
  final OperatorAlertFirestoreDataSource _firestoreDataSource;
  final SyncEngine _syncEngine;
  final ConnectivityService _connectivityService;
  final AlertFirestoreDataSource? _alertFirestoreDataSource;
  final _uuid = const Uuid();

  OperatorAlertRepository({
    required OperatorAlertLocalDataSource localDataSource,
    required OperatorAlertFirestoreDataSource firestoreDataSource,
    required SyncEngine syncEngine,
    required ConnectivityService connectivityService,
    AlertFirestoreDataSource? alertFirestoreDataSource,
  })  : _localDataSource = localDataSource,
        _firestoreDataSource = firestoreDataSource,
        _syncEngine = syncEngine,
        _connectivityService = connectivityService,
        _alertFirestoreDataSource = alertFirestoreDataSource;

  String _getAlertTitle(OperatorAlertType alertType) {
    switch (alertType) {
      case OperatorAlertType.safety:
        return 'Safety Alert';
      case OperatorAlertType.equipmentFailure:
        return 'Equipment Failure';
      case OperatorAlertType.qualityIssue:
        return 'Quality Issue';
      case OperatorAlertType.other:
        return 'Operator Alert';
    }
  }

  Future<OperatorAlert> sendAlert({
    required String operatorEmail,
    required String machineId,
    required String tenantId,
    required OperatorAlertType alertType,
    required String message,
    required OperatorAlertPriority priority,
  }) async {
    final operatorAlert = OperatorAlert(
      id: _uuid.v4(),
      operatorEmail: operatorEmail,
      machineId: machineId,
      tenantId: tenantId,
      alertType: alertType,
      message: message,
      priority: priority,
      status: OperatorAlertStatus.sent,
      createdAt: DateTime.now(),
    );

    // Save operator alert to Firebase immediately (primary source)
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.saveAlert(operatorAlert);
        debugPrint('✅ Operator alert sent and saved to Firebase: ${operatorAlert.id}');
        final synced = operatorAlert.copyWith(isSynced: true);
        await _localDataSource.saveAlert(synced);
        
        // Also create corresponding Alert in alerts collection for supervisor visibility
        if (_alertFirestoreDataSource != null) {
          try {
            final supervisorAlert = Alert(
              id: operatorAlert.id, // Use same ID to link them
              machineId: operatorAlert.machineId,
              tenantId: operatorAlert.tenantId,
              title: _getAlertTitle(operatorAlert.alertType),
              message: 'From ${operatorAlert.operatorEmail}: ${operatorAlert.message}',
              status: AlertStatus.created,
              createdAt: operatorAlert.createdAt,
            );
            
            // Save to alerts collection
            await _alertFirestoreDataSource!.saveAlert(supervisorAlert);
            debugPrint('✅ Corresponding alert created in alerts collection: ${supervisorAlert.id}');
          } catch (e) {
            debugPrint('⚠️ Failed to create corresponding alert in alerts collection: $e');
            // Don't fail the operator alert save if this fails
          }
        }
        
        return synced;
      } catch (e) {
        debugPrint('⚠️ Failed to save operator alert to Firebase: $e');
        // Queue for sync
        await _syncEngine.addToQueue(
          endpoint: 'operator_alerts/${operatorAlert.id}',
          method: 'POST',
          payload: operatorAlert.toFirestore(),
        );
      }
    } else {
      // Queue for sync when online
      await _syncEngine.addToQueue(
        endpoint: 'operator_alerts/${operatorAlert.id}',
        method: 'POST',
        payload: operatorAlert.toFirestore(),
      );
    }

    // Keep in local cache for offline access
    await _localDataSource.saveAlert(operatorAlert);
    return operatorAlert;
  }

  Future<List<OperatorAlert>> getAlerts(
    String tenantId, {
    String? operatorEmail,
    String? machineId,
    OperatorAlertStatus? status,
  }) async {
    debugPrint('📥 [OperatorAlertRepository] getAlerts called');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - operatorEmail: $operatorEmail');
    debugPrint('   - machineId: $machineId');
    debugPrint('   - status: ${status?.name}');
    
    // Validate tenantId
    if (tenantId.isEmpty) {
      debugPrint('❌ [OperatorAlertRepository] Invalid tenantId: empty string');
      throw Exception('Invalid tenantId: cannot be empty');
    }
    
    // Primary source: Firebase Firestore
    final isConnected = await _connectivityService.isConnected();
    debugPrint('   - isConnected: $isConnected');
    
    if (isConnected) {
      try {
        debugPrint('   - Fetching from Firebase...');
        final alerts = await _firestoreDataSource.getAlerts(
          tenantId,
          operatorEmail: operatorEmail,
          machineId: machineId,
          status: status,
        );
        debugPrint('✅ [OperatorAlertRepository] Fetched ${alerts.length} operator alerts from Firebase');
        
        // Merge with local unsynced alerts
        debugPrint('   - Checking local cache for unsynced alerts...');
        final localAlerts = await _localDataSource.getAlerts(
          tenantId,
          operatorEmail: operatorEmail,
          machineId: machineId,
          status: status,
        );
        final firestoreIds = alerts.map((a) => a.id).toSet();
        final unsyncedLocal = localAlerts.where((a) => !a.isSynced || !firestoreIds.contains(a.id)).toList();
        debugPrint('   - Found ${unsyncedLocal.length} unsynced alerts in local cache');
        
        final allAlerts = [...alerts, ...unsyncedLocal];
        allAlerts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        
        debugPrint('✅ [OperatorAlertRepository] Returning ${allAlerts.length} total operator alerts');
        return allAlerts;
      } catch (e, stackTrace) {
        debugPrint('❌ [OperatorAlertRepository] Failed to fetch from Firebase: $e');
        debugPrint('   Stack trace: $stackTrace');
        debugPrint('   Falling back to local cache...');
        // Fall through to local cache
      }
    }
    
    // Fallback: Local cache (offline mode)
    debugPrint('⚠️ [OperatorAlertRepository] Using local cache for operator alerts (offline mode)');
    final localAlerts = await _localDataSource.getAlerts(
      tenantId,
      operatorEmail: operatorEmail,
      machineId: machineId,
      status: status,
    );
    debugPrint('✅ [OperatorAlertRepository] Returning ${localAlerts.length} operator alerts from local cache');
    return localAlerts;
  }

  Future<void> acknowledgeAlert(
    String alertId,
    String supervisorEmail,
    String tenantId,
  ) async {
    // Try local first, then Firebase
    OperatorAlert? alert = await _localDataSource.getAlertById(alertId);
    
    if (alert == null) {
      final isConnected = await _connectivityService.isConnected();
      if (isConnected) {
        try {
          alert = await _firestoreDataSource.getAlertById(alertId);
        } catch (e) {
          debugPrint('⚠️ Could not fetch operator alert from Firebase: $e');
        }
      }
    }
    
    if (alert == null) throw Exception('Alert not found');

    final updated = alert.copyWith(
      status: OperatorAlertStatus.acknowledged,
      acknowledgedBy: supervisorEmail,
      acknowledgedAt: DateTime.now(),
    );

    // Save to Firebase immediately (primary source)
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.updateAlert(updated);
        debugPrint('✅ Operator alert acknowledged and saved to Firebase: $alertId');
        final synced = updated.copyWith(isSynced: true);
        await _localDataSource.saveAlert(synced);
        return;
      } catch (e) {
        debugPrint('⚠️ Failed to acknowledge operator alert in Firebase: $e');
        await _syncEngine.addToQueue(
          endpoint: 'operator_alerts/$alertId',
          method: 'PUT',
          payload: updated.toFirestore(),
        );
      }
    } else {
      await _syncEngine.addToQueue(
        endpoint: 'operator_alerts/$alertId',
        method: 'PUT',
        payload: updated.toFirestore(),
      );
    }

    // Keep in local cache
    await _localDataSource.saveAlert(updated);
  }

  Future<void> resolveAlert(
    String alertId,
    String supervisorEmail,
    String tenantId,
  ) async {
    // Try local first, then Firebase
    OperatorAlert? alert = await _localDataSource.getAlertById(alertId);
    
    if (alert == null) {
      final isConnected = await _connectivityService.isConnected();
      if (isConnected) {
        try {
          alert = await _firestoreDataSource.getAlertById(alertId);
        } catch (e) {
          debugPrint('⚠️ Could not fetch operator alert from Firebase: $e');
        }
      }
    }
    
    if (alert == null) throw Exception('Alert not found');

    final updated = alert.copyWith(
      status: OperatorAlertStatus.resolved,
      resolvedBy: supervisorEmail,
      resolvedAt: DateTime.now(),
    );

    // Save to Firebase immediately (primary source)
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.updateAlert(updated);
        debugPrint('✅ Operator alert resolved and saved to Firebase: $alertId');
        final synced = updated.copyWith(isSynced: true);
        await _localDataSource.saveAlert(synced);
        return;
      } catch (e) {
        debugPrint('⚠️ Failed to resolve operator alert in Firebase: $e');
        await _syncEngine.addToQueue(
          endpoint: 'operator_alerts/$alertId',
          method: 'PUT',
          payload: updated.toFirestore(),
        );
      }
    } else {
      await _syncEngine.addToQueue(
        endpoint: 'operator_alerts/$alertId',
        method: 'PUT',
        payload: updated.toFirestore(),
      );
    }

    // Keep in local cache
    await _localDataSource.saveAlert(updated);
  }

  Future<void> deleteAlert(String alertId) async {
    debugPrint('🗑️ [OperatorAlertRepository] Deleting operator alert: $alertId');
    final isConnected = await _connectivityService.isConnected();
    
    if (isConnected) {
      try {
        await _firestoreDataSource.deleteAlert(alertId);
        debugPrint('✅ [OperatorAlertRepository] Successfully deleted operator alert from Firebase: $alertId');
        // Also delete from local cache
        try {
          await _localDataSource.deleteAlert(alertId);
        } catch (e) {
          debugPrint('⚠️ Failed to delete from local cache: $e');
        }
      } catch (e) {
        debugPrint('❌ [OperatorAlertRepository] Failed to delete operator alert: $e');
        throw Exception('Failed to delete operator alert: $e');
      }
    } else {
      throw Exception('Cannot delete operator alert: offline');
    }
  }
}
